import {CatchEmptyState, CatchNotice, CatchPaneLayout, CatchStack} from "@catch/web-ui";
import type {EventPublishingController} from "../controllers/useEventPublishingController";
import {eventPublishingSupplyPanels} from "./eventPublishingSupplyPanels";
import {AdminLoadingRows} from "../../../shared/ui/AdminLoadingRows";

/** An imported event's source record and its takedown. The event page draws the header and the way back. */
function ExternalEventDetailView({controller}: {controller: EventPublishingController}) {
  const event = controller.selectedExternalEvent;
  const unsettled = controller.isExternalListLoading || controller.isExternalDetailError;
  return (
    <CatchPaneLayout
      main={(
        <CatchStack gap={28}>
          {controller.isExternalListLoading ? (
            <AdminLoadingRows label="Loading external event" />
          ) : controller.isExternalDetailError ? (
            <CatchNotice
              action={{label: "Retry", onPressed: () => void controller.refreshExternalList()}}
              body="We could not check this event. Retry to load its current details."
              recipe="inline"
              title="Unable to load external event"
              tone="danger"
            />
          ) : event ? null : (
            <CatchEmptyState
              message="This record was not found in the current external-event inventory. Refresh the inventory or return to the list and select another event."
              title="External event unavailable"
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
