import {
  CatchAppCaptureImage,
  CatchBadge,
  CatchButton,
  CatchEmptyState,
  CatchField,
  CatchForm,
  CatchIndexRow,
  CatchMetaRow,
  CatchMetricSection,
  CatchNotice,
  CatchRail,
  CatchSection,
  CatchStack,
  CatchSurface,
  CatchText,
} from "@catch/web-ui";
import {publishabilityLabel, type DecisionHandler} from "../../../shared/controllers/marketingReviewDecisionHelpers";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import type {
  AdminRecordMarketingReviewDecisionResponse,
  MarketingAppFeatureMedia,
  MarketingContentDraftType,
  MarketingOpsBridge,
  MarketingRecommendationItem,
  MarketingRecommendationSet,
} from "../../../shared/types/adminTypes";
import {appScreenshotPreviewUrl} from "../assets/marketingAppScreenshotAssets";
import {guideNextAction, plainWords, verifiedEventCandidates} from "../controllers/marketingDraftHelpers";
import {marketingPreviewPanels} from "./marketingPreviewPanels";
import {marketingReviewPanels} from "./marketingReviewPanels";
import {marketingWorkflowPanels} from "./marketingWorkflowPanels";

interface RecommendationActions {
  inFlight: Record<string, boolean>;
  localDecisions: Record<string, AdminRecordMarketingReviewDecisionResponse>;
  notes: Record<string, string>;
  onDecision: DecisionHandler;
  onItemChange: (setId: string, itemId: string, patch: Partial<MarketingRecommendationItem>) => void;
  onNoteChange: (key: string, value: string) => void;
}

function MarketingEventLibrary({bridge, ...actions}: {bridge: MarketingOpsBridge} & RecommendationActions) {
  const events = verifiedEventCandidates(bridge.eventCandidates);
  return (
    <>
      <CatchSection dividers="none" note={`${events.length} usable`} title="Verified event pool">
        <CatchStack gap={16}>
          <CatchText as="p" tone="secondary" variant="body-small">
            Marketing can curate approved event lead records here. Crawl setup,
            source inbox triage, event editing, canonical imports, and
            verification actions stay in Intake, Events, and Organizers.
          </CatchText>
          <CatchSection empty={<CatchEmptyState title="No verified events are currently available." variant="inline" />}>
            {events.map((event) => (
              <CatchIndexRow
                body={event.publicDescription}
                density="regular"
                key={event.id}
                meta={[event.venue, event.neighborhood, event.startDate, event.price].filter(Boolean).join(" · ")}
                subtitle={`${event.category} · ${plainWords(event.reviewState)}`}
                title={event.title}
                trailing={event.sourceUrl ? (
                  <CatchButton
                    href={event.sourceUrl}
                    label="Source"
                    newTab
                    semanticsLabel={`Source for ${event.title}`}
                    size="sm"
                    trailingIcon="openExternal"
                    variant="secondary"
                  />
                ) : undefined}
                wrap
              />
            ))}
          </CatchSection>
        </CatchStack>
      </CatchSection>
      <CatchSection dividers="none" note="Choose one direction" title="Shortlist variants">
        <CatchStack gap={28}>
          <CatchText as="p" tone="secondary" variant="body-small">
            These are alternate editorial treatments built from the same reviewed
            candidate pool. Singles-friendly is the default for third-party
            events. Singles-social should stay blocked unless the source
            explicitly says the event is for singles, dating, or mixers.
          </CatchText>
          {bridge.recommendationSets.map((set) => <RecommendationSet key={set.id} set={set} {...actions} />)}
        </CatchStack>
      </CatchSection>
    </>
  );
}

