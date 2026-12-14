import {brand} from "@catch/brand";
import {
  CatchAdminCommandRow,
  CatchAdminCommandStack,
  CatchBadge,
  CatchField,
  CatchLegacyText,
} from "@catch/web-ui";
import {
  CheckCircle2,
  Clock3,
  ExternalLink,
  FileWarning,
  ImagePlus,
  Library,
  ListChecks,
  Lock,
  Megaphone,
  Search,
  Settings2,
  Sparkles,
} from "lucide-react";
import {
  AdminCard,
  AdminCardList,
  AdminPanel,
  AdminStateRow,
  AdminStatGrid,
  AlertRow,
  CardHeader,
  EmptyState,
  QualityRow,
  AdminEyebrow,
  AdminMarketingAppCapturePreview,
  AdminMarketingAppMediaPaths,
  AdminMarketingDeliverable,
  AdminMarketingGuideLayout,
  AdminMarketingHelpText,
  AdminMarketingCardLink,
  AdminMarketingEventLibraryGrid,
  AdminMarketingLibraryCard,
  AdminMarketingMediaCard,
  AdminMarketingMediaGrid,
  AdminMarketingNewPostCard,
  AdminMarketingNewPostGrid,
  AdminMarketingRecommendationItem,
  AdminMarketingRecommendationList,
  AdminMarketingStackedSections,
  AdminMarketingStudioStack,
  AdminQueryList,
  AdminQueryRow,
  DecisionFooter,
  TagList,
} from "../../../shared/ui/AdminPrimitives";
import {appScreenshotPreviewUrl} from "../assets/marketingAppScreenshotAssets";
import {
  publishabilityLabel,
  type DecisionHandler,
} from "../../../shared/controllers/marketingReviewDecisionHelpers";
import {type MarketingStudioTab, type MarketingTypeFilter} from "../controllers/useMarketingOpsController";
import {
  AdminRecordMarketingReviewDecisionResponse,
  MarketingContentDraftType,
  MarketingAppFeatureMedia,
  MarketingOpsBridge,
  MarketingRecommendationItem,
  MarketingRecommendationSet,
} from "../../../shared/types/adminTypes";
import {marketingWorkflowPanels} from "./marketingWorkflowPanels";
import {marketingPreviewPanels} from "./marketingPreviewPanels";

const studioTabs: Array<{id: MarketingStudioTab; label: string}> = [
  {id: "posts", label: "Posts"},
  {id: "events", label: "Events"},
  {id: "media", label: "Media"},
  {id: "activity", label: "Activity"},
];

const typeFilters: Array<{id: MarketingTypeFilter; label: string}> = [
  {id: "all", label: "All"},
  {id: "event_highlights", label: "Event highlights"},
  {id: "feature_explainer", label: "Feature explainers"},
];

function MarketingEventLibrary({
  bridge,
  inFlight,
  localDecisions,
  notes,
  onDecision,
  onItemChange,
  onNoteChange,
}: {
  bridge: MarketingOpsBridge;
  inFlight: Record<string, boolean>;
  localDecisions: Record<string, AdminRecordMarketingReviewDecisionResponse>;
  notes: Record<string, string>;
  onDecision: DecisionHandler;
  onItemChange: (
    setId: string,
    itemId: string,
    patch: Partial<MarketingRecommendationItem>
  ) => void;
  onNoteChange: (key: string, value: string) => void;
}) {
  const verifiedEvents = bridge.eventCandidates.filter((candidate) =>
    candidate.reviewState === "approved" ||
    candidate.latestDecision?.decision === "approve" ||
    candidate.publishability === "publishable_after_approval"
  );
  return (
    <AdminMarketingStudioStack>
      <AdminPanel
        icon={<Library size={18} strokeWidth={1.9} />}
        title="Verified event pool"
        action={`${verifiedEvents.length} usable`}
      >
        <AdminMarketingHelpText>
          Marketing can curate approved event lead records here. Crawl setup,
          source inbox triage, event editing, canonical imports, and
          verification actions stay in Intake, Events, and Organizers.
        </AdminMarketingHelpText>
        <AdminMarketingEventLibraryGrid>
          {verifiedEvents.map((event) => (
            <AdminMarketingLibraryCard
              key={event.id}
              eyebrow={`${event.category} / ${event.reviewState}`}
              title={event.title}
              description={event.publicDescription}
              action={event.sourceUrl ? (
                <AdminMarketingCardLink
                  href={event.sourceUrl}
                  icon={<ExternalLink size={15} strokeWidth={1.9} />}
                  rel="noreferrer"
                  target="_blank"
                >
                  Source
                </AdminMarketingCardLink>
              ) : null}
            >
              <TagList>
                <CatchBadge label={event.venue} />
                <CatchBadge label={event.neighborhood} />
                <CatchBadge label={event.startDate} />
                <CatchBadge label={event.price} />
              </TagList>
            </AdminMarketingLibraryCard>
          ))}
          {verifiedEvents.length === 0 ? (
            <EmptyState
              compact variant="marketing"
              icon={<FileWarning size={16} strokeWidth={1.9} />}
            >
              No verified events are currently available.
            </EmptyState>
          ) : null}
        </AdminMarketingEventLibraryGrid>
      </AdminPanel>
      <MarketingRecommendations
        inFlight={inFlight}
        localDecisions={localDecisions}
        notes={notes}
        recommendationSets={bridge.recommendationSets}
        onDecision={onDecision}
        onItemChange={onItemChange}
        onNoteChange={onNoteChange}
      />
    </AdminMarketingStudioStack>
  );
}

