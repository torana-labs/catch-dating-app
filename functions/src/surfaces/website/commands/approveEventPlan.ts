import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import {type CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {configureEventRegistrationHandler,
  paidBookingRouting} from "../../../domain/bookings/publicRegistration/callables";
import {assertPublicRegistrationTerms} from "../../../domain/events/publicRegistrationTerms";
import {setEventPublicationHandler} from "../../../domain/events/progressiveSetup/callables";
import {eventPublicationReadiness} from "../../../domain/events/progressiveSetup/publicationReadiness";
import {authorizeSetupManager, receiptFor} from "../../../domain/events/progressiveSetup/service";
import {publishOrganizerFormHandler} from "../../../domain/forms/organizerForms";
import {stageAssignmentFeatureRules} from "../../../domain/live/eventSuccess/assignmentFeatureActions";
import type {AssignmentFeatureRule} from "../../../domain/live/eventSuccess/assignmentFeatureScoring";
import {eventRunUpdatesOn} from "../../../domain/messaging/eventRunUpdates/tellGuests";
import {callableWithLimits} from "../../../platform/callables/callable";
import {organizerManagers, type SignedInActor, withPhone} from "../../../platform/callables/policies";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {
  assertConfirmMatches,
  commandPreviewHash,
  commandReceiptDocumentId,
  commandReceiptKey,
  commandRequestHash,
  recordCommand,
  replayCommand,
  requirePhoneVerifiedCaller,
} from "../../../platform/commands/envelope";
import type {ApproveEventPlanCallablePayload} from "../../../platform/generated/approveEventPlanCallablePayload";
import type {ApproveEventPlanCallableResponse} from "../../../platform/generated/approveEventPlanCallableResponse";
import {BRAND} from "../../../platform/generated/brand";
import type {EventDocument} from "../../../platform/generated/firestoreAdminTypes";
import {validateApproveEventPlanCallablePayload} from "../../../platform/generated/validators/approveEventPlanInput";
import {answerPlanRequests} from "./agentDoor/approvals";
import {same} from "./eventPlanSettings";
import {basicsLines, missingWords, runLines} from "./eventPlanWords";
import {eventReviewUrl} from "./eventReviewLink";
import {publicationDependencies} from "./eventPublication";
import {type EventPlanRead, readEventPlan, readManagedEventPlan, readSavedRun, saveRun} from "./planEvent";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {validateEventSuccessPlanDocument} from
  "../../../platform/generated/validators/eventSuccessPlanDocument";

// Command event.approve-plan (contracts/commands/catalog.json): one yes to a
// whole private plan. A person reads the preview on the website and approves
// it; then the sign-up form opens, the event becomes public and booking opens,
// each through the command the Host app uses for it. An assistant can ask for
// this (agentDoor/approvals.ts) and read the preview, and never runs it.
//
// The approval covers the messages the plan lists too. They are only sent
// while event messages are switched on, which this doesn't change.
//
// A retry with the same key finishes an approval that stopped halfway: every
// step keeps its own receipt or is safe to run again.

export const COMMAND_ID = "event.approve-plan";
const MINUTE_MS = 60 * 1000;

type Payload = ApproveEventPlanCallablePayload;
type Response = ApproveEventPlanCallableResponse;
type Booking = Response["result"]["booking"];

export interface ApproveEventPlanDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  timestampFromMillis: (millis: number) => FirebaseFirestore.Timestamp;
  checkRateLimit: typeof defaultCheckRateLimit;
  messagesOn: () => boolean;
  /** Whether this organizer can be paid for a paid event. */
  paymentsReady: (db: FirebaseFirestore.Firestore, organizerId: string, amountMinor: number) => Promise<boolean>;
  publishForm: (request: CallableRequest<unknown>) => Promise<unknown>;
  publishEvent: (request: CallableRequest<unknown>) => Promise<unknown>;
  openBooking: (request: CallableRequest<unknown>) => Promise<unknown>;
  /** Ends an assistant's waiting requests for what this approval did. */
  answerRequests: typeof answerPlanRequests;
}

const defaultDeps: ApproveEventPlanDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  timestampFromMillis: (millis) => admin.firestore.Timestamp.fromMillis(millis),
  checkRateLimit: defaultCheckRateLimit,
  messagesOn: eventRunUpdatesOn,
  paymentsReady: async (db, organizerId, amountMinor) => {
    try {
      await paidBookingRouting(db, organizerId, amountMinor);
      return true;
    } catch (error) {
      if (error instanceof HttpsError && error.code === "failed-precondition") return false;
      throw error;
    }
  },
  publishForm: (request) => publishOrganizerFormHandler(request),
  publishEvent: (request) => setEventPublicationHandler(request, publicationDependencies),
  openBooking: configureEventRegistrationHandler,
  answerRequests: answerPlanRequests,
};

