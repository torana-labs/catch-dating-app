import {CatchButton, CatchField, CatchNotice, CatchStack} from "@catch/web-ui";
import type {DecisionHandler} from "../../../shared/controllers/marketingReviewDecisionHelpers";
import type {
  AdminRecordMarketingReviewDecisionResponse,
  MarketingOpsDecision,
  MarketingOpsTargetType,
} from "../../../shared/types/adminTypes";
import {plainWords} from "../controllers/marketingDraftHelpers";

/** The note and decisions that end a review; after one is recorded, its receipt. */
function DecisionFooter({
  approvalDisabledReason,
  defaultNote,
  edits,
  inFlight,
  localDecision,
  note,
  noteLines = 3,
  onDecision,
  onNoteChange,
  showExportReady = false,
  targetId,
  targetType,
}: {
  approvalDisabledReason?: string;
  defaultNote: string;
  edits: Record<string, unknown>;
  inFlight?: boolean;
  localDecision?: AdminRecordMarketingReviewDecisionResponse;
  note: string;
  noteLines?: number;
  onDecision: DecisionHandler;
  onNoteChange: (value: string) => void;
  showExportReady?: boolean;
  targetId: string;
  targetType: MarketingOpsTargetType;
}) {
  if (localDecision) {
    return (
      <CatchNotice
        body={localDecision.decisionPath}
        recipe="inline"
        title={plainWords(localDecision.decisionStatus)}
        tone="success"
      />
    );
  }
  const decide = (decision: MarketingOpsDecision) => () =>
    void onDecision({targetType, targetId, decision, edits, defaultNote});
  const approvalBlocked = Boolean(inFlight || approvalDisabledReason);
  return (
    <CatchStack gap={12}>
      <CatchField maxLines={noteLines} onChanged={onNoteChange} recipe="input" title="Review note" value={note} />
      <CatchStack direction="row" gap={8} wrap>
        <CatchButton
          label={inFlight ? "Saving" : "Approve"}
          onPressed={approvalBlocked ? null : decide("approve")}
          size="sm"
        />
        <CatchButton label="Needs changes" onPressed={inFlight ? null : decide("needs_changes")} size="sm" variant="secondary" />
        <CatchButton label="Hold" onPressed={inFlight ? null : decide("hold")} size="sm" variant="secondary" />
        <CatchButton label="Reject" onPressed={inFlight ? null : decide("reject")} size="sm" variant="secondary" />
        {showExportReady ? (
          <CatchButton
            label="Export ready"
            onPressed={approvalBlocked ? null : decide("export_ready")}
            size="sm"
            variant="secondary"
          />
        ) : null}
      </CatchStack>
      {approvalDisabledReason ? (
        <CatchNotice body={approvalDisabledReason} recipe="inline" title="Approval blocked" tone="warning" />
      ) : null}
    </CatchStack>
  );
}

export const marketingReviewPanels = {DecisionFooter};
