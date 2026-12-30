import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {callable} from "../../../platform/callables/callable";
import {organizerManagers, type SignedInActor, withPhone}
  from "../../../platform/callables/policies";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {currencyFor, marketForIdOrAlias} from "../../../platform/locations/marketConfig";
import {assertPrivateEventBasicsEditable} from "../../../domain/events/progressiveSetup/commitments";
import {localStartMillis} from "../../../domain/events/progressiveSetup/basics";
import {updatePrivateEventDetails, type UpdatePrivateEventDetailsCommand} from "../../../domain/events/progressiveSetup/details";
import {eventPublicationReadiness} from "../../../domain/events/progressiveSetup/publicationReadiness";
import {authorizeSetupManager, createPrivateEventSetup, updatePrivateEventBasics,
  type ProgressiveSetupDependencies} from "../../../domain/events/progressiveSetup/service";
import {assertCanSetEventPrice} from "../../../domain/events/eventPriceAuthority";
import {eventPolicyFromEvent} from "../../../domain/events/eventPolicy";
import {isEventPolicyTerms} from "../../../domain/events/configuredEvent";
import {projectManagerEventSetupDefaults} from "../../../domain/formats/eventSetupDefaults/service";
import {eventSetupDefaultsDependencies} from "../../../domain/formats/eventSetupDefaults/dependencies";
import type {PlanEventCallablePayload} from "../../../platform/generated/planEventCallablePayload";
import type {PlanEventCallableResponse} from "../../../platform/generated/planEventCallableResponse";
import type {EventDocument, EventFormatSnapshot, OrganizerDocument} from "../../../platform/generated/firestoreAdminTypes";
import {validatePlanEventCallablePayload} from "../../../platform/generated/validators/planEventInput";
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
import {createEventSuccessPlan} from "../../../domain/live/eventSuccessPlan";
import {assignmentFeaturePatch, stageAssignmentFeatureRules} from "../../../domain/live/eventSuccess/assignmentFeatureActions";
import {planSetupRefusal, stagePlanSetupUpdate} from "../../../domain/live/eventSuccess/planSetup";
import {eventRunUpdatesOn} from "../../../domain/messaging/eventRunUpdates/tellGuests";
import {createOrganizerFormInTransaction,
  replaceOrganizerFormDraftInTransaction} from "../../../domain/forms/organizerForms";
import {randomId} from "../../../platform/records/randomId";
import {ACTIVITY_FORMATS, DISTANCE_ACTIVITIES} from "./eventPlanActivities";
import {planFormId} from "./eventPlanForm";
import {planRun, RUN_ASKS, same, withStartingValues, type PlannedRun, type PlanProblem, type PlanRunParams,
  type SavedRun} from "./eventPlanSettings";
import {basicsLines, missingWords, runLines} from "./eventPlanWords";
import {eventReviewUrl} from "./eventReviewLink";
import {readRecord, readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {validateOrganizerDocument} from
  "../../../platform/generated/validators/organizerDocument";
import {validateEventSuccessPlanDocument} from
  "../../../platform/generated/validators/eventSuccessPlanDocument";
import {validateOrganizerFormDocument} from
  "../../../platform/generated/validators/organizerFormDocument";
import {validateOrganizerFormDraftDocument} from
  "../../../platform/generated/validators/organizerFormDraftDocument";

// Command event.plan (contracts/commands/catalog.json). A phone-verified
// manager of an organizer describes an event in flat, plain fields: the
// basics, and how it runs when it is more than a meetup. Preview shows the
// whole plan as it would be saved, and apply saves it through the services the
// Host app uses: createPrivateEventSetup or updatePrivateEventBasics for the
// name, date and time, updatePrivateEventDetails for the rest, then the live
// plan and the sign-up form (eventPlanSettings.ts, eventPlanForm.ts). Each step
// keeps its own receipt, so a retry never makes a second event. An edit that
// stops halfway changed the event, so its retry is refused and a new preview
// shows what is left.
//
// The plan is private. The venue is only a name here: a person picks the exact
// place and approves everything at once with event.approve-plan. Published
// events are changed in the Host app.

export const COMMAND_ID = "event.plan";
const MINUTE_MS = 60 * 1000;

type Response = PlanEventCallableResponse;
type Input = PlanEventCallablePayload["input"];
type Draft = NonNullable<Response["result"]["draft"]>;
type Details = UpdatePrivateEventDetailsCommand["details"];

export interface PlanEventDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  timestampFromMillis: (millis: number) => FirebaseFirestore.Timestamp;
  checkRateLimit: typeof defaultCheckRateLimit;
  /** Whether events tell guests anything yet. */
  messagesOn: () => boolean;
}