function RecommendationSet({
  inFlight,
  localDecisions,
  notes,
  onDecision,
  onItemChange,
  onNoteChange,
  set,
}: {set: MarketingRecommendationSet} & RecommendationActions) {
  const operationPending = useAdminOperationPending();
  return (
    <CatchSection
      dividers="none"
      kicker={`${set.tone} / ${set.status}`}
      note={`${set.items.length} picks`}
      title={set.title}
    >
      <CatchStack gap={16}>
        <CatchText as="p" tone="secondary" variant="body-small">{set.explanation}</CatchText>
        {set.status.startsWith("blocked") ? (
          <CatchNotice
            body="No sourced candidates currently match this tone."
            recipe="inline"
            title="Variant blocked"
            tone="warning"
          />
        ) : null}
        {set.items.map((item) => {
          const key = `recommendation_item:${item.id}`;
          return (
            <CatchForm
              aria-label={item.title}
              key={item.id}
              onSubmit={(event) => event.preventDefault()}
              pending={operationPending}
            >
              <CatchSurface>
                <CatchField
                  keyboardType="number"
                  onChanged={(value) => onItemChange(set.id, item.id, {rank: Number(value) || item.rank})}
                  recipe="input"
                  title="Rank"
                  value={String(item.rank)}
                />
                <CatchField
                  onChanged={(value) => onItemChange(set.id, item.id, {title: value})}
                  recipe="input"
                  title="Title"
                  value={item.title}
                />
                <CatchField
                  maxLines={2}
                  onChanged={(value) => onItemChange(set.id, item.id, {inclusionReason: value})}
                  recipe="input"
                  title="Inclusion reason"
                  value={item.inclusionReason}
                />
                <marketingReviewPanels.DecisionFooter
                  defaultNote={`Recommendation ${item.title} reviewed for ${set.tone}.`}
                  edits={item as unknown as Record<string, unknown>}
                  inFlight={inFlight[key]}
                  localDecision={localDecisions[key]}
                  note={notes[key] ?? ""}
                  noteLines={2}
                  onDecision={onDecision}
                  onNoteChange={(value) => onNoteChange(key, value)}
                  targetId={item.id}
                  targetType="recommendation_item"
                />
              </CatchSurface>
            </CatchForm>
          );
        })}
      </CatchStack>
    </CatchSection>
  );
}

function MarketingMediaLibrary({media}: {media: MarketingAppFeatureMedia | null}) {
  if (!media) {
    return (
      <CatchEmptyState
        message="The marketing dashboard has no app screenshot metadata yet, so the existing screenshot capture manifest is not attached."
        title="App media pipeline not generated"
      />
    );
  }
  return (
    <>
      <CatchSection dividers="none" note={plainWords(media.status)} title="Media library">
        <CatchStack gap={16}>
          <CatchText as="p" tone="secondary" variant="body-small">
            App screenshot inventory for feature explainers. These assets come
            from the deterministic app media pipeline.
          </CatchText>
          <CatchMetricSection
            label="App screenshots"
            metrics={[
              {label: "Active", value: `${media.summary.activeCaptures}/${media.summary.totalCaptures}`},
              {label: "Member", value: String(media.summary.memberCaptures)},
              {label: "Host", value: String(media.summary.hostCaptures)},
            ]}
            recipe="inline"
          />
          <CatchRail itemWidth={220} label="App screenshots" wrap="always">
            {media.captures.map((capture) => <CaptureCard capture={capture} key={capture.id} />)}
          </CatchRail>
        </CatchStack>
      </CatchSection>
      <CatchSection dividers="none" note={media.sourceDocs.pipelineDoc} title="Media automation">
        <CatchMetaRow
          columns={1}
          entries={Object.entries(media.commands).map(([label, command]) => ({label, value: command}))}
        />
      </CatchSection>
      <CatchSection dividers="none" note="Backend required" title="Direct Instagram publishing">
        <CatchNotice
          body="The admin can approve drafts now. Token handling, hosted assets, retries, and publish audit logs still need a backend job."
          recipe="inline"
          title="Not a browser-only action"
          tone="warning"
        />
      </CatchSection>
      <marketingWorkflowPanels.MarketingFeatureDropView appCaptures={media.captures} />
    </>
  );
}

function CaptureCard({capture}: {capture: MarketingAppFeatureMedia["captures"][number]}) {
  const previewUrl = appScreenshotPreviewUrl(capture);
  return (
    <CatchSurface as="article">
      {previewUrl ? (
        <CatchAppCaptureImage alt={capture.alt} height={874} src={previewUrl} width={402} />
      ) : (
        <CatchEmptyState title="No preview" variant="inline" />
      )}
      <CatchText tone="secondary" variant="body-meta">{capture.audience} / {capture.walkthroughStep}</CatchText>
      <CatchText as="h3" variant="label-action">{capture.surface}</CatchText>
      <CatchText as="p" tone="secondary" variant="body-small">{capture.caption}</CatchText>
      <CatchStack direction="row" gap={8} wrap>
        <CatchBadge label={capture.status} />
        <CatchBadge label={plainWords(capture.assetState)} />
      </CatchStack>
    </CatchSurface>
  );
}

