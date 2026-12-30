import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import * as admin from "firebase-admin";
import type {ChangeEventCrawlStopCallablePayload} from
  "../../../platform/generated/changeEventCrawlStopCallablePayload";
import type {ChangeEventCrawlStopCallableResponse} from
  "../../../platform/generated/changeEventCrawlStopCallableResponse";
import {validateChangeEventCrawlStopCallablePayload} from
  "../../../platform/generated/validators/changeEventCrawlStopInput";
import {validateChangeEventCrawlStopCallableResponse} from
  "../../../platform/generated/validators/changeEventCrawlStopOutput";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit as defaultCheckRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {sendEventBroadcastHandler} from "../../events/sendEventBroadcast";
import {requireEventManager} from "./liveControl";
import {nextRevision} from "./liveRevision";
import {
  liveCommandReceiptRef,
  liveCommandRequestHash,
  matchingLiveCommandReceipt,
  writeLiveCommandReceipt,
} from "./liveCommandReceipts";
import {eventManagers} from "../../../platform/callables/policies";
import {callableWithLimits} from "../../../platform/callables/callable";
import {readRecord} from
  "../../../platform/records/checkedReads";
import {validateEventSuccessPlanDocument} from
  "../../../platform/generated/validators/eventSuccessPlanDocument";

/**
 * The crawl move's single command: change one stop of tonight's route and
 * tell everyone booked, under one requestId. The change is recorded on the
 * plan as `crawlStopChanges` (keyed by itinerary item id, the published
 * itinerary untouched) with a replay receipt; the message is one event
 * broadcast whose own request id derives from this one, so a retry replays
 * both. The event-assistance runtime config holds late-join automation,
 * not the route, so it is not involved.
 */

type Broadcast = (
  request: CallableRequest<unknown>
) => Promise<{recipientCount: number}>;

interface CrawlStopDeps {
  firestore: () => FirebaseFirestore.Firestore;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  timestampFromMillis: (millis: number) => FirebaseFirestore.Timestamp;
  nowMillis: () => number;
  checkRateLimit?: typeof defaultCheckRateLimit;
  broadcast: Broadcast;
}

const defaultDeps: CrawlStopDeps = {
  firestore: () => admin.firestore(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
  timestampFromMillis: (millis) => admin.firestore.Timestamp.fromMillis(millis),
  nowMillis: () => Date.now(),
  checkRateLimit: defaultCheckRateLimit,
  broadcast: (request) => sendEventBroadcastHandler(request),
};

interface CrawlStopChange {
  stopId: string;
  title: string;
  address: string | null;
  changedAtMs: number;
}

/** The broadcast's request id for one crawl change. */
export function crawlBroadcastRequestId(requestId: string): string {
  return `${requestId}-crawl`;
}

/** The plan's stop changes after [change], one entry per stop. */
export function withCrawlStopChange(
  current: CrawlStopChange[],
  change: CrawlStopChange
): CrawlStopChange[] {
  return [
    ...current.filter((existing) => existing.stopId !== change.stopId),
    change,
  ];
}

/** Handles one revision-fenced, replay-safe crawl stop change. */
export async function changeEventCrawlStopHandler(
  request: CallableRequest<unknown>,
  deps: CrawlStopDeps = defaultDeps
): Promise<ChangeEventCrawlStopCallableResponse> {
  const uid = requireAuth(request);
  const payload =
    validateCallableWithAjv<ChangeEventCrawlStopCallablePayload>(
      request,
      validateChangeEventCrawlStopCallablePayload
    );
  const db = deps.firestore();
  await deps.checkRateLimit?.(db, uid, "changeEventCrawlStop", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  const event = await requireEventManager(db, payload.eventId, uid);
  const stops = Array.isArray(event.itinerary) ? event.itinerary : [];
  if (!stops.some((stop) => stop.id === payload.stopId)) {
    throw new HttpsError("not-found", "That stop is not on tonight's route.");
  }
  const planRef = db.collection("eventSuccessPlans").doc(payload.eventId);
  const receiptRef = liveCommandReceiptRef(db, "changeEventCrawlStop", uid,
    payload.eventId, payload.requestId);
  const command: Record<string, unknown> = {...payload};
  delete command.requestId;
  const requestHash = liveCommandRequestHash("changeEventCrawlStop", command);
  const broadcastRequestId = payload.message === null ? undefined :
    crawlBroadcastRequestId(payload.requestId);

  const applied = await db.runTransaction(async (transaction) => {
    const [planSnap, receiptSnap] = await Promise.all([
      transaction.get(planRef),
      transaction.get(receiptRef),
    ]);
    const now = deps.nowMillis();
    const receipt = matchingLiveCommandReceipt(receiptSnap.data(), {
      command: "changeEventCrawlStop", requestHash, nowMillis: now,
    });
    if (receipt) return {revision: receipt.appliedRevision, replayed: true};
    if (!planSnap.exists) {
      throw new HttpsError("failed-precondition",
        "Event-success setup has not been saved.");
    }
    const plan = readRecord(planSnap, validateEventSuccessPlanDocument);
    if (plan.status === "complete") {
      throw new HttpsError("failed-precondition",
        "The night is already over.");
    }
    const revision = Number.isInteger(plan.liveControlRevision) &&
      (plan.liveControlRevision as number) >= 0 ?
      plan.liveControlRevision as number : 0;
    if (revision !== payload.expectedLiveControlRevision) {
      throw new HttpsError("aborted",
        "The night changed on another device. Refresh and retry.",
        {reason: "staleLiveControlRevision"});
    }
    const appliedRevision = nextRevision(revision);
    const current = Array.isArray(plan.crawlStopChanges) ?
      plan.crawlStopChanges as CrawlStopChange[] : [];
    transaction.update(planRef, {
      crawlStopChanges: withCrawlStopChange(current, {
        stopId: payload.stopId,
        title: payload.stop.title.trim(),
        address: payload.stop.address?.trim() || null,
        changedAtMs: now,
      }),
      liveControlRevision: appliedRevision,
      updatedAt: deps.serverTimestamp(),
    });
    writeLiveCommandReceipt(transaction, receiptRef, {
      command: "changeEventCrawlStop", requestHash, appliedRevision,
      result: broadcastRequestId ? {broadcastRequestId} : undefined,
      nowMillis: now,
    });
    return {revision: appliedRevision, replayed: false};
  });

  // The broadcast is idempotent on its own request id, so a replay of
  // this command replays (or finishes) the same message.
  const sent = payload.message === null ? null : await deps.broadcast({
    ...request,
    data: {requestId: broadcastRequestId, eventId: payload.eventId,
      audience: "booked", body: payload.message},
  } as CallableRequest<unknown>);
  const response = {
    eventId: payload.eventId,
    liveControlRevision: applied.revision,
    replayed: applied.replayed,
    recipientCount: sent?.recipientCount ?? null,
  };
  if (!validateChangeEventCrawlStopCallableResponse(response)) {
    throw new HttpsError("internal", "Crawl stop response is invalid.");
  }
  return response;
}

export const changeEventCrawlStop = callableWithLimits(
  {
    concurrency: 2,
    maxInstances: 5,
    timeoutSeconds: 120,
  },
  {
    name: "changeEventCrawlStop",
    policy: eventManagers,
    input: validateChangeEventCrawlStopCallablePayload,
    handler: (request) => changeEventCrawlStopHandler(request),
  },
);