const defaultDeps: PlanEventDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  timestampFromMillis: (millis) => admin.firestore.Timestamp.fromMillis(millis),
  checkRateLimit: defaultCheckRateLimit,
  messagesOn: eventRunUpdatesOn,
};

/** What apply would save, worked out from the input and the stored event. */
interface Plan {
  draft: Draft | null;
  problems: PlanProblem[];
  run: PlannedRun;
  /** What the run was worked out from, but for the event's own records. */
  runParams: Omit<PlanRunParams, "saved" | "eventId" | "formId"> | null;
  hash: string;
  /** The stored event's revision; null for a new draft. */
  revision: number | null;
  city: {cityId: string; marketId: string} | null;
  basicsChange: boolean;
  details: Details;
  preferencesHash: string;
}

export async function planEventHandler(request: CallableRequest<unknown>,
  deps: PlanEventDeps = defaultDeps): Promise<Response> {
  const {uid} = requirePhoneVerifiedCaller(request);
  const data = validateCallableWithAjv<PlanEventCallablePayload>(request, validatePlanEventCallablePayload);
  const input = normalizedInput(data.input);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "planEvent", {maxRequests: 60, windowMs: MINUTE_MS});
  if (data.mode === "preview") {
    const plan = await db.runTransaction((tx) => planDraft(tx, db, deps, uid, input), {readOnly: true});
    return respond(input, planStatus(plan), plan);
  }
  return apply(db, deps, uid, data, input);
}

export const planEvent = callable<PlanEventCallablePayload, SignedInActor, Response>({
  name: "planEvent",
  // Checked in the transaction that reads the event.
  policy: withPhone(organizerManagers),
  input: validatePlanEventCallablePayload,
  handle: ({request}) => planEventHandler(request),
});

async function apply(db: FirebaseFirestore.Firestore, deps: PlanEventDeps, uid: string,
  data: PlanEventCallablePayload, input: Input): Promise<Response> {
  const nowMillis = deps.now().getTime();
  const requestHash = commandRequestHash(COMMAND_ID, uid, input, data.confirm ?? null);
  const receipt = {commandId: COMMAND_ID, uid, idempotencyKey: data.idempotencyKey, requestHash, nowMillis};
  const replay = await db.runTransaction((tx) => replayCommand<Response>(tx, db, receipt));
  if (replay) return replayed(db, deps, uid, replay.response);

  const plan = await db.runTransaction((tx) => planDraft(tx, db, deps, uid, input), {readOnly: true});
  if (!plan.draft || !plan.city || plan.problems.length > 0) return respond(input, planStatus(plan), plan);
  assertConfirmMatches(COMMAND_ID, data.confirm, plan.hash);
  if (!input.eventId) {
    await deps.checkRateLimit(db, uid, "planEventCreate", {maxRequests: 10, windowMs: MINUTE_MS});
  }

  const {draft} = plan;
  const organizerId = input.organizerId;
  const service: ProgressiveSetupDependencies = {db, timestampFromMillis: deps.timestampFromMillis,
    serverTimestamp: deps.serverTimestamp, assertBasicsEditable: assertPrivateEventBasicsEditable};
  const requestId = (step: string) => `plan${step}-${createHash("sha256")
    .update(commandReceiptKey(uid, data.idempotencyKey)).digest("hex").slice(0, 40)}`;
  const basics = {name: draft.name, city: {mode: "set" as const, value: plan.city}, localDate: draft.localDate,
    localStartTime: draft.localStartTime, timezone: {mode: "set" as const, value: draft.timezone}};
  let saved = {eventId: input.eventId ?? "", setupRevision: plan.revision ?? 0};
  if (!input.eventId) {
    saved = await createPrivateEventSetup({actorUid: uid, deps: service,
      command: {organizerId, requestId: requestId("new"), basics}});
  } else if (plan.basicsChange) {
    saved = await updatePrivateEventBasics({actorUid: uid, deps: service, command: {organizerId,
      requestId: requestId("basics"), basics, eventId: input.eventId, expectedSetupRevision: saved.setupRevision}});
  }
  if (Object.keys(plan.details).length > 0) {
    saved = await updatePrivateEventDetails({actorUid: uid, deps: service, command: {organizerId,
      eventId: saved.eventId,
      requestId: requestId("details"), expectedSetupRevision: saved.setupRevision,
      reviewedDefaultsHash: plan.preferencesHash, details: plan.details}});
  }

  const formId = planFormId(organizerId, saved.eventId);
  const {first, response} = await db.runTransaction(async (tx) => {
    const again = await replayCommand<Response>(tx, db, receipt);
    if (again) return {first: false, response: again.response};
    const [eventSnap, organizerSnap, savedRun] = await Promise.all([
      tx.get(db.collection("events").doc(saved.eventId)), tx.get(db.collection("organizers").doc(organizerId)),
      readSavedRun((ref) => tx.get(ref), db, organizerId, saved.eventId)]);
    // Nobody changed the event, its plan or its form since the preview.
    const run = planRun({...plan.runParams!, saved: savedRun, eventId: saved.eventId, formId});
    const event = readRecord(eventSnap, validateEventDocument);
    if (event.setupRevision !== saved.setupRevision || !same(run.view, plan.run.view)) {
      throw new HttpsError("aborted", "This changed since your preview. Review it again.",
        {reason: "changed_since_preview"});
    }
    if (run.save) {
      await saveRun({tx, db, deps, uid, run: run.save, saved: savedRun, event,
        organizerId, eventId: saved.eventId, formId, requestId: requestId("rules"), nowMillis});
    }
    const {missing} = eventPublicationReadiness({event,
      organizer: readRecord(organizerSnap, validateOrganizerDocument),
      nowMillis, timestampFromMillis: deps.timestampFromMillis});
    const applied = respond(input, "applied", plan, {eventId: saved.eventId, missing,
      receiptId: commandReceiptDocumentId(db, COMMAND_ID, uid, data.idempotencyKey)});
    // Receipts hold 4 KB, so a replay reads the plan back from the event.
    recordCommand(tx, db, {...receipt, response: {...applied, result: {...applied.result, draft: null, plan: null}}});
    return {first: true, response: applied};
  });
  return first ? response : replayed(db, deps, uid, response);
}

