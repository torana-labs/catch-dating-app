import {
  CatchButton,
  CatchEmptyState,
  CatchStack,
  CatchIndexRow,
  CatchPaneLayout,
  CatchText,
  CatchWorkspaceHeader,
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

function Waiting({item}: {item: NowItem}) {
  return item.waiting ? (
    <CatchText as="span" tone={toneColor[item.tone]} variant="label-action">{item.waiting}</CatchText>
  ) : null;
}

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
    <CatchStack gap={12}>
      <CatchText as="h2" variant="title-row">From your assistants</CatchText>
      {requestsState === "error" ? (
        <CatchEmptyState title="Your assistants' requests could not be loaded"
          actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={isLoading ? null : onRefresh} />} />
      ) : null}
      {requests.map((request) => (
        <CatchIndexRow
          key={request.id}
          onTap={onOpenRequest ? () => onOpenRequest(request.id) : null}
          subtitle={request.subtitle}
          title={request.title}
          trailing={request.waiting ? <CatchText as="span" tone="secondary" variant="label-action">{request.waiting}</CatchText> : null}
        />
      ))}
    </CatchStack>
  ) : null;
  if (!model) {
    return (
      <>
        {header}
        <CatchPaneLayout
          main={(
            <CatchStack gap={28}>
              <CatchText as="p" tone={error ? "danger" : "secondary"} variant="body-small">{error ?? "Loading what needs you"}</CatchText>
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
      <CatchStack gap={12}>
        <CatchText as="h2" variant="title-row">Oldest first</CatchText>
        {model.items.length === 0 ? (
          <CatchText as="p" tone="secondary" variant="body-small">{asked ? "Nothing else is waiting on you." : "Nothing is waiting on you."}</CatchText>
        ) : model.items.map((item) => (
          <CatchIndexRow
            key={item.id}
            onTap={canOpen(item.destination) ? () => onOpenItem(item) : null}
            subtitle={item.subtitle}
            title={item.title}
            trailing={<Waiting item={item} />}
          />
        ))}
      </CatchStack>
    </CatchStack>
  );
  const aside = (
    <CatchStack gap={28}>
      <CatchStack gap={12}>
        <CatchText as="h2" variant="title-row">By kind</CatchText>
        {model.kinds.map((kind) => (
          <CatchIndexRow
            key={kind.destination}
            onTap={canOpen(kind.destination) ? () => onOpenKind(kind.destination) : null}
            subtitle={kind.summary}
            title={kind.title}
            trailing={<CatchText as="span" variant="label-action">{String(kind.count)}</CatchText>}
          />
        ))}
      </CatchStack>
      {model.sources.length > 0 ? (
        <CatchStack gap={12}>
          <CatchText as="h2" variant="title-row">Data sources</CatchText>
          {model.sources.map((source) => (
            <CatchIndexRow
              key={source.id}
              subtitle={source.detail}
              title={source.title}
              trailing={<CatchText as="span" tone={source.tone} variant="label-action">
                {source.tone === "success" ? "Fresh" : source.tone === "warning" ? "Check" : "Blocked"}
              </CatchText>}
            />
          ))}
        </CatchStack>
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
