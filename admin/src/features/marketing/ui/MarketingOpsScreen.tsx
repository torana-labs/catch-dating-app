import {
  CatchButton,
  CatchMetaRow,
  CatchNotice,
  CatchPageTabBar,
  CatchPaneLayout,
  CatchSection,
  CatchStack,
  CatchWorkspaceHeader,
} from "@catch/web-ui";
import {useEffect} from "react";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import {shortDateLabel} from "../../../shared/domain/recordDates";
import {draftTitle, draftTypeForDraft} from "../model/marketingDraftHelpers";
import {
  marketingEditSizeLimit,
  type MarketingComposerStep,
  type MarketingOpsController,
  type MarketingStudioTab,
  type MarketingTypeFilter,
  useMarketingOpsController,
} from "../controllers/useMarketingOpsController";
import {marketingComposerPanels} from "./marketingComposerPanels";
import {marketingLibraryPanels} from "./marketingLibraryPanels";
import {marketingWorkflowPanels} from "./marketingWorkflowPanels";
import {AdminLoadingRows} from "../../../shared/ui/AdminLoadingRows";

type StudioTab = Exclude<MarketingStudioTab, "draft" | "new">;

const studioTabs: Array<{value: StudioTab; label: string}> = [
  {value: "posts", label: "Posts"},
  {value: "week", label: "This week"},
  {value: "events", label: "Events"},
  {value: "media", label: "Media"},
  {value: "activity", label: "Activity"},
  {value: "diagnostics", label: "Diagnostics"},
];

const typeFilters: Array<{value: MarketingTypeFilter; label: string}> = [
  {value: "all", label: "All"},
  {value: "event_highlights", label: "Event highlights"},
  {value: "feature_explainer", label: "Feature explainers"},
];

export function MarketingOpsScreen({
  activeTab = "posts",
  composerStep = "source",
  onComposerStepChange,
  onDraftOpen,
  onError,
  onNotice,
  onTabChange,
  onUnsavedChangesChange,
  selectedDraftId = null,
}: {
  activeTab?: MarketingStudioTab;
  composerStep?: MarketingComposerStep;
  onComposerStepChange?: (step: MarketingComposerStep) => void;
  onDraftOpen?: (draftId: string, step: MarketingComposerStep) => void;
  onError: (message: string | null) => void;
  onNotice: (message: string | null) => void;
  onTabChange?: (tab: Exclude<MarketingStudioTab, "draft">) => void;
  onUnsavedChangesChange?: (dirty: boolean) => void;
  selectedDraftId?: string | null;
}) {
  const controller = useMarketingOpsController({
    activeTab,
    composerStep,
    onComposerStepChange,
    onDraftOpen,
    onError,
    onNotice,
    onTabChange,
    selectedDraftId,
  });
  useEffect(() => {
    onUnsavedChangesChange?.(controller.hasUnsavedChanges);
  }, [controller.hasUnsavedChanges, onUnsavedChangesChange]);
  useEffect(() => () => onUnsavedChangesChange?.(false), [onUnsavedChangesChange]);
  return <MarketingOpsWorkspace controller={controller} />;
}

export function MarketingOpsWorkspace({controller}: {controller: MarketingOpsController}) {
  const operationPending = useAdminOperationPending();
  const {activeTab, bridge, isLoading, loadBridge, selectedDraft, setActiveTab, setTypeFilter, typeFilter} = controller;

  if (!bridge) {
    return (
      <CatchPaneLayout
        main={(
          <>
            <CatchWorkspaceHeader title="Marketing" />
            {isLoading ? <AdminLoadingRows label="Loading marketing dashboard" /> : (
              <CatchNotice
                action={{label: "Retry dashboard read", onPressed: () => void loadBridge()}}
                body="Try reading it again."
                recipe="inline"
                title={controller.bridgeError ?? "The marketing dashboard couldn't be loaded"}
                tone="danger"
              />
            )}
          </>
        )}
        pattern="wide-table"
      />
    );
  }

  const inDraft = activeTab === "draft";
  const draftCount = (filter: MarketingTypeFilter) => bridge.contentDrafts.filter((draft) =>
    filter === "all" || draftTypeForDraft(draft) === filter).length;
  return (
    <CatchPaneLayout
      main={(
        <>
          <CatchWorkspaceHeader
            actions={(
              <>
                <CatchButton
                  label={isLoading ? "Refreshing" : "Refresh"}
                  leadingIcon="refresh"
                  onPressed={isLoading || operationPending ? null : () => void loadBridge()}
                  size="sm"
                  variant="secondary"
                />
                {activeTab === "new" ? null : (
                  <CatchButton
                    label="New post"
                    leadingIcon="add"
                    onPressed={operationPending ? null : () => setActiveTab("new")}
                    size="sm"
                  />
                )}
              </>
            )}
            back={inDraft || activeTab === "new" ?
              {label: "Back to posts", onPressed: operationPending ? undefined : () => setActiveTab("posts")} : undefined}
            filters={activeTab === "posts" ? {
              chips: typeFilters.map(({value, label}) => ({
                label,
                count: draftCount(value),
                selected: typeFilter === value,
                onPressed: () => setTypeFilter(value),
              })),
            } : undefined}
            note={activeTab === "posts" ? `${shortDateLabel(bridge.weekStart)} to ${shortDateLabel(bridge.weekEnd)}` : undefined}
            title={inDraft ? selectedDraft ? draftTitle(selectedDraft) : "Marketing draft" :
              activeTab === "new" ? "New post" : "Marketing"}
          />
          <CatchStack gap={28}>
            {inDraft || activeTab === "new" ? null : (
              <CatchPageTabBar
                label="Marketing views"
                onChanged={(value) => {
                  if (!operationPending) setActiveTab(value as StudioTab);
                }}
                options={studioTabs}
                selected={activeTab}
                size="sm"
              />
            )}
            <MarketingPersistenceAlerts controller={controller} />
            <MarketingView bridge={bridge} controller={controller} />
          </CatchStack>
        </>
      )}
      pattern="wide-table"
    />
  );
}