/** The first answer again, with the plan as the event has it now. */
async function replayed(db: FirebaseFirestore.Firestore, deps: PlanEventDeps, uid: string,
  response: Response): Promise<Response> {
  const {organizerId, eventId} = response.result;
  const now = eventId ? await readManagedEventPlan(db, deps, uid, {organizerId, eventId}) : null;
  return {...response, status: "replayed", result: {...response.result, draft: now?.draft ?? null,
    plan: now?.run.view ?? null}};
}

/** The plan as saved, for someone who may still manage it. */
export const readManagedEventPlan = (db: FirebaseFirestore.Firestore, deps: Parameters<typeof readEventPlan>[2],
  uid: string, {organizerId, eventId}: {organizerId: string; eventId: string}) => db.runTransaction(async (tx) => {
  const [organizerSnap, deletedSnap, plan] = await Promise.all([tx.get(db.collection("organizers").doc(organizerId)),
    tx.get(db.collection("deletedUsers").doc(uid)),
    readEventPlan((ref) => tx.get(ref), db, deps, organizerId, eventId)]);
  authorizeSetupManager(organizerSnap, deletedSnap, uid);
  return plan;
}, {readOnly: true});

type Read = (ref: FirebaseFirestore.DocumentReference) => Promise<FirebaseFirestore.DocumentSnapshot>;

export async function readSavedRun(get: Read, db: FirebaseFirestore.Firestore, organizerId: string,
  eventId: string): Promise<SavedRun> {
  const formId = planFormId(organizerId, eventId);
  const [plan, form, draft] = await Promise.all([get(db.collection("eventSuccessPlans").doc(eventId)),
    get(db.collection("organizerForms").doc(formId)), get(db.collection("organizerFormDrafts").doc(formId))]);
  return {
    plan: plan.exists ? readRecord(plan, validateEventSuccessPlanDocument) : null,
    form: form.exists ? readRecord(form, validateOrganizerFormDocument) : null,
    definition: draft.exists ? readRecord(draft, validateOrganizerFormDraftDocument).definition : null,
  };
}

export interface EventPlanRead {
  event: EventDocument; organizer: OrganizerDocument; draft: Draft; run: PlannedRun; saved: SavedRun; formId: string;
}

