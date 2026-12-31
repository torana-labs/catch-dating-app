import {
  CatchButton,
  CatchDialog,
  CatchEmptyState,
  CatchIndexRow,
  CatchPaneLayout,
  CatchSection,
  CatchStack,
  CatchTable,
  CatchText,
  CatchWorkspaceHeader,
  type CatchTableColumn,
} from "@catch/web-ui";
import {Fragment, useState} from "react";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {CityOpening, NotifySignups, SignupGroup} from "../api/notifySignupsRepository";
import type {NotifySignupsController} from "../controllers/useNotifySignupsController";

const noticeLabel: Record<SignupGroup["notice"], string> = {cityLaunch: "City opening", appLaunch: "App launch"};
const count = (value: number) => value.toLocaleString("en-IN");
const people = (value: number) => `${count(value)} ${value === 1 ? "person" : "people"}`;
const date = (millis: number) => shortDateLabel(new Date(millis).toISOString());
const groupKey = ({cityKey, notice}: SignupGroup) => `${notice} ${cityKey}`;

interface GroupRow {key: string; city: {title: string; subtitle: string}; people: string; last7: string; messaged: string}
const groupColumns: CatchTableColumn<GroupRow>[] = [
  {key: "city", label: "City", kind: "title"},
  {key: "last7", label: "Last 7 days", kind: "number", width: "100px"},
  {key: "messaged", label: "Messaged", kind: "number", width: "90px"},
  // Last, because a phone shows only the last figure.
  {key: "people", label: "People", kind: "number", width: "80px"},
];
/** Beside an open city there is room for the names and one figure. */
const narrowColumns = groupColumns.filter(({key}) => key === "city" || key === "people");

interface PersonRow {key: string; phone: {title: string; subtitle: string}; asked: string; messaged: string}
const personColumns: CatchTableColumn<PersonRow>[] = [
  {key: "phone", label: "Number", kind: "title"},
  {key: "asked", label: "Asked", width: "90px"},
  {key: "messaged", label: "Messaged", width: "90px", align: "end"},
];

const alsoAgreed = ({newPlans, marketing}: NotifySignups["signups"][number]) =>
  newPlans && marketing ? "Also wants new plans and our marketing" : newPlans ? "Also wants new plans in the city" :
    marketing ? "Also agreed to our marketing" : "Only what they asked for";

const blocked: Record<NonNullable<CityOpening["blockedBy"]>, string> = {
  cityNotOpen: "You can send this once the city is live.",
  switchedOff: "This message isn't switched on yet. WhatsApp has to approve its wording first.",
  paused: "WhatsApp messages are stopped in Settings, Messages.",
  nobody: "Everyone who asked has been told.",
};

/** The message as WhatsApp breaks it into paragraphs. */
const paragraphs = (message: string) => message.split("\n\n").map((text, index) =>
  <Fragment key={text}>{index > 0 ? <><br /><br /></> : null}{text}</Fragment>);

/** The words, who gets them, and the approval. */
function OpeningSection({opening, canApprove, controller}: {
  opening: CityOpening;
  canApprove: boolean;
  controller: NotifySignupsController;
}) {
  const [confirming, setConfirming] = useState(false);
  const ready = opening.blockedBy === null && canApprove && !controller.isWorking;
  return (
    <CatchSection dividers="none" title="Tell them we're open">
      <CatchStack gap={12}>
        {opening.message ? <CatchIndexRow body={paragraphs(opening.message)} icon="chat" title="WhatsApp message" /> : null}
        <CatchText as="p" tone="secondary" variant="body-small">
          {`${people(opening.people)} would get it, once each.`}
          {opening.messaged > 0 ? ` ${people(opening.messaged)} already did.` : ""}
          {opening.stopped > 0 ? ` ${people(opening.stopped)} said STOP and won't.` : ""}
        </CatchText>
        {opening.blockedBy ? <CatchText as="p" variant="body-small">{blocked[opening.blockedBy]}</CatchText> :
          canApprove ? null : <CatchText as="p" variant="body-small">Only the owner can approve this.</CatchText>}
        <CatchStack align="start">
          <CatchButton label={controller.isWorking ? "Working" : `Message ${people(opening.people)}`}
            onPressed={ready ? () => setConfirming(true) : null} size="sm" />
        </CatchStack>
      </CatchStack>
      <CatchDialog
        confirm={{label: `Message ${people(opening.people)}`, onPressed: ready ? () => {
          setConfirming(false);
          void controller.approve(opening);
        } : null}}
        message={`${people(opening.people)} in ${opening.label} will get this WhatsApp message. You can't take it back.`}
        onClose={() => setConfirming(false)}
        open={confirming}
        title={`Tell ${opening.label} we're open?`}
      >
        {opening.message ? <CatchText as="p" variant="body-small">{paragraphs(opening.message)}</CatchText> : null}
      </CatchDialog>
    </CatchSection>
  );
}