function MarketingView({bridge, controller}: {
  bridge: NonNullable<MarketingOpsController["bridge"]>;
  controller: MarketingOpsController;
}) {
  const {inFlight, localDecisions, notes, selectedDraft} = controller;
  switch (controller.activeTab) {
    case "posts":
      return (
        <marketingComposerPanels.MarketingPostsWorkspace
          bridge={bridge}
          onDraftSelect={controller.openDraft}
          typeFilter={controller.typeFilter}
        />
      );
    case "draft":
      if (selectedDraft) {
        return (
          <marketingComposerPanels.MarketingDraftComposer
            appCaptures={bridge.appFeatureMedia?.captures ?? []}
            bridge={bridge}
            draft={selectedDraft}
            editSize={controller.selectedEditSize}
            editTooLarge={controller.selectedEditTooLarge}
            inFlight={inFlight}
            localDecisions={localDecisions}
            notes={notes}
            onDecision={controller.targetDecision}
            onDraftChange={controller.updateDraft}
            onNoteChange={controller.setNote}
            onRightsConfirmedChange={controller.setRightsConfirmed}
            onSlideChange={controller.updateDraftSlide}
            onStepChange={controller.setComposerStep}
            rightsConfirmed={controller.rightsConfirmed}
            stepIndex={controller.composerStep}
          />
        );
      }
      return controller.selectedDraftUnavailable ? (
        <CatchNotice
          body="Go back to Posts and pick one, or refresh."
          recipe="inline"
          title="This draft is no longer here"
          tone="warning"
        />
      ) : <AdminLoadingRows label="Loading draft" />;
    case "events":
      return (
        <marketingLibraryPanels.MarketingEventLibrary
          bridge={bridge}
          inFlight={inFlight}
          localDecisions={localDecisions}
          notes={notes}
          onDecision={controller.targetDecision}
          onItemChange={controller.updateRecommendationItem}
          onNoteChange={controller.setNote}
        />
      );
    case "week":
      return <marketingLibraryPanels.MarketingWeek bridge={bridge} />;
    case "media":
      return <marketingLibraryPanels.MarketingMediaLibrary media={bridge.appFeatureMedia ?? null} />;
    case "activity":
      return <marketingWorkflowPanels.MarketingAudit bridge={bridge} localDecisions={localDecisions} />;
    case "diagnostics":
      return <MarketingDiagnostics bridge={bridge} controller={controller} />;
    case "new":
      return (
        <marketingLibraryPanels.MarketingNewPost
          bridge={bridge}
          inFlight={inFlight}
          onCreateDraft={controller.createDraft}
        />
      );
  }
}

function MarketingPersistenceAlerts({controller}: {controller: MarketingOpsController}) {
  return (
    <>
      {controller.selectedDraftId && !controller.hasUnsavedChanges ? (
        <CatchNotice
          body="Change the words or slides, then record a review to save them."
          recipe="inline"
          title="No unsaved edits"
          tone="neutral"
        />
      ) : null}
      {controller.hasUnsavedChanges ? (
        <CatchNotice
          body="Record a review to save them. If you leave first, you will be asked before they are lost."
          recipe="inline"
          title="Your edits are not saved"
          tone="warning"
        />
      ) : null}
      {controller.reviewReceiptRecorded ? (
        <CatchNotice
          body="Your decision is kept, with any edits you made before it."
          recipe="inline"
          title="Review recorded"
          tone="neutral"
        />
      ) : null}
      {controller.selectedEditTooLarge ? (
        <CatchNotice
          body={`${controller.selectedEditSize.toLocaleString()} / ${marketingEditSizeLimit.toLocaleString()} characters. Shorten the caption or slides, then record the review.`}
          recipe="inline"
          title="The edits are too long to record"
          tone="danger"
        />
      ) : null}
    </>
  );
}

function MarketingDiagnostics({bridge, controller}: {
  bridge: NonNullable<MarketingOpsController["bridge"]>;
  controller: MarketingOpsController;
}) {
  return (
    <>
      <marketingComposerPanels.MarketingActionBoundaryPanel bridge={bridge} />
      <CatchSection dividers="none" title="Dashboard source">
        <CatchMetaRow
          entries={[
            {label: "Last prepared", value: formatDateTime(controller.bridgeGeneratedAt)},
            {label: "Unsaved edits", value: controller.hasUnsavedChanges ? "Yes" : "None"},
            {label: "Longest edit a review can hold", value: `${marketingEditSizeLimit.toLocaleString()} characters`},
            {label: "Automatic posting", value: "None: export the slides, then upload them by hand"},
          ]}
        />
      </CatchSection>
    </>
  );
}

function formatDateTime(value: string | null): string {
  if (!value) return "Unavailable";
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return "Malformed timestamp";
  return new Intl.DateTimeFormat("en-IN", {dateStyle: "medium", timeStyle: "short"}).format(date);
}