/** A saved plan, checked in full; null when the event isn't this organizer's. */
export async function readEventPlan(get: Read, db: FirebaseFirestore.Firestore,
  deps: Pick<PlanEventDeps, "messagesOn" | "serverTimestamp" | "timestampFromMillis">, organizerId: string,
  eventId: string): Promise<EventPlanRead | null> {
  const [eventSnap, organizerSnap, saved] = await Promise.all([get(db.collection("events").doc(eventId)),
    get(db.collection("organizers").doc(organizerId)), readSavedRun(get, db, organizerId, eventId)]);
  const event = readRecordIfAny(eventSnap, validateEventDocument);
  const organizer = readRecordIfAny(organizerSnap, validateOrganizerDocument);
  if (!event || !organizer || event.organizerId !== organizerId || event.setupRevision === undefined) return null;
  const draft = storedDraft(event);
  const formId = planFormId(organizerId, eventId);
  return {event, organizer, draft, saved, formId, run: planRun({input: {organizerId}, draft, format: event.eventFormat,
    shapeChanged: false, activityChanged: false, recheck: true, startMillis: event.startTime.toMillis(), saved,
    organizer,
    organizerId, eventId, formId, messagesOn: deps.messagesOn(), serverTimestamp: deps.serverTimestamp,
    timestampFromMillis: deps.timestampFromMillis})};
}

/** Writes the form, then the live plan. The forms service reads before it writes, so it goes first. */
export async function saveRun({tx, db, deps, uid, run, saved, event, organizerId, eventId, formId, requestId,
  nowMillis}: {
  tx: FirebaseFirestore.Transaction; db: FirebaseFirestore.Firestore; uid: string;
  deps: Pick<PlanEventDeps, "serverTimestamp" | "timestampFromMillis">;
  run: NonNullable<PlannedRun["save"]>; saved: SavedRun; event: EventDocument; organizerId: string; eventId: string;
  formId: string; requestId: string; nowMillis: number;
}): Promise<void> {
  const planRef = db.collection("eventSuccessPlans").doc(eventId);
  if (saved.plan && planSetupRefusal(event, saved.plan as unknown as Record<string, unknown>, eventId, nowMillis)) {
    throw new HttpsError("failed-precondition", "This event's plan can't be changed any more. Open it in the Host app.",
      {reason: "plan_not_editable"});
  }
  const timestamp = () => deps.timestampFromMillis(nowMillis);
  if (run.form?.content) {
    await createOrganizerFormInTransaction({db, tx, actorUid: uid, organizerId, formId, templateId: "", title: null,
      defaultTargetKind: "event", defaultTargetId: eventId, publicFormId: randomId(24), timestamp,
      imported: run.form.content});
  } else if (run.form) {
    await replaceOrganizerFormDraftInTransaction({db, tx, actorUid: uid, organizerId, formId, timestamp,
      expectedRevision: saved.form!.draftRevision, definition: run.form.definition});
  }
  const rules = run.featureRules;
  if (run.newPlan) {
    createEventSuccessPlan(db, tx, eventId, {...run.newPlan, ...(rules ? assignmentFeaturePatch(rules, 0,
      requestId) : {})});
    return;
  }
  stagePlanSetupUpdate(tx, planRef, run.fields, deps.serverTimestamp);
  if (rules) {
    stageAssignmentFeatureRules(tx, planRef, {rules, revision: saved.plan?.assignmentFeatureRevision ?? 0, requestId,
      updatedAt: deps.serverTimestamp()});
  }
}

