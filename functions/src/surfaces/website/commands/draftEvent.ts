import {createHash} from "node:crypto";
import * as admin from "firebase-admin";
import {CallableRequest} from "firebase-functions/v2/https";
import {callable} from "../../../platform/callables/callable";
import {organizerManagers, type SignedInActor, withPhone}
  from "../../../platform/callables/policies";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {currencyFor, currencyMinorUnitExponent, marketForIdOrAlias} from "../../../platform/locations/marketConfig";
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
import type {DraftEventCallablePayload} from "../../../platform/generated/draftEventCallablePayload";
import type {DraftEventCallableResponse} from "../../../platform/generated/draftEventCallableResponse";
import type {
  EventDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {validateDraftEventCallablePayload} from "../../../platform/generated/validators/draftEventInput";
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
import {eventReviewUrl} from "./eventReviewLink";
import {readRecord, readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateEventDocument} from
  "../../../platform/generated/validators/eventDocument";
import {validateOrganizerDocument} from
  "../../../platform/generated/validators/organizerDocument";

// Command event.draft (contracts/commands/catalog.json). A phone-verified
// manager of an organizer describes an event in flat, plain fields; preview
// shows the whole draft as it would be saved, and apply saves it through the
// event setup services the Host app uses: createPrivateEventSetup or
// updatePrivateEventBasics for the name, date and time, then
// updatePrivateEventDetails for the rest. Each keeps its own receipt, so a
// retry never makes a second draft. An edit that stops halfway changed the
// event, so its retry is refused and a new preview shows what is left.
//
// The draft is private. The venue is only a name here: a person picks the
// exact place, checks everything and publishes on the review page
// (/host/events/review/). Published events are changed in the Host app.

export const COMMAND_ID = "event.draft";
const MINUTE_MS = 60 * 1000;

type Response = DraftEventCallableResponse;
type Input = DraftEventCallablePayload["input"];
type Draft = NonNullable<Response["result"]["draft"]>;
type Details = UpdatePrivateEventDetailsCommand["details"];
type Activity = NonNullable<Input["activity"]>;

/**
 * Each activity's format, as the Host app's activity picker saves it
 * (packages/kernel/lib/activity_taxonomy.dart; draftEvent.test.ts compares).
 */
export const ACTIVITY_FORMATS: Readonly<Record<Activity, {interactionModel: string; defaultPlaybookId: string}>> = {
  socialRun: {interactionModel: "pacePods", defaultPlaybookId: "social_run_light"},
  running: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  walking: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  cycling: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  spinClass: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  yoga: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  strengthTraining: {interactionModel: "hostLedProgram", defaultPlaybookId: "host_led_social"},
  pickleball: {interactionModel: "pairedRotations", defaultPlaybookId: "pickleball_rotations"},
  padel: {interactionModel: "pairedRotations", defaultPlaybookId: "pickleball_rotations"},
  tennis: {interactionModel: "pairedRotations", defaultPlaybookId: "pickleball_rotations"},
  badminton: {interactionModel: "pairedRotations", defaultPlaybookId: "pickleball_rotations"},
  pubQuiz: {interactionModel: "teamRotations", defaultPlaybookId: "pub_quiz_team_mixer"},
  dinner: {interactionModel: "seatedTable", defaultPlaybookId: "dinner_table_mixer"},
  barCrawl: {interactionModel: "routeStops", defaultPlaybookId: "bar_crawl_route"},
  singlesMixer: {interactionModel: "freeFormMixer", defaultPlaybookId: "algorithmic_mixer_reveal"},
  openActivity: {interactionModel: "openFormat", defaultPlaybookId: "host_led_social"},
};

/** Runs, walks and rides: the activities with a distance and a pace. */
const DISTANCE_ACTIVITIES: ReadonlySet<string> = new Set(["socialRun", "running", "walking", "cycling"]);

export interface DraftEventDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  timestampFromMillis: (millis: number) => FirebaseFirestore.Timestamp;
  checkRateLimit: typeof defaultCheckRateLimit;
}

const defaultDeps: DraftEventDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  timestampFromMillis: (millis) => admin.firestore.Timestamp.fromMillis(millis),
  checkRateLimit: defaultCheckRateLimit,
};

/** What apply would save, worked out from the input and the stored event. */
interface Plan {
  draft: Draft | null;
  reasons: string[];
  hash: string;
  /** The stored event's revision; null for a new draft. */
  revision: number | null;
  city: {cityId: string; marketId: string} | null;
  basicsChange: boolean;
  details: Details;
  preferencesHash: string;
}