function MarketingMediaLibrary({
  media,
}: {
  media: MarketingAppFeatureMedia | null;
}) {
  if (!media) return <MarketingAppFeatureMediaView media={media} />;
  return (
    <AdminMarketingStudioStack>
      <AdminPanel
        icon={<ImagePlus size={18} strokeWidth={1.9} />}
        title="Media library"
        action={media.status.replaceAll("_", " ")}
      >
        <AdminMarketingHelpText>
          App screenshot inventory for feature explainers. These assets come
          from the deterministic app media pipeline.
        </AdminMarketingHelpText>
        <AdminStatGrid>
          <AdminStateRow
            label="Active"
            value={`${media.summary.activeCaptures}/${media.summary.totalCaptures}`}
          />
          <AdminStateRow label="Member" value={String(media.summary.memberCaptures)} />
          <AdminStateRow label="Host" value={String(media.summary.hostCaptures)} />
        </AdminStatGrid>
      </AdminPanel>
      <AdminMarketingMediaGrid>
        {media.captures.map((capture) => {
          const previewUrl = appScreenshotPreviewUrl(capture);
          return (
            <AdminMarketingMediaCard
              key={capture.id}
              description={capture.caption}
              eyebrow={`${capture.audience} / ${capture.walkthroughStep}`}
              previewAlt={capture.alt}
              previewFallback={
                <EmptyState
                  compact variant="marketing"
                  icon={<FileWarning size={16} strokeWidth={1.9} />}
                >
                  No preview
                </EmptyState>
              }
              previewSrc={previewUrl}
              title={capture.surface}
            >
              <TagList>
                <CatchBadge label={capture.status} />
                <CatchBadge label={capture.assetState.replaceAll("_", " ")} />
              </TagList>
            </AdminMarketingMediaCard>
          );
        })}
      </AdminMarketingMediaGrid>
      <AdminPanel
        icon={<Settings2 size={18} strokeWidth={1.9} />}
        title="Media automation"
        action={media.sourceDocs.pipelineDoc}
      >
        <CatchAdminCommandStack>
          {Object.entries(media.commands).map(([label, command]) => (
            <CatchAdminCommandRow key={label}>
              <span>{label}</span>
              <code>{command}</code>
            </CatchAdminCommandRow>
          ))}
        </CatchAdminCommandStack>
      </AdminPanel>
      <AdminPanel
        icon={<Lock size={18} strokeWidth={1.9} />}
        title="Direct Instagram publishing"
        action="Backend required"
      >
        <QualityRow tone="warning" icon={<Clock3 size={16} strokeWidth={1.9} />}>
          <strong>Not a browser-only action</strong>
          <span>
            The admin can approve drafts now. Token handling, hosted assets,
            retries, and publish audit logs still need a backend job.
          </span>
        </QualityRow>
      </AdminPanel>
      <marketingWorkflowPanels.MarketingFeatureDropView appCaptures={media.captures} />
    </AdminMarketingStudioStack>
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
  const eventCreateKey = "create:event_highlights";
  const featureCreateKey = "create:feature_explainer";
  return (
    <AdminMarketingNewPostGrid>
      <AdminMarketingNewPostCard
        actionLabel="Create draft"
        accent="event"
        description={`${bridge.summary.approvedCandidates} approved marketing event leads can seed the first draft.`}
        disabled={Boolean(inFlight[eventCreateKey])}
        label="Event highlights"
        meta="Weekly verified event carousel"
        onClick={() => void onCreateDraft("event_highlights")}
      />
      <AdminMarketingNewPostCard
        actionLabel="Create draft"
        accent="feature"
        description={`${bridge.appFeatureMedia?.summary.activeCaptures ?? 0} active app screenshots available.`}
        disabled={Boolean(inFlight[featureCreateKey])}
        label="Feature explainer"
        meta="Product screenshot carousel"
        onClick={() => void onCreateDraft("feature_explainer")}
      />
      <AdminMarketingNewPostCard
        actionLabel="Unavailable"
        accent="soon"
        description="Needs organizer profile copy, rights policy, and claim-state routing."
        disabled
        label="Organizer spotlight"
        meta="Soon"
      />
      <AdminMarketingNewPostCard
        actionLabel="Unavailable"
        accent="soon"
        description="Needs a canonical hosted event detail contract before creation."
        disabled
        label="Event spotlight"
        meta="Soon"
      />
    </AdminMarketingNewPostGrid>
  );
}

function MarketingGuide({bridge}: {bridge: MarketingOpsBridge}) {
  const recommendedDraft = bridge.contentDrafts.find((draft) =>
    draft.tone === "singles-friendly"
  ) ?? bridge.contentDrafts[0] ?? null;
  const recommendedSet = bridge.recommendationSets.find((set) =>
    set.tone === "singles-friendly"
  ) ?? bridge.recommendationSets[0] ?? null;
  const nextAction = marketingPreviewPanels.guideNextAction(bridge);

  return (
    <AdminMarketingGuideLayout>
      <AdminPanel
        span={2}
        icon={<Megaphone size={18} strokeWidth={1.9} />}
        title="What this produces"
        action="Manual export"
      >
        <AdminMarketingDeliverable>
          <div>
            <strong>Deliverable</strong>
            <span>{bridge.summary.deliverable ?? "Manual content packet; no auto-posting."}</span>
          </div>
          <div>
            <strong>Posting</strong>
            <span>Instagram is manual upload for now. This tool prepares copy, slide text, and a reviewable layout preview.</span>
          </div>
          <div>
            <strong>Image files</strong>
            <span>Preview and export can download 1080x1350 PNG slides for manual Instagram upload. Posting still stays manual.</span>
          </div>
        </AdminMarketingDeliverable>
      </AdminPanel>

      <AdminPanel
        icon={<ListChecks size={18} strokeWidth={1.9} />}
        title="Current state"
        action={bridge.summary.status}
      >
        <AdminStatGrid>
          <AdminStateRow label="Source results" value={String(bridge.summary.sourceResults)} />
          <AdminStateRow label="Reviewable candidates" value={String(bridge.summary.reviewableCandidates ?? 0)} />
          <AdminStateRow label="Needs source" value={String(bridge.summary.sourceMissingCandidates ?? 0)} />
          <AdminStateRow label="Dedupe groups" value={String(bridge.summary.duplicateGroups ?? 0)} />
          <AdminStateRow label="Shortlists" value={String(bridge.summary.recommendationSets)} />
          <AdminStateRow label="Export-ready" value={String(bridge.summary.exportReadyDrafts)} />
        </AdminStatGrid>
        <AlertRow
          icon={<Clock3 size={16} strokeWidth={1.9} />}
          title="Next action"
          tone="warning"
        >
          {nextAction}
        </AlertRow>
      </AdminPanel>

      <AdminPanel
        icon={<Search size={18} strokeWidth={1.9} />}
        title="What is being shortlisted"
        action={recommendedSet?.tone ?? "none"}
      >
        <AdminMarketingHelpText>
          Candidates are reviewed marketing event leads, not canonical Firestore
          event documents. The same candidate may be reused in multiple tone
          variants, but it should appear only once in the candidate queue after
          dedupe.
        </AdminMarketingHelpText>
        <AdminQueryList>
          {(recommendedSet?.items ?? []).map((item) => (
            <AdminQueryRow key={item.id}>
              <strong>{item.rank}. {item.title}</strong>
              <span>{item.neighborhood} / {publishabilityLabel(item.publishability)}</span>
            </AdminQueryRow>
          ))}
          {(recommendedSet?.items.length ?? 0) === 0 ? (
            <EmptyState
              compact variant="marketing"
              icon={<FileWarning size={16} strokeWidth={1.9} />}
            >
              No sourced events are eligible for this shortlist yet.
            </EmptyState>
          ) : null}
        </AdminQueryList>
      </AdminPanel>

      {recommendedDraft ? (
        <AdminPanel
          span={2}
          icon={<Sparkles size={18} strokeWidth={1.9} />}
          title="Post preview"
          action={recommendedDraft.aspectRatio}
        >
          <marketingPreviewPanels.MarketingDraftPreview draft={recommendedDraft} />
        </AdminPanel>
      ) : null}
    </AdminMarketingGuideLayout>
  );
}

function MarketingRecommendations({
  recommendationSets,
  inFlight,
  localDecisions,
  notes,
  onDecision,
  onItemChange,
  onNoteChange,
}: {
  recommendationSets: MarketingRecommendationSet[];
  inFlight: Record<string, boolean>;
  localDecisions: Record<string, AdminRecordMarketingReviewDecisionResponse>;
  notes: Record<string, string>;
  onDecision: DecisionHandler;
  onItemChange: (
    setId: string,
    itemId: string,
    patch: Partial<MarketingRecommendationItem>
  ) => void;
  onNoteChange: (key: string, value: string) => void;
}) {
  return (
    <AdminMarketingStackedSections>
      <AdminPanel
        icon={<Sparkles size={18} strokeWidth={1.9} />}
        title="Shortlist variants"
        action="Choose one direction"
      >
        <AdminMarketingHelpText>
          These are alternate editorial treatments built from the same reviewed
          candidate pool. Singles-friendly is the default for third-party
          events. Singles-social should stay blocked unless the source
          explicitly says the event is for singles, dating, or mixers.
        </AdminMarketingHelpText>
      </AdminPanel>
      <AdminCardList>
      {recommendationSets.map((set) => (
        <AdminCard key={set.id}>
          <CardHeader
            action={(
              <CatchBadge recipe="status" tone={set.items.length > 0 ? "success" : "neutral"} label={`${set.items.length} picks`} />
            )}
          >
            <div>
              <AdminEyebrow>{set.tone} / {set.status}</AdminEyebrow>
              <CatchLegacyText as="h3" variant="sectionTitle">{set.title}</CatchLegacyText>
            </div>
          </CardHeader>
          <AdminMarketingHelpText>{set.explanation}</AdminMarketingHelpText>
          {set.status.startsWith("blocked") ? (
            <AlertRow
              icon={<FileWarning size={16} strokeWidth={1.9} />}
              title="Variant blocked"
              tone="warning"
            >
              No sourced candidates currently match this tone.
            </AlertRow>
          ) : null}
          <AdminMarketingRecommendationList>
            {set.items.map((item) => {
              const key = `recommendation_item:${item.id}`;
              return (
                <AdminMarketingRecommendationItem key={item.id}>
                  <CatchField
                    recipe="input"
                    title="Rank"
                    value={String(item.rank)}
                    onChanged={(value) =>
                      onItemChange(set.id, item.id, {rank: Number(value) || item.rank})}
                  />
                  <CatchField
                    recipe="input"
                    title="Title"
                    value={item.title}
                    onChanged={(value) => onItemChange(set.id, item.id, {title: value})}
                  />
                  <CatchField
                    recipe="input"
                    title="Inclusion reason"
                    maxLines={2}
                    value={item.inclusionReason}
                    onChanged={(value) =>
                      onItemChange(set.id, item.id, {inclusionReason: value})}
                  />
                  <DecisionFooter
                    compact
                    defaultNote={`Recommendation ${item.title} reviewed for ${set.tone}.`}
                    edits={item as unknown as Record<string, unknown>}
                    inFlight={inFlight[key]}
                    localDecision={localDecisions[key]}
                    note={notes[key] ?? ""}
                    targetId={item.id}
                    targetType="recommendation_item"
                    onDecision={onDecision}
                    onNoteChange={(value) => onNoteChange(key, value)}
                  />
                </AdminMarketingRecommendationItem>
              );
            })}
          </AdminMarketingRecommendationList>
        </AdminCard>
      ))}
    </AdminCardList>
    </AdminMarketingStackedSections>
  );
}

function MarketingAppFeatureMediaView({
  media,
}: {
  media: MarketingAppFeatureMedia | null;
}) {
  if (!media) {
    return (
      <AdminCardList>
        <AdminPanel
          span={2}
          icon={<FileWarning size={18} strokeWidth={1.9} />}
          title="App media pipeline"
          action="Not generated"
        >
          <EmptyState
            compact variant="marketing"
            icon={<FileWarning size={16} strokeWidth={1.9} />}
          >
            The marketing dashboard has no app screenshot metadata yet, so
            the existing screenshot capture manifest is not attached.
          </EmptyState>
        </AdminPanel>
      </AdminCardList>
    );
  }

  return (
    <AdminMarketingStackedSections>
      <AdminPanel
        icon={<ImagePlus size={18} strokeWidth={1.9} />}
        title="App screenshot slots"
        action={media.status.replaceAll("_", " ")}
      >
        <AdminMarketingHelpText>
          These slots come from the existing deterministic app media pipeline.
          Use this inventory for app-feature carousel imagery instead of
          hand-authored screenshots.
        </AdminMarketingHelpText>
        <AdminStatGrid>
          <AdminStateRow
            label="Active"
            value={`${media.summary.activeCaptures}/${media.summary.totalCaptures}`}
          />
          <AdminStateRow label="Member" value={String(media.summary.memberCaptures)} />
          <AdminStateRow label="Host" value={String(media.summary.hostCaptures)} />
        </AdminStatGrid>
      </AdminPanel>
      <AdminPanel
        icon={<Settings2 size={18} strokeWidth={1.9} />}
        title="Existing automation"
        action={media.sourceDocs.pipelineDoc}
      >
        <CatchAdminCommandStack>
          {Object.entries(media.commands).map(([label, command]) => (
            <CatchAdminCommandRow key={label}>
              <span>{label}</span>
              <code>{command}</code>
            </CatchAdminCommandRow>
          ))}
        </CatchAdminCommandStack>
      </AdminPanel>
      <AdminPanel
        icon={<Lock size={18} strokeWidth={1.9} />}
        title="Direct Instagram publishing"
        action="Backend required"
      >
        <QualityRow icon={<CheckCircle2 size={16} strokeWidth={1.9} />}>
          <strong>Feasible without operator downloads</strong>
          <span>
            The backend can publish from approved hosted assets after the
            {brand.name} Instagram professional account is connected and approved.
          </span>
        </QualityRow>
        <QualityRow tone="warning" icon={<Clock3 size={16} strokeWidth={1.9} />}>
          <strong>Not a browser-only action</strong>
          <span>
            Instagram publishing uses container creation and publish calls, so
            the admin should approve a draft while a server job owns token
            handling, public asset URLs, retries, and audit logging.
          </span>
        </QualityRow>
      </AdminPanel>
      <AdminCardList>
        {media.captures.map((capture) => {
          const previewUrl = appScreenshotPreviewUrl(capture);
          return (
            <AdminCard key={capture.id}>
              <CardHeader
                action={(
                  <CatchBadge recipe="status" tone={capture.assetState === "website_synced" ? "success" : "neutral"} label={capture.assetState.replaceAll("_", " ")} />
                )}
              >
                <div>
                  <AdminEyebrow>
                    {capture.audience} / {capture.walkthroughStep}
                  </AdminEyebrow>
                  <CatchLegacyText as="h3" variant="sectionTitle">{capture.surface}</CatchLegacyText>
                </div>
              </CardHeader>
              {previewUrl ? (
                <AdminMarketingAppCapturePreview
                  alt={capture.alt}
                  src={previewUrl}
                />
              ) : (
                <EmptyState
                  compact variant="marketing"
                  icon={<FileWarning size={16} strokeWidth={1.9} />}
                >
                  No preview asset found for this slot.
                </EmptyState>
              )}
              <AdminMarketingHelpText>{capture.caption}</AdminMarketingHelpText>
              <TagList>
                <CatchBadge label={capture.status} />
                <CatchBadge label={capture.device} />
                {capture.captureId ? (
                  <CatchBadge label={capture.captureId} />
                ) : null}
              </TagList>
              <AdminMarketingAppMediaPaths
                sourcePath={capture.sourcePath}
                webPath={capture.webPath}
                websitePath={capture.websitePath}
              />
            </AdminCard>
          );
        })}
      </AdminCardList>
    </AdminMarketingStackedSections>
  );
}

export const marketingLibraryPanels = {
  MarketingEventLibrary,
  MarketingMediaLibrary,
  MarketingNewPost,
  MarketingGuide,
  MarketingRecommendations,
  MarketingAppFeatureMediaView,
};