/** Reads the organizer and, for a change, the event; writes nothing. */
async function planDraft(tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore, deps: PlanEventDeps,
  uid: string, input: Input): Promise<Plan> {
  const [organizerSnap, deletedSnap, defaultsSnap, eventSnap, saved] = await Promise.all([
    tx.get(db.collection("organizers").doc(input.organizerId)),
    tx.get(db.collection("deletedUsers").doc(uid)),
    tx.get(db.collection("organizerEventSetupDefaults").doc(input.organizerId)),
    input.eventId ? tx.get(db.collection("events").doc(input.eventId)) : Promise.resolve(null),
    input.eventId ? readSavedRun((ref) => tx.get(ref), db, input.organizerId, input.eventId) :
      Promise.resolve({plan: null, form: null, definition: null}),
  ]);
  const organizer = authorizeSetupManager(organizerSnap, deletedSnap, uid);
  const defaults = projectManagerEventSetupDefaults(input.organizerId, organizer, defaultsSnap.data(),
    eventSetupDefaultsDependencies(db));
  const event = readRecordIfAny(eventSnap, validateEventDocument);
  const none = (reason: string): Plan => ({draft: null, problems: [explained(reason)],
    run: {view: null, problems: [], save: null}, runParams: null, revision: null, city: null,
    basicsChange: false, details: {}, preferencesHash: defaults.preferencesHash,
    hash: commandPreviewHash(COMMAND_ID, uid, input, {reason})});
  if (input.eventId) {
    if (!event || event.organizerId !== input.organizerId) return none("event_not_found");
    if (event.publicationState !== "private" || event.firstPublishedAt !== undefined) return none("event_published");
    if (event.status !== "active") return none("event_cancelled");
    if (!Number.isSafeInteger(event.setupRevision)) return none("event_not_a_draft");
  } else if (!input.name || !input.localDate || !input.localStartTime) {
    return none("name_and_time_needed");
  }

  const market = event ? marketForIdOrAlias(event.eventMarketId) :
    marketForIdOrAlias(organizer.locationMarketId ?? organizer.location);
  if (!market?.eventCreatable) return none("city_unavailable");
  const before = event ? storedDraft(event) : null;
  const name = input.name ?? before!.name;
  const localDate = input.localDate ?? before!.localDate;
  const localStartTime = input.localStartTime ?? before!.localStartTime;
  const timezone = input.timezone ?? before?.timezone ?? defaults.timezone ?? market.timeZone;
  // Refuses a time that doesn't exist, or a timezone nobody knows.
  const startMillis = localStartMillis(localDate, localStartTime, timezone);
  const basicsChange = before === null || name !== before.name || localDate !== before.localDate ||
    localStartTime !== before.localStartTime || timezone !== before.timezone;
  if (before && event && basicsChange) {
    // The save makes the same check; asking now says so before anyone agrees.
    await assertPrivateEventBasicsEditable({tx, db, eventId: input.eventId!,
      event: event as unknown as Record<string, unknown>});
  }

  const details: Details = {};
  if (input.durationMinutes !== undefined && input.durationMinutes !== before?.durationMinutes) {
    details.durationMinutes = {mode: "set", value: input.durationMinutes};
  }
  if (input.description !== undefined && input.description !== (before?.description ?? "")) {
    details.description = input.description;
  }
  if (input.activity !== undefined && input.activity !== before?.activity) {
    details.eventFormat = {mode: "set", value: {version: 1, activityKind: input.activity,
      ...ACTIVITY_FORMATS[input.activity]} as never};
  }
  const moves = DISTANCE_ACTIVITIES.has(input.activity ?? before?.activity ?? "");
  if (input.distanceKm !== undefined && input.distanceKm !== before?.distanceKm) details.distanceKm = input.distanceKm;
  if (input.pace !== undefined && input.pace !== before?.pace) details.pace = input.pace;
  const venueChange = input.venueName !== undefined && input.venueName !== before?.venueName;
  if (venueChange) details.venue = {mode: "set", value: {name: input.venueName!}};

  const reasons: string[] = [];
  if (basicsChange && startMillis <= deps.now().getTime()) reasons.push("start_in_past");
  if (!moves && (input.distanceKm !== undefined || input.pace !== undefined)) reasons.push("distance_not_used");
  const currency = currencyFor({currency: event?.currency, marketId: market.marketId});
  const capacity = input.capacity ?? before?.capacity ?? null;
  const priceMinor = input.priceMinor ?? before?.price?.amountMinor ?? null;
  let cancellationPolicy = before?.cancellationPolicy ?? null;
  if (input.capacity !== undefined || input.priceMinor !== undefined || input.cancellationPolicy !== undefined) {
    const kept = cancellationPolicy === "notApplicable" ? null : cancellationPolicy;
    cancellationPolicy = priceMinor === 0 ? "notApplicable" :
      input.cancellationPolicy ?? kept ?? defaults.preferences.refundPolicy ?? null;
    if (capacity === null) reasons.push("capacity_needed");
    if (priceMinor === null) reasons.push("price_needed");
    if (priceMinor !== null && !cancellationPolicy) reasons.push("cancellation_policy_needed");
    const changed = capacity !== before?.capacity || priceMinor !== before?.price?.amountMinor ||
      cancellationPolicy !== before?.cancellationPolicy;
    if (priceMinor !== null) {
      // Refused here, before apply makes the event it would price.
      assertCanSetEventPrice({organizer, actorUid: uid, next: {basePriceInPaise: priceMinor},
        current: event ? {basePriceInPaise: event.priceInPaise ?? 0} : null,
        usualPriceMinor: defaults.preferences.startingPriceMinor});
    }
    if (changed && capacity !== null && priceMinor !== null && cancellationPolicy) {
      details.admissionTerms = {capacityLimit: capacity, priceInPaise: priceMinor, currency,
        cancellationPolicyId: cancellationPolicy};
    }
  }
  const draft: Draft = {name, localDate, localStartTime, timezone,
    durationMinutes: input.durationMinutes ?? before?.durationMinutes ?? null,
    activity: input.activity ?? before?.activity ?? null,
    description: (input.description ?? before?.description) || null,
    venueName: input.venueName ?? before?.venueName ?? null,
    placeChosen: venueChange ? false : before?.placeChosen ?? false,
    capacity, price: priceMinor === null ? null : {amountMinor: priceMinor, currency}, cancellationPolicy,
    distanceKm: moves ? input.distanceKm ?? before?.distanceKm ?? null : null,
    pace: moves ? input.pace ?? before?.pace ?? null : null};
  const revision = event?.setupRevision ?? null;
  const activityChanged = details.eventFormat !== undefined;
  const runParams: Plan["runParams"] = {input, draft, organizer, organizerId: input.organizerId, startMillis,
    activityChanged, shapeChanged: activityChanged || draft.durationMinutes !== before?.durationMinutes ||
      draft.capacity !== before?.capacity,
    format: input.activity && (activityChanged || !event) ? {version: 1, activityKind: input.activity,
      ...ACTIVITY_FORMATS[input.activity]} as EventFormatSnapshot : event?.eventFormat,
    messagesOn: deps.messagesOn(), serverTimestamp: deps.serverTimestamp,
    timestampFromMillis: deps.timestampFromMillis};
  // A new event has no id yet. Nothing shown or hashed depends on it.
  const run = planRun({...runParams, saved, eventId: input.eventId ?? "new",
    formId: planFormId(input.organizerId, input.eventId ?? "new")});
  if (before && !basicsChange && Object.keys(details).length === 0 && reasons.length === 0 &&
    run.problems.length === 0 &&
      !run.save) reasons.push("nothing_to_change");
  const problems = [...reasons.map(explained),
    ...run.problems.filter(({reason}) => !reasons.includes(reason))].slice(0, 20);
  return {draft, problems, run, runParams, revision, city: {cityId: market.cityId, marketId: market.marketId},
    basicsChange, details,
    preferencesHash: defaults.preferencesHash, hash: commandPreviewHash(COMMAND_ID, uid, input,
      {draft, revision, plan: run.view, problems, preferencesHash: defaults.preferencesHash})};
}

