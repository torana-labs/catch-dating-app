import {brand} from "@catch/brand";
import {
  CatchBadge,
  CatchButton,
  CatchCheckboxInput,
  CatchEmptyState,
  CatchField,
  CatchForm,
  CatchIndexRow,
  CatchMetaRow,
  CatchMetricSection,
  CatchNotice,
  CatchPageTabBar,
  CatchRail,
  CatchSection,
  CatchStack,
  CatchSurface,
  CatchText,
} from "@catch/web-ui";
import type {DecisionHandler} from "../../../shared/controllers/marketingReviewDecisionHelpers";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import type {
  AdminRecordMarketingReviewDecisionResponse,
  MarketingAppScreenshotCapture,
  MarketingContentDraft,
  MarketingContentDraftSlide,
  MarketingContentDraftType,
  MarketingOpsBridge,
} from "../../../shared/types/adminTypes";
import {
  boardColumns,
  draftLabel,
  draftTitle,
  draftTypeForDraft,
  exportBlockerForDraft,
  nextActionForDraft,
  plainWords,
  verifiedEventCandidates,
} from "../controllers/marketingDraftHelpers";
import type {MarketingTypeFilter} from "../controllers/useMarketingOpsController";
import {marketingPreviewPanels} from "./marketingPreviewPanels";
import {marketingReviewPanels} from "./marketingReviewPanels";
import {marketingWorkflowPanels} from "./marketingWorkflowPanels";

type SlideChange = (draftId: string, slideId: string, patch: Partial<MarketingContentDraftSlide>) => void;
type DraftChange = (draftId: string, patch: Partial<MarketingContentDraft>) => void;

/** Posts: one column per stage, a row opens its draft. */
function MarketingPostsWorkspace({
  bridge,
  onDraftSelect,
  typeFilter,
}: {
  bridge: MarketingOpsBridge;
  onDraftSelect: (draftId: string) => void;
  typeFilter: MarketingTypeFilter;
}) {
  const columns = boardColumns(bridge.contentDrafts.filter((draft) =>
    typeFilter === "all" || draftTypeForDraft(draft) === typeFilter));
  return (
    <>
      <CatchMetricSection
        label="Posts this week"
        metrics={[
          {label: "Drafts", value: String(bridge.summary.contentDrafts)},
          {label: "Export ready", value: String(bridge.summary.exportReadyDrafts)},
          {label: "Verified pool", value: String(bridge.summary.approvedCandidates)},
        ]}
        recipe="inline"
      />
      <CatchRail itemWidth={260} label="Posts by stage" wrap="never">
        {columns.map((column) => (
          <CatchSection
            count={column.drafts.length}
            dividers="none"
            empty={<CatchText as="p" tone="secondary" variant="body-small">{column.emptyText}</CatchText>}
            key={column.id}
            title={column.title}
          >
            {column.drafts.map((draft) => {
              const draftType = draftTypeForDraft(draft);
              const role = draftType === "event_highlights" ? "event" : "feature";
              const count = draft.slides.filter((slide) => slide.role === role).length;
              return (
                <CatchIndexRow
                  density="regular"
                  footer={(
                    <>
                      <CatchBadge label={plainWords(draft.reviewState)} />
                      <CatchBadge label={role === "event" ? `${count} events` : `${count} shots`} />
                    </>
                  )}
                  key={draft.id}
                  meta={nextActionForDraft(draft)}
                  onTap={() => onDraftSelect(draft.id)}
                  subtitle={`${draftLabel(draftType)} · ${draft.cityId} · ${draft.weekStart}`}
                  title={draftTitle(draft)}
                  wrap
                />
              );
            })}
          </CatchSection>
        ))}
      </CatchRail>
    </>
  );
}

