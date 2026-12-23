import {CatchButton, CatchEmptyState, CatchIndexRow, CatchSheet, CatchStack, CatchText} from "@catch/web-ui";
import type {AssistantActivityEntry} from "../api/assistantConnectionRepository";
import {useAssistantActivity} from "../controllers/useAssistantActivity";

const outcomes: Record<AssistantActivityEntry["outcome"], string> = {
  done: "Looked up", previewed: "Previewed", saved: "Saved", asked: "Asked for approval",
  approved: "Approved", declined: "Declined", refused: "Refused", failed: "Failed",
};
const timeLabel = (at: string) => new Intl.DateTimeFormat("en-IN",
  {day: "numeric", month: "short", hour: "numeric", minute: "2-digit"}).format(new Date(at));

/** "hosts.settleDuplicate" reads "Hosts: settle duplicate". */
export function actionLabel(action: string): string {
  const [subject = "", ...rest] = action.split(/[.:]/u)
    .map((part) => part.replace(/([a-z])([A-Z])/gu, "$1 $2").replace(/[-_]/gu, " ").toLowerCase());
  const label = subject.charAt(0).toUpperCase() + subject.slice(1);
  return rest.length ? `${label}: ${rest.join(", ")}` : label;
}

/** Every call an assistant made in the last 30 days, and what became of its requests. */
export function AssistantActivitySheet({clientId, name, onClose}: {clientId: string; name: string; onClose: () => void}) {
  const {entries, pages} = useAssistantActivity(clientId);
  return (
    <CatchSheet recipe="standard" open onClose={onClose} title={`What ${name} did`} subtitle="The last 30 days">
      <CatchStack gap={12}>
        {pages.isPending ? <CatchText as="p" variant="body-small" tone="secondary">Loading what it did…</CatchText> : null}
        {pages.isError ? <CatchEmptyState title="This couldn't be loaded" message="Check your connection and try again."
          actions={<CatchButton label="Try again" variant="secondary" onPressed={() => void pages.refetch()} />} /> : null}
        {pages.data && !entries.length ? <CatchText as="p" variant="body-small" tone="secondary">Nothing in the last 30 days.</CatchText> : null}
        {entries.map((entry) => (
          <CatchIndexRow key={entry.activityId} title={actionLabel(entry.action)} titleVariant="bodyM"
            subtitle={timeLabel(entry.at)} status={outcomes[entry.outcome]} />
        ))}
        {pages.hasNextPage ? <CatchButton label="Show more" variant="secondary"
          onPressed={pages.isFetchingNextPage ? null : () => void pages.fetchNextPage()} /> : null}
      </CatchStack>
    </CatchSheet>
  );
}