/** Everything one approval covers, as it stands now. */
interface Review {
  plan: EventPlanRead | null;
  reasons: string[];
  missing: string[];
  booking: Booking;
  hash: string;
}

export async function approveEventPlanHandler(request: CallableRequest<unknown>,
  deps: ApproveEventPlanDeps = defaultDeps): Promise<Response> {
  const {uid} = requirePhoneVerifiedCaller(request);
  const data = validateCallableWithAjv<Payload>(request, validateApproveEventPlanCallablePayload);
  if (data.mode === "apply") requireApproval(data);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, data.surface === "agent" ? "agent_approveEventPlan" : "approveEventPlan",
    {maxRequests: 30, windowMs: MINUTE_MS});
  if (data.mode === "preview") return respond(data.input, "previewed", await review(db, deps, uid, data.input));
  return apply(db, deps, uid, data, request);
}

// Apply publishes and checks payments in this process.
export const approveEventPlan = callableWithLimits<Payload, SignedInActor, Response>(
  {timeoutSeconds: 120, maxInstances: 10, concurrency: 10}, {
    name: "approveEventPlan",
    // Checked in the transaction that reads the event.
    policy: withPhone(organizerManagers),
    input: validateApproveEventPlanCallablePayload,
    handle: ({request}) => approveEventPlanHandler(request),
  });

/** Only a person, on our own pages, with the preview they read. */
function requireApproval(data: Payload): void {
  if (data.surface !== "website" && data.surface !== "catch_host") {
    throw new HttpsError("permission-denied",
      `Only the person you work for can approve this, in ${BRAND.name}. Nothing went public.`,
      {reason: "approval_required"});
  }
  if (!data.confirm) {
    throw new HttpsError("invalid-argument", "Review the plan before you approve it.", {reason: "confirm_required"});
  }
}

async function review(db: FirebaseFirestore.Firestore, deps: ApproveEventPlanDeps, uid: string,
  {organizerId, eventId}: Payload["input"]): Promise<Review> {
  const read = await db.runTransaction(async (tx) => {
    const [organizerSnap, deletedSnap, plan] = await Promise.all([tx.get(db.collection("organizers").doc(organizerId)),
      tx.get(db.collection("deletedUsers").doc(uid)),
      readEventPlan((ref) => tx.get(ref), db, deps, organizerId, eventId)]);
    authorizeSetupManager(organizerSnap, deletedSnap, uid);
    const openForms = plan && plan.saved.definition ? await tx.get(db.collection("organizerForms")
      .where("defaultTargetId", "==", eventId).where("purpose", "==", "application")
      .where("status", "==", "published").limit(2)) : null;
    return {plan, otherForm: openForms?.docs.some((doc) => doc.id !== plan!.formId) ?? false};
  }, {readOnly: true});
  const {plan} = read;
  const refused = (reason: string): Review => ({plan: null, reasons: [reason], missing: [], booking: null,
    hash: commandPreviewHash(COMMAND_ID, uid, {organizerId, eventId}, {reason})});
  if (!plan) return refused("event_not_found");
  const {event, organizer, draft, run, saved} = plan;
  if (event.status !== "active") return refused("event_cancelled");
  if (event.publicationState !== "private" || event.firstPublishedAt !== undefined) return refused("event_published");
  if (read.otherForm) return refused("other_form_open");

  const booking = bookingFor(event, saved.definition !== null);
  const price = event.priceInPaise ?? 0;
  const missing: string[] = [...eventPublicationReadiness({event, organizer, nowMillis: deps.now().getTime(),
    timestampFromMillis: deps.timestampFromMillis}).missing];
  if (run.problems.length > 0) missing.push("plan");
  // Guests book on the organizer's public page.
  if (booking !== null && booking !== "form" && !missing.includes("organizerVisibility") &&
      organizer.publicPage?.publishStatus !== "published") missing.push("organizerVisibility");
  if (booking !== null && price > 0 && !await deps.paymentsReady(db, organizerId, price)) missing.push("payments");
  return {plan, reasons: run.problems.map(({reason}) => reason), missing, booking,
    hash: commandPreviewHash(COMMAND_ID, uid, {organizerId, eventId}, {draft, plan: run.view,
      problems: run.problems, missing,
      booking, revision: event.setupRevision, form: saved.form?.draftRevision ?? null})};
}

