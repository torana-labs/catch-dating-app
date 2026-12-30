
import {getFirestore, type Firestore} from "firebase-admin/firestore";
import type {Change, FirestoreEvent, QueryDocumentSnapshot} from "firebase-functions/v2/firestore";
import type {NominatedListingOutcome} from "../nominations";
import type {CatchAutoReplyOutcome, CatchAutoReplyRequest} from "./autoReply";
import {nominationLabel, replyCopy} from "./inboundRouter";
import {catchAutoReply, messageNominationsEnabled} from "./inboundRouterRuntime";
import {CATCH_RECEIPTS, readCatchReceipt} from "./whatsappEndpointStops";
import {configuredConsumerScope} from "./whatsappReceiptConsumer";
import {readCopy, readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateSupplyIntakeRequestsDocument} from
  "../../../platform/generated/validators/supplyIntakeRequestsDocument";

// When a listing nominated by message finishes building, publish it if a
// registered associate sent it and it is complete (autoPublish.ts). A
// WhatsApp nominator then hears back in the same thread: live with its link,
// or waiting for a check. Instagram allows no message after 24 hours, so an
// Instagram nominator heard at the start and gets nothing more. Each organizer in a message gets its own message; a
// redelivered update never publishes or sends twice.

export interface NominatedRequestState {
  status?: unknown;
  approval?: unknown;
  request?: {kind?: unknown; market?: unknown; origin?: {kind?: unknown; id?: unknown} | null;
    submittedBy?: {role?: unknown; uid?: unknown} | null; seed?: {urls?: unknown}};
  result?: {eventCount?: unknown} | null;
}

/** Publishes a finished nomination when supply finds nothing left to check. */
export type PublishNominatedListing = (requestId: string,
  state: NominatedRequestState) => Promise<NominatedListingOutcome>;

export async function replyWhenListingReady(deps: {
  db: Firestore;
  reply: (request: CatchAutoReplyRequest) => Promise<CatchAutoReplyOutcome>;
  publish: PublishNominatedListing;
}, requestId: string, before: NominatedRequestState | undefined, after: NominatedRequestState | undefined):
  Promise<CatchAutoReplyOutcome | "not_applicable"> {
  const origin = after?.request?.origin;
  if (after?.status !== "completed" || before?.status === "completed" ||
      origin?.kind !== "message_nomination" || typeof origin.id !== "string") return "not_applicable";
  const stored = await deps.db.collection(CATCH_RECEIPTS).doc(origin.id).get();
  const published = await deps.publish(requestId, after);
  // Receipts expire after 30 days; by then the reply window is long closed.
  if (!stored.exists) return "not_applicable";
  const receipt = readCatchReceipt(stored.data());
  const urls = Array.isArray(after.request?.seed?.urls) ?
    after.request.seed.urls.filter((url): url is string => typeof url === "string") : [];
  const eventCount = typeof after.result?.eventCount === "number" ? after.result.eventCount : 0;
  const label = urls.length > 0 ? nominationLabel(urls) : "Your nomination";
  return deps.reply({kind: "listing_ready", discriminator: requestId, sourceEventId: receipt.eventId,
    participantId: receipt.participantId, inboundAtMillis: Number(receipt.providerTimestampSeconds) * 1000,
    body: published.outcome === "published" ? replyCopy.listingLive(label, eventCount, published.canonicalPath) :
      replyCopy.listingReady(label, eventCount)});
}

export async function answerFinishedNomination(
  event: FirestoreEvent<Change<QueryDocumentSnapshot> | undefined, {requestId: string}>,
  publish: PublishNominatedListing): Promise<void> {
  const scope = configuredConsumerScope();
  if (!scope || !messageNominationsEnabled.value() || !event.data) return;
  const db = getFirestore();
  await replyWhenListingReady({db, reply: catchAutoReply(db, scope),
    publish}, event.params.requestId,
  (readCopy(event.data.before,
      validateSupplyIntakeRequestsDocument) ?? undefined), readRecordIfAny(event.data.after,
      validateSupplyIntakeRequestsDocument));
}