/** A stored draft in this command's own words. */
function storedDraft(event: EventDocument): Draft {
  const moves = DISTANCE_ACTIVITIES.has(event.eventFormat?.activityKind ?? "");
  const terms = isEventPolicyTerms(event);
  const duration = event.endTime && event.startTime ?
    Math.round((event.endTime.toMillis() - event.startTime.toMillis()) / MINUTE_MS) : null;
  return {name: event.name ?? "", localDate: event.eventLocalDate ?? "",
    localStartTime: event.eventLocalStartTime ?? "",
    timezone: event.eventTimezone ?? "", durationMinutes: duration,
    activity: event.eventFormat?.activityKind ?? null, description: event.description || null,
    venueName: event.meetingLocation?.name ?? event.meetingPoint ?? null, placeChosen: Boolean(event.meetingLocation),
    capacity: terms ? event.capacityLimit ?? null : null,
    price: terms ? {amountMinor: event.priceInPaise!, currency: currencyFor({currency: event.currency,
      marketId: event.eventMarketId})} : null,
    cancellationPolicy: terms ? eventPolicyFromEvent(event).cancellation.policyId as Draft["cancellationPolicy"] : null,
    // Setup stores 0 km at an easy pace for activities that cover no distance.
    distanceKm: moves ? event.distanceKm ?? null : null, pace: moves ? event.pace ?? null : null};
}

