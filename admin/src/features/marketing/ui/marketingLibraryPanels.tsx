import {
  CatchAppCaptureImage,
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
import type {DecisionHandler} from "../../../shared/controllers/marketingReviewDecisionHelpers";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import type {
  AdminRecordMarketingReviewDecisionResponse,
  MarketingAppFeatureMedia,
  MarketingContentDraftType,
  MarketingOpsBridge,
  MarketingRecommendationItem,
  MarketingRecommendationSet,
} from "../../../shared/types/adminTypes";
import {displayAdminCode} from "../../../shared/ui/adminPresentation";
import {appScreenshotPreviewUrl} from "../assets/marketingAppScreenshotAssets";
import {guideNextAction, isLeftOut, plainWords, verifiedEventCandidates} from "../controllers/marketingDraftHelpers";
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
      <CatchSection dividers="none" note="Next 7 days" title="Public events">
        <CatchStack gap={16}>
          <CatchText as="p" tone="secondary" variant="body-small">
            Every event here already has a public page. To change one, open it
            in Events.
          </CatchText>
          <CatchSection empty={<CatchEmptyState title="No public events in the next 7 days." variant="inline" />}>
            {events.map((event) => (
              <CatchIndexRow
                body={event.publicDescription}
                density="regular"
                key={event.id}
                meta={[event.venue, event.neighborhood, event.startDate, event.price].filter(Boolean).join(" · ")}
                subtitle={[displayAdminCode(event.category), plainWords(event.reviewState), ...event.warnings].join(" · ")}
                title={event.title}
                trailing={event.sourceUrl ? (
                  <CatchButton
                    href={event.sourceUrl}
                    label="Page"
                    newTab
                    semanticsLabel={`Page for ${event.title}`}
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
      <CatchSection dividers="none" note="One per city" title="Choose what to post">
        <CatchStack gap={28}>
          <CatchText as="p" tone="secondary" variant="body-small">
            Approve the events that are fine to post, and change their words if
            you need to. A new post uses the approved ones.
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
      note={`${set.items.length} ${set.items.length === 1 ? "event" : "events"}`}
      title={set.title}
    >
      <CatchStack gap={16}>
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
                  onChanged={(value) => onItemChange(set.id, item.id, {title: value})}
                  recipe="input"
                  title="Title"
                  value={item.title}
                />
                <CatchField
                  maxLines={2}
                  onChanged={(value) => onItemChange(set.id, item.id, {inclusionReason: value})}
                  recipe="input"
                  title="Line under the title"
                  value={item.inclusionReason}
                />
                <marketingReviewPanels.DecisionFooter
                  defaultNote={`${item.title} reviewed for ${set.title}.`}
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
      <CatchSection dividers="none" title="Media library">
        <CatchStack gap={16}>
          <CatchText as="p" tone="secondary" variant="body-small">
            App screenshots you can put in a post.
          </CatchText>
          <CatchMetricSection
            label="App screenshots"
            metrics={[
              {label: "All", value: String(media.summary.totalCaptures)},
              {label: "Guest", value: String(media.summary.memberCaptures)},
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
  onCreateDraft: (draftType: MarketingContentDraftType, setId?: string) => Promise<void>;
}) {
  const operationPending = useAdminOperationPending();
  const createAction = (draftType: MarketingContentDraftType, setId?: string) => ({
    label: "Create post",
    onPressed: operationPending || inFlight[`create:${draftType}`] ? undefined : () => void onCreateDraft(draftType, setId),
    variant: "primary" as const,
  });
  return (
    <CatchSection>
      {bridge.recommendationSets.length === 0 ? (
        <CatchIndexRow
          body="No public events in the next 7 days."
          density="roomy"
          icon="date"
          title="Events this week"
          wrap
        />
      ) : bridge.recommendationSets.map((set) => {
        const usable = set.items.filter((item) => !isLeftOut(item));
        const approved = usable.filter((item) => item.reviewState === "approved").length;
        return (
          <CatchIndexRow
            action={usable.length > 0 ? createAction("event_highlights", set.id) : undefined}
            body={approved > 0 ? `Uses the ${approved} approved.` : "Uses the first three until you approve some."}
            density="roomy"
            icon="date"
            key={set.id}
            subtitle={`${usable.length} ${usable.length === 1 ? "event" : "events"}`}
            title={set.title}
            wrap
          />
        );
      })}
      <CatchIndexRow
        action={createAction("feature_explainer")}
        body={`${bridge.appFeatureMedia?.summary.activeCaptures ?? 0} app screenshots to choose from.`}
        density="roomy"
        icon="photo"
        subtitle="Three screenshots with a line each"
        title="What the app does"
        wrap
      />
      <CatchIndexRow
        body="One organizer and what they run. Not built yet."
        density="roomy"
        icon="people"
        title="Organizer spotlight"
        value="Soon"
        wrap
      />
      <CatchIndexRow
        body="One event in detail. Not built yet."
        density="roomy"
        icon="announce"
        title="Event spotlight"
        value="Soon"
        wrap
      />
    </CatchSection>
  );
}

/** Where this week's post stands, what to do next, the events picked for it and how it looks. */
function MarketingWeek({bridge}: {bridge: MarketingOpsBridge}) {
  const {summary} = bridge;
  const draft = bridge.contentDrafts.at(-1);
  return (
    <>
      <CatchSection dividers="none" note="Next 7 days" title="Where the week stands">
        <CatchStack gap={16}>
          <CatchMetaRow
            entries={[
              {label: "Public events", value: String(summary.eventCandidates)},
              {label: "To review", value: String(summary.reviewableCandidates ?? 0)},
              {label: "Approved", value: String(summary.approvedCandidates)},
              {label: "Posts", value: String(summary.contentDrafts)},
              {label: "Ready to export", value: String(summary.exportReadyDrafts)},
            ]}
          />
          <CatchNotice body={guideNextAction(bridge)} recipe="inline" title="Next action" tone="warning" />
        </CatchStack>
      </CatchSection>
      {bridge.recommendationSets.map((set) => (
        <CatchSection key={set.id} title={set.title}>
          {set.items.filter((item) => !isLeftOut(item)).map((item) => (
            <CatchIndexRow
              density="compact"
              key={item.id}
              subtitle={[plainWords(item.reviewState), ...item.warnings].join(" · ")}
              title={item.title}
            />
          ))}
        </CatchSection>
      ))}
      {draft ? (
        <CatchSection dividers="none" note="Export the slides, then upload them to Instagram by hand" title="Latest post">
          <marketingPreviewPanels.MarketingDraftPreview draft={draft} />
        </CatchSection>
      ) : null}
    </>
  );
}

export const marketingLibraryPanels = {
  MarketingEventLibrary,
  MarketingMediaLibrary,
  MarketingNewPost,
  MarketingWeek,
};
