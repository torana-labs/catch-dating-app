import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {callable} from "../../../platform/callables/callable";
import {signedIn, withPhone} from "../../../platform/callables/policies";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {requirePhoneVerifiedCaller} from "../../../platform/commands/envelope";
import type {GetTryItDraftsCallableResponse} from "../../../platform/generated/getTryItDraftsCallableResponse";
import type {SendTryItDraftsLinkCallableResponse} from "../../../platform/generated/sendTryItDraftsLinkCallableResponse";
import {validateGetTryItDraftsCallablePayload} from "../../../platform/generated/validators/getTryItDraftsInput";
import {validateSendTryItDraftsLinkCallablePayload} from "../../../platform/generated/validators/sendTryItDraftsLinkInput";
import {isTryItFormDraft} from "../../../domain/forms/tryItForms";
import {defaultDraftsWhatsappDeps, sendDraftsLink, type DraftsWhatsappConfig, type DraftsLinkOutcome} from "./tryItDraftsWhatsapp";
import {TRY_IT_WORKSPACES, type StoredTryItWorkspace} from "./workspace";
import {isTryItDraft} from "./workspaceDisposal";
import {workspaceDeletesAt} from "./workspaceExpiry";

// Coming back to what the website's try-it tools made. A tool keeps its
// result in the account's try-it workspace (workspace.ts); the browser tab
// only remembers the last draft event. These two callables open it again on
// any device, for the phone number that made it:
//
// - getTryItDrafts reads the workspace: the private organizer, the draft
//   events and forms the tools recorded that are still private, and when they
//   go (workspaceDeletesAt). Reading is not using: it never moves the expiry.
// - sendTryItDraftsLink sends the page's link to the caller's own verified
//   number on WhatsApp, off until the owner switches it on.

const HOUR_MS = 60 * 60 * 1000;

export interface TryItDraftsDeps {
  firestore: () => FirebaseFirestore.Firestore;
  checkRateLimit: typeof defaultCheckRateLimit;
  whatsapp: () => Pick<DraftsWhatsappConfig, "linkEnabled" | "reminderEnabled">;
  sendLink: (uid: string, phone: string) => Promise<DraftsLinkOutcome>;
}

const defaultDeps: TryItDraftsDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit: defaultCheckRateLimit,
  whatsapp: () => defaultDraftsWhatsappDeps.config(),
  sendLink: (uid, phone) => sendDraftsLink(defaultDraftsWhatsappDeps, {uid, phone}),
};

const text = (value: unknown) => typeof value === "string" ? value : "";

/** The caller's live workspace, or null when they have none or it was deleted. */
async function ownWorkspace(db: FirebaseFirestore.Firestore, uid: string) {
  const pointer = (await db.collection(TRY_IT_WORKSPACES).doc(uid).get()).data() as StoredTryItWorkspace | undefined;
  if (!pointer || pointer.state === "expired") return null;
  const organizer = (await db.collection("organizers").doc(pointer.organizerId).get()).data();
  return organizer && organizer.ownerUserId === uid ? {pointer, organizer} : null;
}

export async function getTryItDraftsHandler(request: CallableRequest<unknown>,
  deps: TryItDraftsDeps = defaultDeps): Promise<GetTryItDraftsCallableResponse> {
  const {uid} = requirePhoneVerifiedCaller(request);
  validateCallableWithAjv(request, validateGetTryItDraftsCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "getTryItDrafts", {maxRequests: 120, windowMs: HOUR_MS});
  const {linkEnabled: link, reminderEnabled: reminder} = deps.whatsapp();
  const whatsapp = {link, reminder};
  const workspace = await ownWorkspace(db, uid);
  if (!workspace) return {organizer: null, deletesAt: null, events: [], forms: [], whatsapp};
  const {pointer, organizer} = workspace;
  const [deletesAt, events, forms] = await Promise.all([
    workspaceDeletesAt(db, pointer), draftEvents(db, pointer), draftForms(db, pointer)]);
  const publishStatus = (organizer.publicPage as {publishStatus?: unknown} | undefined)?.publishStatus;
  return {
    organizer: {organizerId: pointer.organizerId, name: text(organizer.name),
      marketId: text(organizer.locationMarketId) || null, publishStatus: publishStatus === "published" ? "published" : "draft"},
    deletesAt, events, forms, whatsapp,
  };
}

/** The recorded draft events that are still private, newest first, each with how many guests are on it. */
async function draftEvents(db: FirebaseFirestore.Firestore, pointer: StoredTryItWorkspace):
  Promise<GetTryItDraftsCallableResponse["events"]> {
  const found = await Promise.all([...pointer.tryItEventIds ?? []].reverse().map(async (eventId) => {
    const event = (await db.collection("events").doc(eventId).get()).data();
    if (!event || event.organizerId !== pointer.organizerId || !isTryItDraft(event)) return null;
    const guests = await db.collection("eventAttendees").where("eventId", "==", eventId).count().get();
    return {eventId, name: text(event.name), localDate: text(event.eventLocalDate),
      localStartTime: text(event.eventLocalStartTime), guestCount: guests.data().count};
  }));
  return found.filter((event) => event !== null);
}

async function draftForms(db: FirebaseFirestore.Firestore, pointer: StoredTryItWorkspace):
  Promise<GetTryItDraftsCallableResponse["forms"]> {
  const found = await Promise.all([...pointer.tryItFormIds ?? []].reverse().map(async (formId) => {
    const form = (await db.collection("organizerForms").doc(formId).get()).data();
    return form && isTryItFormDraft(form, pointer.organizerId) ? {formId, title: text(form.title)} : null;
  }));
  return found.filter((form) => form !== null);
}

export const getTryItDrafts = callable({
  name: "getTryItDrafts",
  policy: withPhone(signedIn),
  input: validateGetTryItDraftsCallablePayload,
  handler: (request) => getTryItDraftsHandler(request),
});

const linkStatus: Record<DraftsLinkOutcome, SendTryItDraftsLinkCallableResponse["status"]> = {
  accepted: "sent", replayed: "already_sent", stopped: "stopped", unavailable: "unavailable", failed: "failed",
};

export async function sendTryItDraftsLinkHandler(request: CallableRequest<unknown>,
  deps: TryItDraftsDeps = defaultDeps): Promise<SendTryItDraftsLinkCallableResponse> {
  const {uid, phone} = requirePhoneVerifiedCaller(request);
  validateCallableWithAjv(request, validateSendTryItDraftsLinkCallablePayload);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "sendTryItDraftsLink", {maxRequests: 10, windowMs: HOUR_MS});
  if (!deps.whatsapp().linkEnabled) return {status: "unavailable"};
  if (!await ownWorkspace(db, uid)) {
    throw new HttpsError("failed-precondition", "There are no drafts for this number.", {reason: "no_workspace"});
  }
  return {status: linkStatus[await deps.sendLink(uid, phone)]};
}

export const sendTryItDraftsLink = callable({
  name: "sendTryItDraftsLink",
  policy: withPhone(signedIn),
  input: validateSendTryItDraftsLinkCallablePayload,
  handler: (request) => sendTryItDraftsLinkHandler(request),
});
