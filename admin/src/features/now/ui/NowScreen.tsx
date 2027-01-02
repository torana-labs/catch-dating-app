import {
  CatchButton,
  CatchEmptyState, CatchErrorState,
  CatchStack,
  CatchFactRow, CatchLinkRow,
  CatchPaneLayout,
  CatchText,
  CatchWorkspaceHeader,
  CatchAdminLoadBoundary,
  CatchSection,
} from "@catch/web-ui";
import type {
  NowDestination,
  NowItem,
  NowModel,
  NowRequest,
  NowTone,
} from "../controllers/useNowController";

const toneColor: Record<NowTone, "danger" | "warning" | "secondary"> = {
  danger: "danger",
  warning: "warning",
  neutral: "secondary",
};

// A plain number strip; PR 3's CatchStat replaces it.
function Stat({label, value}: {label: string; value: number}) {
  return (
    <CatchStack gap={4}>
      <CatchText as="span" tone="secondary" variant="body-small">{label}</CatchText>
      <CatchText numeric as="span" variant="title-top-bar">{value.toLocaleString("en-IN")}</CatchText>
    </CatchStack>
  );
}

/**
 * Needs you: every item waiting on a person in one list, oldest first, beside counts by kind and
 * what ran while the person was away. Rows open in the area that owns them.
 */
export function NowScreen({
  canOpen,
  dateLabel,
  error,
  isLoading,
  model,
  onOpenItem,
  onOpenKind,
  onOpenRequest,
  onRefresh,
  requests = [],
  requestsState = "ready",
}: {
  canOpen: (destination: NowDestination) => boolean;
  dateLabel: string;
  error: string | null;
  isLoading: boolean;
  model: NowModel | null;
  onOpenItem: (item: NowItem) => void;
  onOpenKind: (destination: NowDestination) => void;
  onOpenRequest?: (approvalId: string) => void;
  onRefresh: () => void;
  /** What the person's own assistants ask them to approve. */
  requests?: readonly NowRequest[];
  requestsState?: "loading" | "error" | "ready";
}) {
  const header = (
    <CatchWorkspaceHeader
      actions={<CatchButton label={isLoading ? "Refreshing" : "Refresh"} onPressed={isLoading ? null : onRefresh} size="sm" variant="secondary" />}
      count={model && requestsState === "ready" ? model.waiting + requests.length : undefined}
      note={dateLabel}
      title="Needs you"
    />
  );
  const asked = requests.length > 0 || requestsState === "error" ? (
    <CatchSection title="From your assistants">
      {requestsState === "error" ? (
        <CatchErrorState mode="inline" title="Your assistants' requests could not be loaded"
          onRetry={isLoading ? null : onRefresh} />
      ) : null}
      {requests.map((request) => (
        <CatchLinkRow key={request.id} title={request.title} support={request.subtitle} value={request.waiting ? request.waiting : undefined} onTap={onOpenRequest ? () => onOpenRequest(request.id) : null} />
      ))}
    </CatchSection>
  ) : null;
  if (!model) {
    return (
      <>
        {header}
        <CatchPaneLayout
          main={(
            <CatchStack gap={28}>
              <CatchAdminLoadBoundary error={error} onRetry={onRefresh} state={error ? "error" : "loading"} what="what needs you">{null}</CatchAdminLoadBoundary>
              {asked}
            </CatchStack>
          )}
          pattern="feed"
        />
      </>
    );
  }
  const oldest = (
    <CatchStack gap={28}>
      {error ? <CatchText as="p" tone="danger" variant="body-meta">{error} The list below is from the last load.</CatchText> : null}
      <CatchStack direction="row" gap={28} wrap>
        <Stat label="Waiting on you" value={model.waiting} />
        <Stat label="Over 2 days" value={model.overTwoDays} />
        {model.completedPayments !== null ? <Stat label="Completed payments" value={model.completedPayments} /> : null}
        {model.activeHosts !== null ? <Stat label="Active host claims" value={model.activeHosts} /> : null}
        {model.signupsThisWeek !== null ? <Stat label="Signups this week" value={model.signupsThisWeek} /> : null}
        {model.completedProfiles !== null ? <Stat label="Completed profiles" value={model.completedProfiles} /> : null}
      </CatchStack>
      {asked}
      <CatchSection title="Oldest first">
        {model.items.length === 0 ? (
          <CatchEmptyState kind="done" title={asked ? "Nothing else is waiting on you" : "Nothing is waiting on you"} />
        ) : model.items.map((item) => (
          <CatchLinkRow
            key={item.id}
            onTap={canOpen(item.destination) ? () => onOpenItem(item) : null}
            support={item.subtitle}
            title={item.title}
            value={item.waiting ?? undefined}
          />
        ))}
      </CatchSection>
    </CatchStack>
  );
  const aside = (
    <CatchStack gap={28}>
      <CatchSection title="By kind">
        {model.kinds.map((kind) => (
          <CatchLinkRow key={kind.destination} title={kind.title} support={kind.summary} value={String(kind.count)} onTap={canOpen(kind.destination) ? () => onOpenKind(kind.destination) : null} />
        ))}
      </CatchSection>
      {model.sources.length > 0 ? (
        <CatchSection title="Data sources">
          {model.sources.map((source) => (
            <CatchFactRow key={source.id} label={source.title} badge={{label: source.tone === "success" ? "Fresh" : source.tone === "warning" ? "Check" : "Blocked", tone: source.tone}} support={source.detail} />
          ))}
        </CatchSection>
      ) : null}
    </CatchStack>
  );
  return (
    <>
      {header}
      <CatchPaneLayout aside={aside} main={oldest} pattern="feed" />
    </>
  );
}