export async function draftEventHandler(request: CallableRequest<unknown>,
  deps: DraftEventDeps = defaultDeps): Promise<Response> {
  const {uid} = requirePhoneVerifiedCaller(request);
  const data = validateCallableWithAjv<DraftEventCallablePayload>(request, validateDraftEventCallablePayload);
  const input = normalizedInput(data.input);
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, "draftEvent", {maxRequests: 60, windowMs: MINUTE_MS});
  if (data.mode === "preview") {
    const plan = await db.runTransaction((tx) => planDraft(tx, db, deps, uid, input), {readOnly: true});
    return respond(input, planStatus(plan), plan);
  }
  return apply(db, deps, uid, data, input);
}

export const draftEvent = callable<DraftEventCallablePayload, SignedInActor, Response>({
  name: "draftEvent",
  // Checked in the transaction that reads the event.
  policy: withPhone(organizerManagers),
  input: validateDraftEventCallablePayload,
  handle: ({request}) => draftEventHandler(request),
});

async function apply(db: FirebaseFirestore.Firestore, deps: DraftEventDeps, uid: string,
  data: DraftEventCallablePayload, input: Input): Promise<Response> {
  const nowMillis = deps.now().getTime();
  const requestHash = commandRequestHash(COMMAND_ID, uid, input, data.confirm ?? null);
  const receipt = {commandId: COMMAND_ID, uid, idempotencyKey: data.idempotencyKey, requestHash, nowMillis};
  const replay = await db.runTransaction((tx) => replayCommand<Response>(tx, db, receipt));
  if (replay) return {...replay.response, status: "replayed"};

  const plan = await db.runTransaction((tx) => planDraft(tx, db, deps, uid, input), {readOnly: true});
  if (!plan.draft || !plan.city || plan.reasons.length > 0) return respond(input, planStatus(plan), plan);
  assertConfirmMatches(COMMAND_ID, data.confirm, plan.hash);
  if (!input.eventId) {
    await deps.checkRateLimit(db, uid, "draftEventCreate", {maxRequests: 10, windowMs: MINUTE_MS});
  }

  const {draft} = plan;
  const organizerId = input.organizerId;
  const service: ProgressiveSetupDependencies = {db, timestampFromMillis: deps.timestampFromMillis,
    serverTimestamp: deps.serverTimestamp, assertBasicsEditable: assertPrivateEventBasicsEditable};
  const requestId = (step: string) => `draft${step}-${createHash("sha256")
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
    await updatePrivateEventDetails({actorUid: uid, deps: service, command: {organizerId, eventId: saved.eventId,
      requestId: requestId("details"), expectedSetupRevision: saved.setupRevision,
      reviewedDefaultsHash: plan.preferencesHash, details: plan.details}});
  }

  return db.runTransaction(async (tx) => {
    const again = await replayCommand<Response>(tx, db, receipt);
    if (again) return {...again.response, status: "replayed"};
    const [eventSnap, organizerSnap] = await Promise.all([
      tx.get(db.collection("events").doc(saved.eventId)), tx.get(db.collection("organizers").doc(organizerId))]);
    const {missing} = eventPublicationReadiness({event: readRecord(eventSnap,
      validateEventDocument),
    organizer: readRecord(organizerSnap,
      validateOrganizerDocument), nowMillis, timestampFromMillis: deps.timestampFromMillis});
    const applied = respond(input, "applied", plan, {eventId: saved.eventId, missing,
      receiptId: commandReceiptDocumentId(db, COMMAND_ID, uid, data.idempotencyKey)});
    recordCommand(tx, db, {...receipt, response: applied});
    return applied;
  });
}

/** Reads the organizer and, for a change, the event; writes nothing. */
async function planDraft(tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore, deps: DraftEventDeps,
  uid: string, input: Input): Promise<Plan> {
  const [organizerSnap, deletedSnap, defaultsSnap, eventSnap] = await Promise.all([
    tx.get(db.collection("organizers").doc(input.organizerId)),
    tx.get(db.collection("deletedUsers").doc(uid)),
    tx.get(db.collection("organizerEventSetupDefaults").doc(input.organizerId)),
    input.eventId ? tx.get(db.collection("events").doc(input.eventId)) : Promise.resolve(null),
  ]);
  const organizer = authorizeSetupManager(organizerSnap, deletedSnap, uid);
  const defaults = projectManagerEventSetupDefaults(input.organizerId, organizer, defaultsSnap.data(),
    eventSetupDefaultsDependencies(db));
  const event = readRecordIfAny(eventSnap,
    validateEventDocument);
  const none = (reason: string): Plan => ({draft: null, reasons: [reason], revision: null, city: null,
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
  if (before && !basicsChange && Object.keys(details).length === 0 && reasons.length === 0) {
    reasons.push("nothing_to_change");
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
  return {draft, reasons, revision, city: {cityId: market.cityId, marketId: market.marketId}, basicsChange, details,
    preferencesHash: defaults.preferencesHash, hash: commandPreviewHash(COMMAND_ID, uid, input,
      {draft, revision, reasons, preferencesHash: defaults.preferencesHash})};
}

/** A stored draft in this command's own words. */
function storedDraft(event: EventDocument): Draft {
  const moves = DISTANCE_ACTIVITIES.has(event.eventFormat?.activityKind ?? "");
  const terms = isEventPolicyTerms(event);
  const duration = event.endTime && event.startTime ?
    Math.round((event.endTime.toMillis() - event.startTime.toMillis()) / MINUTE_MS) : null;
  return {name: event.name ?? "", localDate: event.eventLocalDate ?? "", localStartTime: event.eventLocalStartTime ?? "",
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
  return next as unknown as Input;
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

function planStatus(plan: Plan): Response["status"] {
  if (plan.reasons.length === 0) return "previewed";
  return plan.reasons.every((reason) => reason in ASKS) ? "needs_input" : "refused";
}

const MISSING: Readonly<Record<string, string>> = {
  futureActive: "a start time that hasn't passed", organizerVisibility: "a public organizer page",
  duration: "how long it lasts", venue: "the exact place", format: "the activity",
  admissionTerms: "the price and how many guests can come", distancePace: "the distance and pace",
  contract: "a check of its details",
};

function respond(input: Input, status: Response["status"], plan: Plan,
  saved?: {eventId: string; missing: string[]; receiptId: string}): Response {
  const eventId = saved?.eventId ?? input.eventId ?? null;
  return {
    commandId: COMMAND_ID, status, previewHash: plan.hash,
    summary: summaryFor(input, status, plan, saved?.missing ?? null),
    effects: saved && plan.draft ? [{kind: "draft_event", ref: `events/${saved.eventId}`,
      label: `Private draft: ${plan.draft.name}`.slice(0, 200)}] : [],
    next: [], receiptId: saved?.receiptId ?? null,
    result: {organizerId: input.organizerId, eventId, draft: plan.draft, missing: saved?.missing ?? null,
      reviewUrl: saved ? eventReviewUrl(saved.eventId) : null, reasons: plan.reasons},
  };
}

function summaryFor(input: Input, status: Response["status"], plan: Plan, missing: string[] | null): Response["summary"] {
  const {draft} = plan;
  if (!draft || plan.reasons.length > 0) {
    return {headline: status === "needs_input" ? "This draft needs a little more." : "We can't save this draft.",
      lines: plan.reasons.map((reason) => ASKS[reason] ?? REFUSALS[reason] ?? "Check the event and try again.")};
  }
  if (status !== "previewed") {
    return {headline: `"${draft.name}" is saved as a private draft.`.slice(0, 200), lines: [
      "Nobody outside the team can see or book it.",
      missing?.length ? `Before it can go public it needs ${list(missing.map((id) => MISSING[id] ?? "a check of its details"))}.` :
        "It has everything it needs to go public.",
      "Someone on the team opens the review page to finish and publish it."]};
  }
  const lines = [`${draft.localDate} at ${draft.localStartTime} (${draft.timezone})` +
    (draft.durationMinutes ? `, for ${draft.durationMinutes} minutes.` : ".")];
  if (draft.venueName) {
    lines.push(`At ${draft.venueName}.${draft.placeChosen ? "" : " Someone on the team picks the exact place on the review page."}`);
  }
  if (draft.price) {
    const price = draft.price.amountMinor === 0 ? "Free" : `${money(draft.price)} each, ${draft.cancellationPolicy} refunds`;
    lines.push(`${price}, up to ${draft.capacity} guests.`);
  }
  if (draft.description) lines.push(draft.description.length > 200 ? `${draft.description.slice(0, 199)}…` : draft.description);
  lines.push("It stays private until someone on the team publishes it.");
  return {headline: `${input.eventId ? "This changes the draft" : "This creates a private draft of"} "${draft.name}".`.slice(0, 200), lines};
}

function list(items: string[]): string {
  return new Intl.ListFormat("en", {type: "conjunction"}).format([...new Set(items)]);
}

function money({amountMinor, currency}: {amountMinor: number; currency: string}): string {
  const digits = currencyMinorUnitExponent(currency) ?? 2;
  return new Intl.NumberFormat("en", {style: "currency", currency, minimumFractionDigits: 0,
    maximumFractionDigits: digits}).format(amountMinor / 10 ** digits);
}
