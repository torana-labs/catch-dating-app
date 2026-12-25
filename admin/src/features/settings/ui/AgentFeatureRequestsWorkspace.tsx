import {CatchButton, CatchEmptyState, CatchIndexRow, CatchSection, CatchStack, CatchText} from "@catch/web-ui";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import type {AgentFeatureRequest} from "../api/agentFeatureRequestsRepository";
import type {AgentFeatureRequestsController} from "../controllers/useAgentFeatureRequests";

const fitLabels: Record<AgentFeatureRequest["fit"], string> = {
  nothing: "Nothing fits",
  partly: "Partly possible",
  declined: "Turned down our way",
};

const sourceOf = (request: AgentFeatureRequest) => [request.organizerName ?? "Organizer no longer listed", request.eventKind]
  .filter(Boolean).join(" · ");

/** What organizers asked their own agents for that the agents' tools can't do. */
export function AgentFeatureRequestsWorkspace({controller: {pages, requests}}: {controller: AgentFeatureRequestsController}) {
  return (
    <CatchSection title="What agents couldn't do">
      <CatchStack gap={12}>
        <CatchText as="p" variant="body-small" tone="secondary">
          Requests organizers made that no tool covers, as their agents described them. Agents don't always report one.
        </CatchText>
        {pages.isPending ? <CatchText as="p" variant="body-small" tone="secondary">Loading requests…</CatchText> : null}
        {pages.isError ? (
          <CatchEmptyState title="Requests couldn't be loaded" message="Check your connection and try again."
            actions={<CatchButton label="Try again" variant="secondary" onPressed={() => void pages.refetch()} />} />
        ) : null}
        {pages.isSuccess && requests.length === 0 ? (
          <CatchText as="p" variant="body-small" tone="secondary">No agent has reported anything yet.</CatchText>
        ) : null}
        {requests.length ? <CatchStack gap={0}>{requests.map((request) => (
          <CatchIndexRow key={request.featureRequestId} density="regular" title={request.request} subtitle={sourceOf(request)} wrap
            status={fitLabels[request.fit]} body={request.offered ? `Offered instead: ${request.offered}` : undefined}
            meta={`${request.agentName} · ${shortDateLabel(request.at)}`} />
        ))}</CatchStack> : null}
        {pages.hasNextPage ? <CatchButton label="Show more" variant="secondary"
          onPressed={pages.isFetchingNextPage ? null : () => void pages.fetchNextPage()} /> : null}
      </CatchStack>
    </CatchSection>
  );
}