function MarketingDraftComposer({
  appCaptures,
  bridge,
  draft,
  editSize,
  editTooLarge,
  inFlight,
  localDecisions,
  notes,
  onDecision,
  onDraftChange,
  onNoteChange,
  onRightsConfirmedChange,
  onSlideChange,
  onStepChange,
  rightsConfirmed,
  stepIndex,
}: {
  appCaptures: MarketingAppScreenshotCapture[];
  bridge: MarketingOpsBridge;
  draft: MarketingContentDraft;
  editSize: number;
  editTooLarge: boolean;
  inFlight: Record<string, boolean>;
  localDecisions: Record<string, AdminRecordMarketingReviewDecisionResponse>;
  notes: Record<string, string>;
  onDecision: DecisionHandler;
  onDraftChange: DraftChange;
  onNoteChange: (key: string, value: string) => void;
  onRightsConfirmedChange: (confirmed: boolean) => void;
  onSlideChange: SlideChange;
  onStepChange: (stepIndex: number) => void;
  rightsConfirmed: boolean;
  stepIndex: number;
}) {
  const operationPending = useAdminOperationPending();
  const draftType = draftTypeForDraft(draft);
  const key = `content_draft:${draft.id}`;
  const steps = draftType === "event_highlights" ?
    ["Review included events", "Order & copy", "Brand & compliance", "Export"] :
    ["Review source media", "Copy & layout", "Brand & compliance", "Export"];
  const step = Math.min(Math.max(stepIndex, 0), steps.length - 1);
  const approvalDisabledReason = exportBlockerForDraft(draft) ??
    (!rightsConfirmed ? "Confirm image and media rights before approval or export-ready review." :
      editTooLarge ? "Reduce the serialized edit payload before recording a decision." : undefined);

  return (
    <CatchForm aria-label="Draft" onSubmit={(event) => event.preventDefault()} pending={operationPending}>
      <CatchStack gap={28}>
        <CatchPageTabBar
          label="Draft steps"
          onChanged={(value) => onStepChange(Number(value))}
          options={steps.map((label, index) => ({value: String(index), label: `${index + 1}. ${label}`}))}
          selected={String(step)}
          size="sm"
        />
        {step === 0 ? (
          draftType === "event_highlights" ? (
            <EventPickStep bridge={bridge} draft={draft} />
          ) : (
            <FeaturePickStep appCaptures={appCaptures} draft={draft} onSlideChange={onSlideChange} />
          )
        ) : step === 1 ? (
          <CopyStep draft={draft} draftType={draftType} onDraftChange={onDraftChange} onSlideChange={onSlideChange} />
        ) : step === 2 ? (
          <ComplianceStep
            draft={draft}
            draftType={draftType}
            onRightsConfirmedChange={onRightsConfirmedChange}
            rightsConfirmed={rightsConfirmed}
          />
        ) : (
          <CatchSection dividers="none" note="Manual Instagram upload" title="Preview & export">
            <CatchStack gap={28}>
              <marketingPreviewPanels.MarketingDraftPreview additionalExportBlocker={approvalDisabledReason} draft={draft} />
              <CatchMetaRow
                entries={[
                  {label: "Draft state", value: "Unsaved session working copy until persisted by its owning workflow"},
                  {
                    label: "Rights confirmation",
                    value: rightsConfirmed ? "Confirmed for this review session" : "Not confirmed",
                    tone: rightsConfirmed ? undefined : "warning",
                  },
                  {label: "Serialized decision edits", value: `${editSize.toLocaleString()} / 50,000 characters`},
                ]}
              />
              <marketingReviewPanels.DecisionFooter
                approvalDisabledReason={approvalDisabledReason}
                defaultNote={`Content draft ${draft.id} reviewed for export.`}
                edits={draft as unknown as Record<string, unknown>}
                inFlight={inFlight[key]}
                localDecision={localDecisions[key]}
                note={notes[key] ?? ""}
                onDecision={onDecision}
                onNoteChange={(value) => onNoteChange(key, value)}
                showExportReady
                targetId={draft.id}
                targetType="content_draft"
              />
            </CatchStack>
          </CatchSection>
        )}
        <CatchStack direction="row" gap={8} wrap>
          {step > 0 ? (
            <CatchButton
              label={`Back to ${steps[step - 1]}`}
              onPressed={() => onStepChange(step - 1)}
              size="sm"
              variant="secondary"
            />
          ) : null}
          {step < steps.length - 1 ? (
            <CatchButton label={`Next: ${steps[step + 1]}`} onPressed={() => onStepChange(step + 1)} size="sm" />
          ) : null}
        </CatchStack>
      </CatchStack>
    </CatchForm>
  );
}

