import {time, weekdayDayMonth, weekdayDayMonthTime} from "@catch/web-data/dates";
import {CatchBadge, CatchChip, CatchIndexRow, CatchMetricTile, CatchSection, CatchStack, CatchSurface, CatchText} from "@catch/web-ui";
import {getProgramFamilyView, type ProgramFamilyViewCallableResponse} from "../../../shared/firebase/firebase";
import {programmeFamilyCopy as copy, programmeLinkCopy} from "../../../content/programmes";
import {foodNeedLabels} from "../../../content/householdRsvp";
import {ProgrammeLinkFrame} from "./ProgrammeLinkFrame";
import {programmeFormat} from "../model/programmeBrandingModel";
import {programmeDaysToGo, type ProgrammeLinkCredential, type ProgrammeLinkScreen} from "../model/programmeLinkModel";
import {useProgrammeLinkRead} from "../controllers/useProgrammeLinkRead";

export type FamilyView = ProgramFamilyViewCallableResponse;

export function ProgrammeFamilyPage({credential}: {credential: ProgrammeLinkCredential | null}) {
  const read = useProgrammeLinkRead("family", credential, getProgramFamilyView);
  return <ProgrammeFamilyView {...read} />;
}

/**
 * The family's view-only link (web only), drawn as the RbHostProgramShare
 * board: Shared by your planner and View only, the spotlight in the
 * programme's color with the dates and when it was counted, guests and
 * households replied, rooms given out, who is coming to each function, heads and
 * food needs for the caterer, and how many households have still to reply. The read carries
 * counts and function names only: no guest names, phone numbers or room numbers.
 */
export function ProgrammeFamilyView({screen, refresh, refreshing}: {
  screen: ProgrammeLinkScreen<FamilyView>;
  refresh: () => void;
  refreshing: boolean;
}) {
  const view = screen.kind === "ready" ? screen.view : null;
  return (
    <ProgrammeLinkFrame actions={<CatchBadge label={programmeLinkCopy.viewOnly} />} branding={view?.branding}
      refresh={refresh} refreshing={refreshing} screen={screen} title={view?.programTitle ?? null}>
      {(family) => {
        const zone = family.timezone || undefined;
        const waiting = Math.max(family.householdCount - family.householdsRepliedCount, 0);
        const dates = copy.dates(weekdayDayMonth(family.startsAtMillis, zone), weekdayDayMonth(family.endsAtMillis, zone));
        return (
          <>
            <CatchText tone="secondary" variant="label-action">{copy.sharedBy}</CatchText>
            <CatchSurface block="spotlight" color={programmeFormat(family.branding)}>
              <CatchStack gap={8}>
                <CatchText variant="label-kicker">{copy.kicker(dates, programmeDaysToGo(family.serverTimeMillis, family.startsAtMillis, zone))}</CatchText>
                <CatchText as="h1" variant="display-lg">{family.programTitle}</CatchText>
                <CatchText variant="body">{copy.updated(time(family.serverTimeMillis, zone))}</CatchText>
              </CatchStack>
            </CatchSurface>
            <CatchStack direction="row" equal gap={12}>
              <CatchMetricTile label={copy.guests} note={copy.guestsNote(family.householdCount)} value={family.guestCount} />
              <CatchMetricTile label={copy.replied} note={copy.repliedNote(waiting)}
                noteTone={waiting === 0 ? "success" : "secondary"} value={family.householdsRepliedCount} />
            </CatchStack>
            {family.rooms ? (
              <CatchMetricTile label={copy.rooms} note={copy.roomsNote(family.rooms.held - family.rooms.assigned)}
                value={copy.roomsValue(family.rooms.assigned, family.rooms.held)} />
            ) : null}
            <CatchSection empty={copy.noFunctions} title={copy.coming}>
              {family.functions.map((fn) => (
                <CatchIndexRow density="compact" key={fn.functionId}
                  progress={fn.invitedCount === 0 ? undefined :
                    {value: fn.rsvpAttending, max: fn.invitedCount, label: copy.comingProgress(fn.name, fn.rsvpAttending, fn.invitedCount)}}
                  subtitle={copy.comingLine(weekdayDayMonthTime(fn.startsAtMillis, zone), fn.venueName)}
                  title={fn.name} value={String(fn.rsvpAttending)} />
              ))}
            </CatchSection>
            {family.functions.length > 0 ? (
              <CatchSurface block="tile">
                <CatchStack gap={8}>
                  <CatchText as="h2" variant="title-row">{copy.caterer}</CatchText>
                  <CatchStack direction="row" gap={6} wrap>
                    {family.functions.map((fn) => (
                      <CatchChip count={fn.expectedHeads} key={fn.functionId} kind="tag" label={copy.heads(fn.name)} size="sm" />
                    ))}
                  </CatchStack>
                  {family.foodNeeds && family.foodNeeds.length > 0 ? (
                    <>
                      <CatchText tone="secondary" variant="body-small">{copy.foodNeeds}</CatchText>
                      <CatchStack direction="row" gap={6} wrap>
                        {family.foodNeeds.map(({need, guestCount}) => (
                          <CatchChip count={guestCount} key={need} kind="tag" label={foodNeedLabels[need]} size="sm" />
                        ))}
                      </CatchStack>
                    </>
                  ) : null}
                </CatchStack>
              </CatchSurface>
            ) : null}
            <CatchSection dividers="none" title={copy.waiting}>
              <CatchText variant="body">{copy.waitingLine(waiting)}</CatchText>
              <CatchText tone="secondary" variant="body-small">{copy.numbersOnly}</CatchText>
            </CatchSection>
          </>
        );
      }}
    </ProgrammeLinkFrame>
  );
}
