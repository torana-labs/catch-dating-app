import {CatchEmptyState, CatchNotice, CatchPaneLayout, CatchSkeleton, CatchStack} from "@catch/web-ui";
import type {EventPublishingController} from "../controllers/useEventPublishingController";
import {eventPublishingSupplyPanels} from "./eventPublishingSupplyPanels";

/** An imported event's source record and its takedown. The event page draws the header and the way back. */
function ExternalEventDetailView({controller}: {controller: EventPublishingController}) {
  const event = controller.selectedExternalEvent;
  const unsettled = controller.isExternalListLoading || controller.isExternalDetailError;
  return (
    <CatchPaneLayout
      main={(
        <CatchStack gap={28}>
          {controller.isExternalListLoading ? (
            <CatchSkeleton label="Loading the event" shape="rows" />
          ) : controller.isExternalDetailError ? (
            <CatchNotice
              actions={[{label: "Retry", onPressed: () => void controller.refreshExternalList()}]}
              body="Check your connection, then try again."
              recipe="inline"
              title="This event could not be loaded"
              tone="danger"
            />
          ) : event ? null : (
            <CatchEmptyState icon="event"
              message="It may have been taken down or replaced. Go back to Events and pick another one."
              title="This event isn't here any more"
            />
          )}
          {event ? <eventPublishingSupplyPanels.ExternalEventSupplyDetail event={event} /> : null}
          {unsettled || event ? (
            // Keep the same event's draft mounted through a pending/failed
            // read. A null event hides all controls; confirmed absence or
            // a different selected id retires the draft.
            <eventPublishingSupplyPanels.ExternalEventTakedownPanel
              event={event}
              isSubmitting={controller.isTakingDownExternalEvent}
              key={controller.selectedExternalEventId}
              onTakedown={controller.takedownExternalEvent}
            />
          ) : null}
        </CatchStack>
      )}
      pattern="reading"
    />
  );
}

export const eventPublishingDirectoryPanels = {
  ExternalEventDetailView,
};