function EventPickStep({bridge, draft}: {bridge: MarketingOpsBridge; draft: MarketingContentDraft}) {
  const included = draft.slides.filter((slide) => slide.role === "event");
  const includedIds = new Set(included.map((slide) => slide.eventCandidateId).filter(Boolean));
  return (
    <CatchSection dividers="none" note={`${included.length} included`} title="Review included events">
      <CatchStack gap={16}>
        <CatchText as="p" tone="secondary" variant="body-small">
          This step is read-only event selection visibility for the current draft.
          Event sourcing, verification, canonical imports, booking, payments, and
          waitlists stay in Intake, Events, and Organizers.
        </CatchText>
        <CatchSection empty={<CatchEmptyState title="No verified events are available for this draft." variant="inline" />}>
          {verifiedEventCandidates(bridge.eventCandidates).map((event) => {
            const inDraft = includedIds.has(event.id);
            return (
              <CatchIndexRow
                density="regular"
                key={event.id}
                status={inDraft ? "In draft" : "Verified"}
                statusTone={inDraft ? "success" : "secondary"}
                subtitle={`${event.category} / ${event.neighborhood} / ${event.startDate}`}
                title={event.title}
              />
            );
          })}
        </CatchSection>
      </CatchStack>
    </CatchSection>
  );
}

function FeaturePickStep({
  appCaptures,
  draft,
  onSlideChange,
}: {
  appCaptures: MarketingAppScreenshotCapture[];
  draft: MarketingContentDraft;
  onSlideChange: SlideChange;
}) {
  const frames = draft.slides.filter((slide) => slide.role === "feature");
  return (
    <CatchSection dividers="none" note={`${frames.length} frames`} title="Pick feature shots">
      <CatchStack gap={16}>
        <CatchText as="p" tone="secondary" variant="body-small">
          Pair each feature frame with one approved app screenshot from the media
          library. Copy comes next.
        </CatchText>
        {frames.length === 0 ? (
          <CatchEmptyState title="No feature frames are available in this draft." variant="inline" />
        ) : (
          <CatchRail itemWidth={320} label="Feature frames" wrap="always">
            {frames.map((slide, index) => (
              <CatchSurface as="article" key={slide.id}>
                <CatchText tone="secondary" variant="body-meta">Frame {index + 1}</CatchText>
                <CatchText as="h3" variant="label-action">{slide.headline}</CatchText>
                <marketingWorkflowPanels.MarketingSlideImageEditor
                  appCaptures={appCaptures}
                  image={slide.image ?? null}
                  onChange={(image) => onSlideChange(draft.id, slide.id, {image})}
                  slideId={slide.id}
                />
              </CatchSurface>
            ))}
          </CatchRail>
        )}
      </CatchStack>
    </CatchSection>
  );
}

function CopyStep({
  draft,
  draftType,
  onDraftChange,
  onSlideChange,
}: {
  draft: MarketingContentDraft;
  draftType: MarketingContentDraftType;
  onDraftChange: DraftChange;
  onSlideChange: SlideChange;
}) {
  return (
    <>
      <CatchSection
        dividers="none"
        note={`${draft.slides.length} slides`}
        title={draftType === "event_highlights" ? "Order & copy" : "Copy & layout"}
      >
        <CatchRail itemWidth={320} label="Slides" wrap="always">
          {draft.slides.map((slide, index) => (
            <CatchSurface as="article" key={slide.id}>
              <CatchStack direction="row" justify="between">
                <CatchText tone="secondary" variant="body-meta">
                  {String(index + 1).padStart(2, "0")} / {slide.role}
                </CatchText>
                {slide.eventCandidateId ? <CatchBadge label={slide.eventCandidateId} /> : null}
              </CatchStack>
              <CatchField
                onChanged={(value) => onSlideChange(draft.id, slide.id, {headline: value})}
                recipe="input"
                title="Headline"
                value={slide.headline}
              />
              <CatchField
                maxLines={3}
                onChanged={(value) => onSlideChange(draft.id, slide.id, {body: value})}
                recipe="input"
                title="Body"
                value={slide.body}
              />
            </CatchSurface>
          ))}
        </CatchRail>
      </CatchSection>
      <CatchSection dividers="none" note="Manual upload copy" title="Caption">
        <CatchStack gap={12}>
          <CatchField
            maxLines={10}
            onChanged={(value) => onDraftChange(draft.id, {caption: value})}
            recipe="input"
            title="Caption"
            value={draft.caption}
          />
          <CatchStack direction="row" gap={8} wrap>
            {draft.ctas.map((cta) => <CatchBadge key={cta.id} label={`CTA / ${cta.label}`} />)}
          </CatchStack>
        </CatchStack>
      </CatchSection>
    </>
  );
}