/** How guests get a place once it is public; null when they can't here. */
function bookingFor(event: EventDocument, hasForm: boolean): Booking {
  if (event.externalBooking !== undefined) return null;
  // The form replaces the ordinary booking, so everyone answers it.
  if (hasForm) return "form";
  const mode = (event.priceInPaise ?? 0) > 0 ? "paid" : "free";
  try {
    assertPublicRegistrationTerms(event, mode);
    return mode;
  } catch (error) {
    // No price yet, or an event that reviews its guests.
    if (error instanceof HttpsError && error.code === "failed-precondition") return null;
    throw error;
  }
}

async function apply(db: FirebaseFirestore.Firestore, deps: ApproveEventPlanDeps, uid: string, data: Payload,
  request: CallableRequest<unknown>): Promise<Response> {
  const {organizerId, eventId} = data.input;
  const receipt = {commandId: COMMAND_ID, uid, idempotencyKey: data.idempotencyKey,
    requestHash: commandRequestHash(COMMAND_ID, uid, data.input, data.confirm)};
  const nowMillis = () => deps.now().getTime();
  const done = await db.runTransaction((tx) => replayCommand<Response>(tx, db, {...receipt, nowMillis: nowMillis()}));
  if (done) return replayed(db, deps, uid, done.response);

  const requestId = `approve-${createHash("sha256").update(commandReceiptKey(uid,
    data.idempotencyKey)).digest("hex").slice(0, 40)}`;
  const as = (input: object): CallableRequest<unknown> => ({...request, data: input});
  // This approval already made the event public, so only what follows is left.
  const published = (await receiptFor(db, uid, organizerId, requestId).get()).exists;
  let current: Review | null = null;
  if (!published) {
    current = await review(db, deps, uid, data.input);
    if (!current.plan) return respond(data.input, "refused", current);
    assertConfirmMatches(COMMAND_ID, data.confirm, current.hash);
    if (current.missing.length > 0) return respond(data.input, "refused", current);
    await publishForm(db, deps, uid, current.plan, {organizerId, eventId, requestId}, as);
    await deps.publishEvent(as({organizerId, eventId, requestId, publicationState: "published",
      expectedSetupRevision: current.plan.event.setupRevision}));
  }
  const plan = await readManagedEventPlan(db, deps, uid, data.input);
  if (!plan) throw new HttpsError("not-found", "This event is no longer available.");
  const booking = bookingFor(plan.event, plan.saved.definition !== null);
  let notOpen: string | null = null;
  if (booking !== null && booking !== "form" && plan.event.publicRegistrationEnabled !== true) {
    try {
      await deps.openBooking(as({organizerId, eventId, requestId, mode: booking,
        expectedRegistrationRevision: plan.event.publicRegistrationRevision ?? 0}));
    } catch (error) {
      if (!(error instanceof HttpsError) || error.code !== "failed-precondition") throw error;
      notOpen = error.message;
    }
  }
  await deps.answerRequests({db, now: deps.now}, uid, data.input);
  const applied = respond(data.input, "applied", {plan, reasons: [], missing: [], booking,
    hash: data.confirm!.previewHash}, {bookingOpen: booking !== null && notOpen === null, notOpen,
    receiptId: commandReceiptDocumentId(db, COMMAND_ID, uid, data.idempotencyKey)});
  const other = await db.runTransaction(async (tx) => {
    const again = await replayCommand<Response>(tx, db, {...receipt, nowMillis: nowMillis()});
    if (again) return again;
    // Receipts hold 4 KB, so a replay reads the plan back from the event.
    recordCommand(tx, db, {...receipt, nowMillis: nowMillis(),
      response: {...applied, result: {...applied.result, draft: null, plan: null}}});
    return null;
  });
  return other ? replayed(db, deps, uid, other.response) : applied;
}

async function replayed(db: FirebaseFirestore.Firestore, deps: ApproveEventPlanDeps, uid: string,
  response: Response): Promise<Response> {
  const {organizerId, eventId} = response.result;
  const plan = eventId ? await readManagedEventPlan(db, deps, uid, {organizerId, eventId}) : null;
  return {...response, status: "replayed", result: {...response.result, draft: plan?.draft ?? null,
    plan: plan?.run.view ?? null}};
}