function MarketingNewPost({
  bridge,
  inFlight,
  onCreateDraft,
}: {
  bridge: MarketingOpsBridge;
  inFlight: Record<string, boolean>;
  onCreateDraft: (draftType: MarketingContentDraftType) => Promise<void>;
}) {
  const operationPending = useAdminOperationPending();
  const createAction = (draftType: MarketingContentDraftType) => ({
    label: "Create draft",
    onPressed: operationPending || inFlight[`create:${draftType}`] ? undefined : () => void onCreateDraft(draftType),
    variant: "primary" as const,
  });
  return (
    <CatchSection>
      <CatchIndexRow
        action={createAction("event_highlights")}
        body={`${bridge.summary.approvedCandidates} approved marketing event leads can seed the first draft.`}
        density="roomy"
        icon="date"
        subtitle="Weekly verified event carousel"
        title="Event highlights"
        wrap
      />
      <CatchIndexRow
        action={createAction("feature_explainer")}
        body={`${bridge.appFeatureMedia?.summary.activeCaptures ?? 0} active app screenshots available.`}
        density="roomy"
        icon="photo"
        subtitle="Product screenshot carousel"
        title="Feature explainer"
        wrap
      />
      <CatchIndexRow
        body="Needs organizer profile copy, rights policy, and claim-state routing."
        density="roomy"
        icon="people"
        title="Organizer spotlight"
        value="Soon"
        wrap
      />
      <CatchIndexRow
        body="Needs a canonical hosted event detail contract before creation."
        density="roomy"
        icon="announce"
        title="Event spotlight"
        value="Soon"
        wrap
      />
    </CatchSection>
  );
}

/**
 * A one-page guide to the week: what Marketing produces, where the week stands,
 * what to do next, the current shortlist and a preview of the draft.
 *
 * Off: built, but no Marketing view shows it yet. It is kept so it can be
 * switched on; don't delete it as unused.
 */
function MarketingGuide({bridge}: {bridge: MarketingOpsBridge}) {
  const {summary} = bridge;
  const draft = bridge.contentDrafts.find(({tone}) => tone === "singles-friendly") ?? bridge.contentDrafts[0];
  const shortlist = bridge.recommendationSets.find(({tone}) => tone === "singles-friendly") ??
    bridge.recommendationSets[0];
  const picks = shortlist?.items ?? [];
  return (
    <>
      <CatchSection dividers="none" note="Manual export" title="What this produces">
        <CatchMetaRow
          columns={1}
          entries={[
            {label: "Deliverable", value: summary.deliverable ?? "Manual content packet; no auto-posting."},
            {
              label: "Posting",
              value: "Instagram is manual upload for now. This tool prepares copy, slide text, and a reviewable layout preview.",
            },
            {
              label: "Image files",
              value: "Preview and export can download 1080x1350 PNG slides for manual Instagram upload. Posting still stays manual.",
            },
          ]}
        />
      </CatchSection>
      <CatchSection dividers="none" note={plainWords(summary.status)} title="Current state">
        <CatchStack gap={16}>
          <CatchMetaRow
            entries={[
              {label: "Source results", value: String(summary.sourceResults)},
              {label: "Reviewable candidates", value: String(summary.reviewableCandidates ?? 0)},
              {label: "Needs source", value: String(summary.sourceMissingCandidates ?? 0)},
              {label: "Dedupe groups", value: String(summary.duplicateGroups ?? 0)},
              {label: "Shortlists", value: String(summary.recommendationSets)},
              {label: "Export-ready", value: String(summary.exportReadyDrafts)},
            ]}
          />
          <CatchNotice body={guideNextAction(bridge)} recipe="inline" title="Next action" tone="warning" />
        </CatchStack>
      </CatchSection>
      <CatchSection note={shortlist?.tone} title="What is being shortlisted">
        <CatchText as="p" tone="secondary" variant="body-small">
          Candidates are reviewed marketing event leads, not canonical Firestore
          event documents. The same candidate may be reused in multiple tone
          variants, but it should appear only once in the candidate queue after
          dedupe.
        </CatchText>
        {picks.length === 0 ? (
          <CatchEmptyState title="No sourced events are eligible for this shortlist yet." variant="inline" />
        ) : picks.map((item) => (
          <CatchIndexRow
            density="compact"
            key={item.id}
            subtitle={`${item.neighborhood} / ${publishabilityLabel(item.publishability)}`}
            title={`${item.rank}. ${item.title}`}
          />
        ))}
      </CatchSection>
      {draft ? (
        <CatchSection dividers="none" note={draft.aspectRatio} title="Post preview">
          <marketingPreviewPanels.MarketingDraftPreview draft={draft} />
        </CatchSection>
      ) : null}
    </>
  );
}

export const marketingLibraryPanels = {
  MarketingEventLibrary,
  MarketingGuide,
  MarketingMediaLibrary,
  MarketingNewPost,
};