function ComplianceStep({
  draft,
  draftType,
  onRightsConfirmedChange,
  rightsConfirmed,
}: {
  draft: MarketingContentDraft;
  draftType: MarketingContentDraftType;
  onRightsConfirmedChange: (confirmed: boolean) => void;
  rightsConfirmed: boolean;
}) {
  const checks = draftType === "event_highlights" ? [
    "Source verified",
    "Dates, venue, and price confirmed",
    `No ${brand.name}-host implication`,
    "No singles-only claim unless source says it",
    "Image rights cleared",
  ] : [
    "Approved screenshots",
    "Accurate feature behavior",
    "Brand contract followed",
    "No unsupported product claim",
    "Image rights cleared",
  ];
  return (
    <>
      <CatchSection note={draft.brandContract.rendererStatus} title="Brand & compliance check">
        {checks.map((check) => (
          <CatchIndexRow
            density="compact"
            key={check}
            subtitle="Required before marking the draft export ready."
            title={check}
          />
        ))}
        <CatchCheckboxInput
          label={`I verified that every image and media asset in this draft has appropriate usage rights or is an approved ${brand.name}-owned capture.`}
          onChanged={onRightsConfirmedChange}
          value={rightsConfirmed}
        />
      </CatchSection>
      <CatchSection dividers="none" note={draft.aspectRatio} title="Brand contract">
        <CatchMetaRow
          entries={[
            {label: "Wordmark", value: draft.brandContract.logo},
            {label: "Headlines", value: draft.brandContract.headlineFont},
            {label: "Labels", value: draft.brandContract.labelFont},
            {label: "Body", value: draft.brandContract.bodyFont},
            {label: "Export", value: draft.delivery?.finalImageExport ?? "1080x1350 PNG"},
          ]}
        />
      </CatchSection>
    </>
  );
}

/** Diagnostics: what Marketing may write, and the commands behind the dashboard. */
function MarketingActionBoundaryPanel({bridge}: {bridge: MarketingOpsBridge}) {
  const commands = Object.entries(bridge.commands);
  return (
    <CatchSection dividers="none" note="manual export" title="Marketing action boundary">
      <CatchStack gap={16}>
        <CatchNotice
          body="Marketing consumes reviewed source-backed leads and draft records. App supply changes stay in Intake, Events, and Organizers."
          recipe="inline"
          title="Content packaging only"
          tone="neutral"
        />
        <CatchMetaRow
          entries={[
            {label: "Dashboard read", value: "marketingOpsDashboards/current"},
            {label: "Run snapshot", value: `${bridge.runPlan.id} / ${bridge.weekStart}`},
            {label: "Allowed writes", value: "marketingReviewDecisions/{decisionId} and content drafts"},
            {label: "Callables", value: "adminRecordMarketingReviewDecision + adminCreateMarketingContentDraft"},
            {label: "Manual output", value: `PNG export and Instagram upload outside ${brand.name}`},
            {
              label: "Blocked here",
              value: "events/{id}, externalEvents/{id}, organizer imports, booking, payments, direct posting",
            },
          ]}
        />
        {commands.length > 0 ? (
          <CatchMetaRow columns={1} entries={commands.map(([label, command]) => ({label, value: command}))} />
        ) : (
          <CatchEmptyState title="No generated marketing commands are attached to this dashboard." variant="inline" />
        )}
      </CatchStack>
    </CatchSection>
  );
}

export const marketingComposerPanels = {
  MarketingActionBoundaryPanel,
  MarketingDraftComposer,
  MarketingPostsWorkspace,
};