/** Opens the sign-up form, and points the plan's rules at the version guests will answer. */
async function publishForm(db: FirebaseFirestore.Firestore, deps: ApproveEventPlanDeps, uid: string,
  {run, saved, formId}: EventPlanRead, target: {organizerId: string; eventId: string; requestId: string},
  as: (input: object) => CallableRequest<unknown>): Promise<void> {
  const {organizerId, eventId, requestId} = target;
  if (run.save) {
    // The host changed the form since the rules were made. The preview showed the result.
    await db.runTransaction(async (tx) => {
      const [event, now] = await Promise.all([tx.get(db.collection("events").doc(eventId)),
        readSavedRun((ref) => tx.get(ref), db, organizerId, eventId)]);
      if (!same(now.definition, saved.definition)) {
        throw new HttpsError("aborted", "This changed since your preview. Review it again.",
          {reason: "changed_since_preview"});
      }
      await saveRun({tx, db, deps, uid, run: {...run.save!, newPlan: null, fields: {}}, saved: now,
        event: readRecord(event, validateEventDocument), organizerId, eventId, formId, requestId: `${requestId}-sync`,
        nowMillis: deps.now().getTime()});
    });
  }
  if (!saved.form) return;
  await deps.publishForm(as({organizerId, formId,
    expectedRevision: saved.form.draftRevision + (run.save?.form ? 1 : 0)}));
  await db.runTransaction(async (tx) => {
    const planRef = db.collection("eventSuccessPlans").doc(eventId);
    const [formSnap, planSnap] = await Promise.all([tx.get(db.collection("organizerForms").doc(formId)),
      tx.get(planRef)]);
    const versionId = formSnap.data()?.activeVersionId as string;
    if (!planSnap.exists) return;
    const plan = readRecord(planSnap, validateEventSuccessPlanDocument);
    const before = (plan.assignmentFeatureRules ?? []) as AssignmentFeatureRule[];
    const rules = before.map((rule) => rule.formId === formId ? {...rule, versionId} : rule);
    if (same(before, rules)) return;
    stageAssignmentFeatureRules(tx, planRef, {rules, revision: plan.assignmentFeatureRevision ?? 0,
      requestId: `${requestId}-form`, updatedAt: deps.serverTimestamp()});
  });
}

const REFUSALS: Readonly<Record<string, string>> = {
  event_not_found: "That event isn't one of this organizer's drafts.",
  event_cancelled: "This event is canceled.",
  event_published: "This event has been published, so it's changed in the Host app.",
  other_form_open: "Another sign-up form is already open for this event. Close it in the Host app, then " +
    "approve the plan.",
};

const BOOKING_WORDS: Readonly<Record<NonNullable<Booking>, string>> = {
  form: "Guests answer the sign-up form, and the organizer confirms who has a place.",
  free: "Guests can take a place right away.",
  paid: "Guests can book and pay right away.",
};

function respond(input: Payload["input"], status: Response["status"], current: Review,
  after?: {bookingOpen: boolean; notOpen: string | null; receiptId: string}): Response {
  const {plan, missing, booking} = current;
  const actual = plan ? status : "refused";
  const eventId = plan ? input.eventId : null;
  return {
    commandId: COMMAND_ID, status: actual, previewHash: current.hash, summary: summaryFor(actual, current,
      after?.notOpen ?? null),
    effects: after && plan ? [{kind: "published_event", ref: `events/${input.eventId}`,
      label: `Public: ${plan.draft.name}`.slice(0, 200)},
    ...(booking === "form" ? [{kind: "published_form", ref: `organizerForms/${plan.formId}`, label:
        "Sign-up form, open"}] : [])] : [],
    next: [], receiptId: after?.receiptId ?? null,
    result: {organizerId: input.organizerId, eventId, draft: plan?.draft ?? null, plan: plan?.run.view ?? null,
      missing: plan ? missing : null, reviewUrl: eventId ? eventReviewUrl(eventId) : null,
      reasons: [...new Set(current.reasons)], problems: plan ? plan.run.problems : current.reasons.map((reason) =>
        ({reason, message: REFUSALS[reason], fixes: []})),
      booking, published: after !== undefined, bookingOpen: after?.bookingOpen ?? false},
  };
}

function summaryFor(status: Response["status"], {plan, reasons, missing, booking}: Review, notOpen: string | null):
  Response["summary"] {
  if (!plan) return {headline: "This plan can't be approved.", lines: reasons.map((reason) => REFUSALS[reason])};
  const {name} = plan.draft;
  const needs = missing.length > 0 ? `Before it can go public it needs ${missingWords(missing)}.` : null;
  if (status === "refused") return {headline: `"${name}" isn't ready to go public.`.slice(0, 200), lines: [needs!]};
  const bookingLine = booking ? BOOKING_WORDS[booking] : "Guests can't book it directly.";
  if (status === "previewed") {
    return {headline: `Approving makes "${name}" public.`.slice(0, 200), lines: [...basicsLines({...plan.draft, description: null}),
      ...runLines(plan.run.view), bookingLine, ...(needs ? [needs] : [])]};
  }
  return {headline: `"${name}" is public.`.slice(0, 200),
    lines: [notOpen ? `Booking isn't open yet. ${notOpen}`.slice(0, 300) : bookingLine]};
}