/** Trimmed text, so a retry with stray spaces matches. */
function normalizedInput(input: Input): Input {
  const next: Record<string, unknown> = {...input};
  for (const key of ["name", "venueName", "description", "timezone"] as const) {
    const value = input[key];
    if (value !== undefined) next[key] = value.trim();
  }
  if (next.name === "") delete next.name;
  if (next.venueName === "") delete next.venueName;
  return withStartingValues(next as unknown as Input);
}

const ASKS: Readonly<Record<string, string>> = {
  name_and_time_needed: "A new event needs a name, a date and a start time.",
  capacity_needed: "Say how many guests can come.",
  price_needed: "Say what one place costs, or that it's free.",
  cancellation_policy_needed: "Choose a refund policy for a paid event: flexible, standard or strict.",
};
const REFUSALS: Readonly<Record<string, string>> = {
  event_not_found: "That event isn't one of this organizer's events.",
  event_published: "This event has been published, so it's changed in the Host app.",
  event_cancelled: "This event is canceled.",
  event_not_a_draft: "This event can't be changed here. Open it in the Host app.",
  city_unavailable: "The organizer's city isn't open for events yet.",
  start_in_past: "That start time has passed. Choose a later one.",
  distance_not_used: "Distance and pace are only for runs, walks and rides. Leave them out, or change the activity.",
  nothing_to_change: "The draft already says this.",
};

const explained = (reason: string): PlanProblem => ({reason, fixes: [],
  message: ASKS[reason] ?? REFUSALS[reason] ?? "Check the event and try again."});

function planStatus({problems}: Plan): Response["status"] {
  if (problems.length === 0) return "previewed";
  return problems.every(({reason}) => reason in ASKS || RUN_ASKS.has(reason)) ? "needs_input" : "refused";
}

function respond(input: Input, status: Response["status"], plan: Plan,
  saved?: {eventId: string; missing: string[]; receiptId: string}): Response {
  const eventId = saved?.eventId ?? input.eventId ?? null;
  const {save} = plan.run;
  return {
    commandId: COMMAND_ID, status, previewHash: plan.hash,
    summary: summaryFor(input, status, plan, saved?.missing ?? null),
    effects: saved && plan.draft ? [{kind: "draft_event", ref: `events/${saved.eventId}`,
      label: `Private draft: ${plan.draft.name}`.slice(0, 200)},
    ...(save?.form ? [{kind: "draft_form", ref: `organizerForms/${planFormId(input.organizerId, saved.eventId)}`,
      label: "Sign-up form, not open yet"}] : []),
    ...(save ? [{kind: "draft_plan", ref: `eventSuccessPlans/${saved.eventId}`,
      label: "How the event runs"}] : [])] : [],
    next: [], receiptId: saved?.receiptId ?? null,
    result: {organizerId: input.organizerId, eventId, draft: plan.draft, plan: plan.run.view,
      missing: saved?.missing ?? null,
      reviewUrl: saved ? eventReviewUrl(saved.eventId) : null,
      reasons: [...new Set(plan.problems.map(({reason}) => reason))], problems: plan.problems},
  };
}

function summaryFor(input: Input, status: Response["status"], plan: Plan,
  missing: string[] | null): Response["summary"] {
  const {draft} = plan;
  if (!draft || plan.problems.length > 0) {
    return {headline: status === "needs_input" ? "This draft needs a little more." : "We can't save this draft.",
      lines: plan.problems.flatMap(({message, fixes}) => [message.slice(0, 300),
        ...(fixes.length > 0 ? [`You could: ${fixes.map(({label}) => label).join(" Or: ")}`.slice(0,
          300)] : [])]).slice(0, 12)};
  }
  if (status !== "previewed") {
    return {headline: `"${draft.name}" is saved as a private draft.`.slice(0, 200), lines: [
      "Nobody outside the team can see or book it.",
      missing?.length ? `Before it can go public it needs ${missingWords(missing)}.` :
        "It has everything it needs to go public.",
      "Someone on the team opens the review page to finish and approve it."]};
  }
  const lines = [...basicsLines(draft), ...runLines(plan.run.view),
    "It stays private until someone on the team approves it."];
  return {headline: `${input.eventId ? "This changes the draft" : "This creates a private draft of"} "${draft.name}".`.slice(0, 200), lines};
}
