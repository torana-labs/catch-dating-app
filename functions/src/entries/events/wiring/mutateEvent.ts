import {
  deleteEventSuccessPlan,
  prepareNewEventSuccessPlan,
} from "../../../domain/live/eventSuccessPlan";
import {refreshOrganizerNextEvent} from
  "../../../domain/organizers/syncOrganizerNextEvent";
import {announceNewEvent} from "../../../domain/messaging/newEventNews";
import {eventHasBookingPayments} from "../../../domain/payments/bookingPayments";
import {stageCancelledEventRefunds} from
  "../../../domain/payments/legacyRefunds/recovery";
import {
  cancelEventHandler,
  createEventHandler,
  deleteEventHandler,
  type EventMutationDeps,
  eventMutationPlatformDeps,
  type EventMutationSteps,
  updateEventHandler,
} from "../../../domain/events/mutateEvent";
import {eventManagers, organizerManagers} from
  "../../../platform/callables/policies";
import {validateCreateEventCallablePayload} from
  "../../../platform/generated/validators/createEventInput";
import {callable} from "../../../platform/callables/callable";
import {validateUpdateEventCallablePayload} from
  "../../../platform/generated/validators/updateEventInput";
import {validateCancelEventCallablePayload} from
  "../../../platform/generated/validators/cancelEventInput";
import {validateDeleteEventCallablePayload} from
  "../../../platform/generated/validators/deleteEventInput";

export const eventMutationSteps: EventMutationSteps = {
  prepareNewPlan: prepareNewEventSuccessPlan,
  deletePlan: deleteEventSuccessPlan,
  hasBookingPayments: eventHasBookingPayments,
  announceNewEvent: (event) => announceNewEvent(event),
};

const eventMutationDeps:
  Required<Omit<EventMutationDeps, "sendNotification">> = {
    ...eventMutationPlatformDeps,
    ...eventMutationSteps,
    refreshOrganizerNextEvent,
    prepareCancellationRefunds: stageCancelledEventRefunds,
  };

export const createEvent = callable({
  name: "createEvent",
  policy: organizerManagers,
  input: validateCreateEventCallablePayload,
  handler: (request) => createEventHandler(request, eventMutationDeps),
});
export const updateEvent = callable({
  name: "updateEvent",
  policy: eventManagers,
  input: validateUpdateEventCallablePayload,
  handler: (request) => updateEventHandler(request, eventMutationDeps),
});
export const cancelEvent = callable({
  name: "cancelEvent",
  policy: eventManagers,
  input: validateCancelEventCallablePayload,
  handler: (request) => cancelEventHandler(request, eventMutationDeps),
});
export const deleteEvent = callable({
  name: "deleteEvent",
  policy: eventManagers,
  input: validateDeleteEventCallablePayload,
  handler: (request) => deleteEventHandler(request, eventMutationDeps),
});
