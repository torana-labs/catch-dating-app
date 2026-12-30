/* eslint-disable max-len */
import assert from "node:assert/strict";
import {FieldValue, Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {configureEventRegistration} from "../../../domain/bookings/publicRegistration/configure";
import {setEventPublicationHandler} from "../../../domain/events/progressiveSetup/callables";
import {assertPrivateEventBasicsEditable} from "../../../domain/events/progressiveSetup/commitments";
import {publishOrganizerFormHandler} from "../../../domain/forms/organizerForms";
import {prepareNewEventSuccessPlan} from "../../../domain/live/eventSuccessPlan";
import {schemaErrorMessages} from "../../../platform/generated/schemaValidationRuntime";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import {FakeFirestore, type FakeData} from "../../../platform/testing/fakeFirestore";
import {approveEventPlanHandler, type ApproveEventPlanDeps} from "./approveEventPlan";
import {publicationDependencies} from "./eventPublication";
import {planEventHandler} from "./planEvent";

// One organizer on the in-memory Firestore, with event.plan and
// event.approve-plan running through the real setup, form, publishing and
// booking services.

export const UID = "member-uid";
export const NOW = new Date("2026-12-23T08:00:00.000Z");
const validate = contractValidator("PlanEventCallableResponse");
const validateApproval = contractValidator("ApproveEventPlanCallableResponse");
export const NEW = {name: "Harbor Lane Run", localDate: "2027-01-10", localStartTime: "07:00"};
export const FULL = {...NEW, durationMinutes: 90, activity: "socialRun", description: "An easy 5K by the water.",
  venueName: "Harbor Gate", capacity: 30, priceMinor: 50000, cancellationPolicy: "standard", distanceKm: 5, pace: "easy"};

export function harness(permissions = ["events", "money"]) {
  const db = new FakeFirestore({[`users/${UID}`]: {name: "Asha Rao"}, "organizers/org-one": {name: "Harbor Lane Runners", hostUserId: "owner-uid",
    ownerUserId: "owner-uid", hostUserIds: ["owner-uid", UID], hostPermissions: {[UID]: permissions}, hostProfiles: [], status: "active", archived: false,
    appVisibility: "hidden", location: "in-mh-mumbai", locationCityId: "in-mh-mumbai", locationMarketId: "in-mh-mumbai"}});
  const deps = {firestore: () => db as unknown as FirebaseFirestore.Firestore, now: () => NOW,
    serverTimestamp: () => FieldValue.serverTimestamp(), timestampFromMillis: (millis: number) => Timestamp.fromMillis(millis),
    checkRateLimit: (async () => undefined) as never, messagesOn: () => false};
  const firestore = deps.firestore();
  const formDeps = {firestore: deps.firestore, checkRateLimit: deps.checkRateLimit, publicFormId: () => "unused",
    timestamp: () => Timestamp.fromDate(NOW)};
  const publication = {...publicationDependencies, firestore: deps.firestore, checkRateLimit: deps.checkRateLimit, nowMillis: () => NOW.getTime(),
    service: () => ({db: firestore, timestampFromMillis: deps.timestampFromMillis, serverTimestamp: deps.serverTimestamp,
      assertBasicsEditable: assertPrivateEventBasicsEditable, prepareNewPlan: prepareNewEventSuccessPlan}),
    armDefaultMoments: async () => undefined};
  const approvalDeps: ApproveEventPlanDeps = {...deps, paymentsReady: async () => true,
    publishForm: (request) => publishOrganizerFormHandler(request, formDeps),
    publishEvent: (request) => setEventPublicationHandler(request, publication),
    openBooking: (request) => configureEventRegistration({db: firestore, actorUid: request.auth!.uid, command: request.data as never,
      nowMillis: () => NOW.getTime()}),
    answerRequests: async () => undefined};
  let keys = 0;
  const send = async (mode: "preview" | "apply", input: FakeData, extra: FakeData = {}, uid = UID) => {
    const request = {data: {mode, idempotencyKey: `draft-request-${String(keys += 1).padStart(6, "0")}`, surface: "agent",
      input: {organizerId: "org-one", ...input}, ...extra},
    auth: {uid, token: {phone_number: "+919800000001"}}, rawRequest: {headers: {}}} as unknown as CallableRequest<unknown>;
    const response = await planEventHandler(request, deps);
    assert.equal(validate(response), true, schemaErrorMessages(validate as never).join("; "));
    return response;
  };
  /** Preview, then apply exactly what was previewed. */
  const save = async (input: FakeData) => {
    const preview = await send("preview", input);
    assert.equal(preview.status, "previewed", JSON.stringify(preview.summary));
    const applied = await send("apply", input, {confirm: {commandId: "event.plan", previewHash: preview.previewHash}});
    assert.equal(applied.status, "applied");
    assert.deepEqual(applied.result.draft, preview.result.draft);
    return {preview, applied, eventId: applied.result.eventId as string};
  };
  /** The approval, as the person's own signed-in call unless told otherwise. */
  const approve = async (mode: "preview" | "apply", eventId: string, extra: FakeData = {}, overrides: Partial<ApproveEventPlanDeps> = {}) => {
    const request = {data: {mode, idempotencyKey: `approve-request-${String(keys += 1).padStart(6, "0")}`, surface: "website",
      input: {organizerId: "org-one", eventId}, ...extra},
    auth: {uid: UID, token: {phone_number: "+919800000001"}}, rawRequest: {headers: {}}} as unknown as CallableRequest<unknown>;
    const response = await approveEventPlanHandler(request, {...approvalDeps, ...overrides});
    assert.equal(validateApproval(response), true, schemaErrorMessages(validateApproval as never).join("; "));
    return response;
  };
  const event = (id: string) => db.get(`events/${id}`) as FakeData;
  const events = () => db.children("events").length;
  return {db, deps, send, save, approve, approvalDeps, event, events};
}
