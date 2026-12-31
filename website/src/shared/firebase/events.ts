import type {ManageEventApprovalNotificationsCallablePayload} from "../../../../functions/src/platform/generated/manageEventApprovalNotificationsCallablePayload";
import type {ManageEventApprovalNotificationsCallableResponse} from "../../../../functions/src/platform/generated/manageEventApprovalNotificationsCallableResponse";
import type {ManageEventOfferCheckoutCallablePayload} from "../../../../functions/src/platform/generated/manageEventOfferCheckoutCallablePayload";
import type {ManageEventOfferCheckoutCallableResponse} from "../../../../functions/src/platform/generated/manageEventOfferCheckoutCallableResponse";
import type {ManagePublicEventCheckoutCallablePayload} from "../../../../functions/src/platform/generated/managePublicEventCheckoutCallablePayload";
import type {ManagePublicEventCheckoutCallableResponse} from "../../../../functions/src/platform/generated/managePublicEventCheckoutCallableResponse";
import type {RecordEventInviteLinkOpenCallablePayload} from "../../../../functions/src/platform/generated/recordEventInviteLinkOpenCallablePayload";
import type {RegisterPublicEventCallablePayload} from "../../../../functions/src/platform/generated/registerPublicEventCallablePayload";
import type {RegisterPublicEventCallableResponse} from "../../../../functions/src/platform/generated/registerPublicEventCallableResponse";
import type {ResolveEventInviteLandingCallablePayload} from "../../../../functions/src/platform/generated/resolveEventInviteLandingCallablePayload";
import type {ResolveEventInviteLandingCallableResponse} from "../../../../functions/src/platform/generated/resolveEventInviteLandingCallableResponse";
import {eventRuntimeFirebaseConfigured, publicEventRegistrationFirebaseConfigured, publicFormsFirebaseConfigured} from "./firebaseConfig";
import {getFirebaseRuntime, invokeWebsiteCallable} from "./runtime";

/** What a server that predates includeEventDetails says about the field. */
const detailsUnknown = "includeEventDetails: must NOT have additional properties";

/**
 * Asks for the organizer and place with a read, and asks again without them
 * when the server does not know the field yet, so the website and Functions
 * can go live in either order. A strict refusal comes before any work, so the
 * second read repeats nothing.
 */
async function withEventDetails<Response>(read: (details: {includeEventDetails?: true}) => Promise<Response>): Promise<Response> {
  try {
    return await read({includeEventDetails: true});
  } catch (error) {
    const {code, message} = error as {code?: unknown; message?: unknown};
    if (code !== "functions/invalid-argument" || !String(message).includes(detailsUnknown)) throw error;
    return read({});
  }
}

/**
 * Public event registration, checkout, invites and the guest's live event documents.
 */
export type RegisterPublicEventPayload = RegisterPublicEventCallablePayload;
export type RegisterPublicEventResponse = RegisterPublicEventCallableResponse;
export type EventInviteLanding = ResolveEventInviteLandingCallableResponse;

export type EventOfferCheckoutResponse = ManageEventOfferCheckoutCallableResponse;

export async function manageEventOfferCheckout(
  payload: ManageEventOfferCheckoutCallablePayload
): Promise<ManageEventOfferCheckoutCallableResponse> {
  const send = (details: {includeEventDetails?: true}) => invokeWebsiteCallable<unknown, ManageEventOfferCheckoutCallableResponse>(
    "manageEventOfferCheckout", {...payload, includeEventAccess: true, ...details},
    publicFormsFirebaseConfigured, "Event invitation checkout");
  // Only a claim or a find answers with the offer itself.
  return payload.action === "claim" || payload.action === "find" ? withEventDetails(send) : send({});
}

export async function registerPublicEvent(
  payload: RegisterPublicEventPayload
): Promise<RegisterPublicEventResponse> {
  return invokeWebsiteCallable<RegisterPublicEventPayload, RegisterPublicEventResponse>(
    "registerPublicEvent", payload, publicEventRegistrationFirebaseConfigured, "Website event registrations");
}

export async function recordEventInviteLinkOpen(
  payload: RecordEventInviteLinkOpenCallablePayload
): Promise<{accepted: boolean; inviteLinkId: string}> {
  return invokeWebsiteCallable(
    "recordEventInviteLinkOpen",
    payload,
    publicEventRegistrationFirebaseConfigured || eventRuntimeFirebaseConfigured
  );
}

export async function resolveEventInviteLanding(
  payload: ResolveEventInviteLandingCallablePayload
): Promise<ResolveEventInviteLandingCallableResponse> {
  return invokeWebsiteCallable(
    "resolveEventInviteLanding",
    payload,
    publicEventRegistrationFirebaseConfigured || eventRuntimeFirebaseConfigured
  );
}

export async function managePublicEventCheckout(payload: ManagePublicEventCheckoutCallablePayload): Promise<ManagePublicEventCheckoutCallableResponse> {
  const send = (details: {includeEventDetails?: true}) => invokeWebsiteCallable<unknown, ManagePublicEventCheckoutCallableResponse>(
    "managePublicEventCheckout", {...payload, ...details}, publicEventRegistrationFirebaseConfigured, "Event registration");
  // A payment callback is sent once, as it always was.
  return payload.action === "find" || payload.action === "status" && payload.callback === null ? withEventDetails(send) : send({});
}

/** The raw documents behind a guest's step on an event page; the caller parses them. */
export interface GuestEventDocuments {
  entry: unknown;
  status: unknown;
  bookingFacts: unknown;
}

/**
 * Listens to the event's guest entry, the signed-in guest's own row for it
 * and their booking facts, and reports all three once each has arrived.
 * The UID comes from the signed-in account; rules let a guest read only
 * their own row and facts.
 */
export async function watchGuestEventDocuments(
  eventId: string,
  uid: string,
  onValue: (documents: GuestEventDocuments) => void,
  onError: (error: Error) => void
): Promise<() => void> {
  const runtime = await getFirebaseRuntime();
  if (!runtime || !(publicEventRegistrationFirebaseConfigured || publicFormsFirebaseConfigured)) {
    throw new Error("Event guest status are not configured for this build.");
  }
  const {doc, onSnapshot} = await import("firebase/firestore");
  const documents: Partial<Record<keyof GuestEventDocuments, unknown>> = {};
  const listen = (key: keyof GuestEventDocuments, path: string, id: string) =>
    onSnapshot(doc(runtime.firestore, path, id), (snapshot) => {
      documents[key] = snapshot.data() ?? null;
      if ("entry" in documents && "status" in documents && "bookingFacts" in documents) {
        onValue({entry: documents.entry, status: documents.status, bookingFacts: documents.bookingFacts});
      }
    }, (error) => onError(error));
  const stops = [
    listen("entry", "eventGuestEntries", eventId),
    listen("status", "guestEventStatuses", `${eventId}_${uid}`),
    listen("bookingFacts", "guestBookingFacts", uid),
  ];
  return () => stops.forEach((stop) => stop());
}


export async function manageEventApprovalNotifications(
  payload: ManageEventApprovalNotificationsCallablePayload
): Promise<ManageEventApprovalNotificationsCallableResponse> {
  return invokeWebsiteCallable("manageEventApprovalNotifications", payload,
    publicEventRegistrationFirebaseConfigured || publicFormsFirebaseConfigured,
    "Application notifications");
}
