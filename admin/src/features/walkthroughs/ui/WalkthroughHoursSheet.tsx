import {CatchButton, CatchField, CatchIndexRow, CatchSection, CatchSheet, CatchStack, CatchText} from "@catch/web-ui";
import {useState} from "react";
import type {WalkthroughHours} from "../../../shared/api/walkthroughsApi";
import {durationLabel, hoursProblem, timeChoices, weekdayLabels, withSaved} from "../model/walkthroughHours";

type Window = WalkthroughHours["weeklyWindows"][number];

const lengths = [15, 20, 30, 45, 60, 90] as const;
const leads = [0, 60, 120, 240, 1440, 2880];
const horizons = [7, 14, 21, 28];
const weekdays = [1, 2, 3, 4, 5, 6, 7];

const dateLabel = (date: string) => new Intl.DateTimeFormat("en-IN", {weekday: "short", day: "numeric", month: "short", year: "numeric",
  timeZone: "UTC"}).format(new Date(`${date}T00:00:00.000Z`));

function NumberChoice({title, value, choices, label, onChanged}: {
  title: string; value: number; choices: readonly number[]; label: (value: number) => string; onChanged: (value: number) => void;
}) {
  return <CatchField<number> recipe="select" title={title} value={value} values={choices} itemLabelBuilder={label}
    itemValueBuilder={String} onChanged={(next) => next === null ? undefined : onChanged(next)} />;
}

interface Props {
  hours: WalkthroughHours;
  revision: number;
  isSaving: boolean;
  /** Null once saved, or why it wasn't. */
  onSave: (hours: WalkthroughHours, expectedRevision: number) => Promise<string | null>;
  onClose: () => void;
}

export function renderWalkthroughHoursSheet(props: Props) {
  return <WalkthroughHoursSheet {...props} />;
}

/** The hours the website offers for walkthroughs. It opens on the saved hours, or the standard ones while none are saved. */
function WalkthroughHoursSheet({hours: saved, revision: savedRevision, isSaving, onSave, onClose}: Props) {
  const [hours, setHours] = useState(saved);
  // The copy these edits started from: a save made after someone else's is refused, not merged.
  const [revision] = useState(savedRevision);
  const [closedDate, setClosedDate] = useState("");
  const [problem, setProblem] = useState<string | null>(null);
  const change = (patch: Partial<WalkthroughHours>) => { setHours((current) => ({...current, ...patch})); setProblem(null); };
  const changeWindow = (index: number, patch: Partial<Window>) => change({
    weeklyWindows: hours.weeklyWindows.map((window, at) => at === index ? {...window, ...patch} : window)});
  const save = async () => {
    const refused = hoursProblem(hours) ?? await onSave(hours, revision);
    if (refused) setProblem(refused);
    else onClose();
  };
  const unusedDay = weekdays.find((weekday) => !hours.weeklyWindows.some((window) => window.weekday === weekday)) ?? 1;
  return (
    <CatchSheet recipe="standard" pinFooter open onClose={onClose} title="Walkthrough hours"
      subtitle="India time. Walkthroughs already booked keep their times."
      footer={<CatchButton fullWidth label="Save hours" status={isSaving ? "loading" : "idle"} onPressed={isSaving ? null : () => void save()} />}>
      <CatchStack gap={24}>
        <CatchField recipe="toggle" title="Hosts can book on the website" value={hours.enabled} onChanged={(enabled) => change({enabled})} />
        <CatchSection title="Each week" dividers="none">
          <CatchStack gap={20}>
            {hours.weeklyWindows.map((window, index) => {
              const name = weekdayLabels[window.weekday - 1];
              return <CatchStack key={index} aria-label={`${name} ${window.start} to ${window.end}`} gap={8} role="group">
                <CatchStack direction="row" equal gap={8} minShare={200}>
                  <NumberChoice title="Day" value={window.weekday} choices={weekdays}
                    label={(weekday) => weekdayLabels[weekday - 1]!} onChanged={(weekday) => changeWindow(index, {weekday})} />
                  <CatchStack direction="row" equal gap={8}>
                    <CatchField recipe="select" title="From" value={window.start} values={timeChoices(window.start, false)}
                      itemLabelBuilder={(time) => time} onChanged={(start) => start ? changeWindow(index, {start}) : undefined} />
                    <CatchField recipe="select" title="Until" value={window.end} values={timeChoices(window.end, true)}
                      itemLabelBuilder={(time) => time === "24:00" ? "Midnight" : time} onChanged={(end) => end ? changeWindow(index, {end}) : undefined} />
                  </CatchStack>
                </CatchStack>
                <CatchStack direction="row">
                  <CatchButton label="Remove" semanticsLabel={`Remove ${name} ${window.start} to ${window.end}`} variant="secondary" size="sm"
                    onPressed={() => change({weeklyWindows: hours.weeklyWindows.filter((_, at) => at !== index)})} />
                </CatchStack>
              </CatchStack>;
            })}
            <CatchStack direction="row">
              <CatchButton label="Add hours" variant="secondary" size="sm" onPressed={hours.weeklyWindows.length >= 28 ? null : () =>
                change({weeklyWindows: [...hours.weeklyWindows, {weekday: unusedDay, start: "10:00", end: "18:00"}]})} />
            </CatchStack>
          </CatchStack>
        </CatchSection>
        <CatchSection title="How booking works" dividers="none">
          <CatchStack gap={12}>
            <NumberChoice title="A walkthrough takes" value={hours.slotMinutes} choices={lengths} label={durationLabel}
              onChanged={(slotMinutes) => change({slotMinutes: slotMinutes as WalkthroughHours["slotMinutes"]})} />
            <NumberChoice title="Notice you need" value={hours.leadTimeMinutes} choices={withSaved(leads, hours.leadTimeMinutes)}
              label={(minutes) => minutes ? durationLabel(minutes) : "None"} onChanged={(leadTimeMinutes) => change({leadTimeMinutes})} />
            <NumberChoice title="How far ahead hosts can book" value={hours.horizonDays} choices={withSaved(horizons, hours.horizonDays)}
              label={(days) => `${days} ${days === 1 ? "day" : "days"}`} onChanged={(horizonDays) => change({horizonDays})} />
          </CatchStack>
        </CatchSection>
        <CatchSection title="Days off" dividers="none">
          <CatchStack gap={12}>
            {hours.closedDates.map((date) => <CatchIndexRow key={date} title={dateLabel(date)} titleVariant="body-small"
              trailing={<CatchButton label="Remove" semanticsLabel={`Remove ${dateLabel(date)}`} variant="secondary" size="sm"
                onPressed={() => change({closedDates: hours.closedDates.filter((other) => other !== date)})} />} />)}
            <CatchField recipe="input" title="A day with no walkthroughs" keyboardType="date" value={closedDate} onChanged={setClosedDate} />
            <CatchStack direction="row">
              <CatchButton label="Add day off" variant="secondary" size="sm"
                onPressed={closedDate && !hours.closedDates.includes(closedDate) && hours.closedDates.length < 120 ? () => {
                  change({closedDates: [...hours.closedDates, closedDate].sort()});
                  setClosedDate("");
                } : null} />
            </CatchStack>
          </CatchStack>
        </CatchSection>
        {problem ? <CatchText as="p" role="alert" variant="body-small">{problem}</CatchText> : null}
      </CatchStack>
    </CatchSheet>
  );
}