/** One city's people for one notice. */
function GroupPane({controller, data, group}: {controller: NotifySignupsController; data: NotifySignups; group: SignupGroup}) {
  const rows: PersonRow[] = data.signups.map((signup) => ({key: signup.signupId,
    phone: {title: signup.phoneMasked, subtitle: alsoAgreed(signup)}, asked: date(signup.askedAtMillis),
    messaged: signup.messagedAtMillis === null ? "Not yet" : date(signup.messagedAtMillis)}));
  return (
    <>
      <CatchWorkspaceHeader back={{label: "Close", close: true, onPressed: () => controller.open(null)}}
        note={people(group.people)} title={`${group.label}, ${noticeLabel[group.notice].toLowerCase()}`} />
      {controller.groupLoading ? <CatchText as="p" tone="secondary" variant="body-small">Loading people</CatchText> : (
        <CatchStack gap={28}>
          {data.opening ? <OpeningSection canApprove={data.canApproveOpening} controller={controller}
            key={data.opening.reviewHash} opening={data.opening} /> : null}
          {group.interests.length > 0 ? (
            <CatchSection dividers="none" title="What they'd come to">
              <CatchText as="p" variant="body">
                {group.interests.map((interest) => `${interest.label} ${count(interest.people)}`).join(", ")}
              </CatchText>
            </CatchSection>
          ) : null}
          <CatchSection dividers="none" note={rows.length < data.people ? `newest ${count(rows.length)}` : undefined} title="People">
            <CatchTable<PersonRow> columns={personColumns} density="compact" label="People who asked" rowKey="key" rows={rows} />
          </CatchSection>
        </CatchStack>
      )}
    </>
  );
}

/**
 * Get notified: who asked on the website to be messaged on WhatsApp, by city and by what they asked for.
 * Numbers are masked here; the export holds them and records who took it. A city that is open can be told
 * once, after the owner has seen the words and how many people get them.
 */
export function NotifySignupsScreen({controller, onExport}: {controller: NotifySignupsController; onExport: () => void}) {
  const {data, group} = controller;
  if (!data) {
    return (
      <>
        <CatchWorkspaceHeader title="Get notified" />
        <CatchPaneLayout
          main={controller.loadState === "error" ? <CatchEmptyState title="Sign-ups could not be loaded" message={controller.loadError ?? undefined}
            actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={controller.retry} />} /> :
            <CatchText as="p" tone="secondary" variant="body-small">Loading sign-ups</CatchText>}
          pattern="feed"
        />
      </>
    );
  }
  const rows: GroupRow[] = data.groups.map((item) => ({key: groupKey(item), city: {title: item.label, subtitle: noticeLabel[item.notice]},
    people: count(item.people), last7: count(item.last7), messaged: count(item.messaged)}));
  return (
    <>
      <CatchWorkspaceHeader
        actions={<CatchButton label={group ? "Export this list" : "Export all"} size="sm" variant="secondary"
          onPressed={data.groups.length > 0 && !controller.isWorking ? onExport : null} />}
        note="people who asked us to message them on WhatsApp"
        title="Get notified"
      />
      <CatchPaneLayout
        detail={group ? <GroupPane controller={controller} data={data} group={group} /> : undefined}
        detailOpen={group !== null}
        main={data.groups.length === 0 ? (
          <CatchEmptyState message="When someone leaves their number on the homepage or the app page, it shows here." title="No one has asked yet" />
        ) : (
          <CatchStack gap={28}>
            <CatchTable<GroupRow> columns={group ? narrowColumns : groupColumns} density="compact" label="Sign-ups by city" rowKey="key" rows={rows}
              onRowPressed={(row) => controller.open(data.groups.find((item) => groupKey(item) === row.key) ?? null)}
              selectedKey={group ? groupKey(group) : null} />
            {data.complete ? null : <CatchText as="p" tone="secondary" variant="body-small">
              There are more sign-ups than this page can count.</CatchText>}
            <CatchSection empty={<CatchText as="p" tone="secondary" variant="body-small">No one has exported numbers yet.</CatchText>}
              title="Who exported numbers">
              {data.recentExports.length === 0 ? null : data.recentExports.map((item) => (
                <CatchIndexRow key={`${item.atMillis} ${item.byUid}`} subtitle={item.label}
                  title={item.byUid} value={`${people(item.people)}, ${date(item.atMillis)}`} />
              ))}
            </CatchSection>
          </CatchStack>
        )}
        pattern={group ? "list-detail" : "feed"}
      />
    </>
  );
}
