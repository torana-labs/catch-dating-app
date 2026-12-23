import {onCall} from "firebase-functions/v2/https";
import {
  deleteEventSuccessPlan,
  prepareNewEventSuccessPlan,
} from "../../domain/live/eventSuccessPlan";
import {refreshOrganizerNextEvent} from
  "../../organizers/syncOrganizerNextEvent";
import {eventHasBookingPayments} from "../../payments/bookingPayments";
import {stageCancelledEventRefunds} from
  "../../payments/legacyRefunds/recovery";
import {appCheckCallableOptions} from "../../shared/callableOptions";
import {
  cancelEventHandler,
  createEventHandler,
  deleteEventHandler,
  type EventMutationDeps,
  eventMutationPlatformDeps,
  type EventMutationSteps,
  updateEventHandler,
} from "../mutateEvent";

export const eventMutationSteps: EventMutationSteps = {
  prepareNewPlan: prepareNewEventSuccessPlan,
  deletePlan: deleteEventSuccessPlan,
  hasBookingPayments: eventHasBookingPayments,
};

const eventMutationDeps: Required<EventMutationDeps> = {
  ...eventMutationPlatformDeps,
  ...eventMutationSteps,
  refreshOrganizerNextEvent,
  prepareCancellationRefunds: stageCancelledEventRefunds,
};

export const createEvent = onCall(
  appCheckCallableOptions,
  (request) => createEventHandler(request, eventMutationDeps)
);
export const updateEvent = onCall(
  appCheckCallableOptions,
  (request) => updateEventHandler(request, eventMutationDeps)
);
export const cancelEvent = onCall(
  appCheckCallableOptions,
  (request) => cancelEventHandler(request, eventMutationDeps)
);
export const deleteEvent = onCall(
  appCheckCallableOptions,
  (request) => deleteEventHandler(request, eventMutationDeps)
);
