import * as admin from "firebase-admin";
import type {Firestore} from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import {HttpsError} from "firebase-functions/v2/https";
import {CATCH_TEMPLATES} from "../catchMessaging/catchTemplates";
import type {HandoffBlocker} from "../../forms/organizerEventOfferHandoff/message";
import {eventOfferId, OfferDomainError} from
  "../../forms/organizerEventOffers/eventOfferDomain";
import {FirestoreEventOfferRepository} from
  "../../forms/organizerEventOffers/eventOfferFirestoreRepository";
import {prepareEventOfferHandoff} from
  "../../forms/organizerEventOffers/eventOfferService";
import {callable, type CallableSpec} from
  "../../../platform/callables/callable";
import {eventManagers, type SignedInActor}
  from "../../../platform/callables/policies";
import type {SendEventOfferPaymentRequestCallablePayload} from
  "../../../platform/generated/sendEventOfferPaymentRequestCallablePayload";
import type {SendEventOfferPaymentRequestCallableResponse} from
  "../../../platform/generated/sendEventOfferPaymentRequestCallableResponse";
import {validateSendEventOfferPaymentRequestCallablePayload} from
  "../../../platform/generated/validators/sendEventOfferPaymentRequestInput";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {type BridgeConfig, bridgeConfig, lanesFor} from
  "../transactional/config";
import {prepareTransactionalMessages, transactionalMessageIds} from
  "../transactional/enqueue";
import {loadAccountContact} from "../transactional/channels";
import {type Context, type Lane, messages} from "../transactional/model";
import type {LoadAccountContact, RenderedMessage} from
  "../transactional/registry";
import {TransactionalMessageWorker} from "../transactional/worker";
import {paymentRequestMessage, paymentRequestSubject} from
  "./paymentRequestMessage";

type Payload = SendEventOfferPaymentRequestCallablePayload;
type Response = SendEventOfferPaymentRequestCallableResponse;
type LaneStatus = Response["lanes"][number]["status"];

export interface PaymentRequestDeps {
  firestore: () => Firestore;
  checkRateLimit: typeof checkRateLimit;
  config: () => BridgeConfig;
  account: LoadAccountContact;
  /** Sends queued messages now; the sweep sends what this misses. */
  deliver: (db: Firestore, messageIds: string[]) => Promise<void>;
  now: () => number;
}

const defaultDeps: PaymentRequestDeps = {
  firestore: () => admin.firestore(),
  checkRateLimit,
  config: bridgeConfig,
  account: loadAccountContact,
  deliver: async (db, messageIds) => {
    const worker = new TransactionalMessageWorker(db);
    await Promise.all(messageIds.map((id) => worker.process(id)));
  },
  now: Date.now,
};

/**
 * What stops only the host's own WhatsApp share: the guest's WhatsApp
 * number and choices, which this message settles per lane, and the wording
 * the host wrote for that share.
 */
const shareOnlyBlockers: ReadonlySet<HandoffBlocker> = new Set([
  "phoneMissing", "phoneInvalid", "contactOptedOut", "permissionUnavailable",
  "templateInvalid"]);

/**
 * Checks what the host's own share checks: a current manager, the reviewed
 * offer, an approved source, an open event and unchanged payment terms.
 * @param {Firestore} db Firestore.
 * @param {string} uid The caller.
 * @param {Payload} data The reviewed offer.
 * @param {number} now The current time.
 */
async function requireShareableOffer(db: Firestore, uid: string,
  data: Payload, now: number): Promise<void> {
  try {
    const handoff = await prepareEventOfferHandoff({...data, actor: {uid},
      repository: new FirestoreEventOfferRepository(db, () => now)});
    if (handoff.kind === "prepared") return;
    const blockers = handoff.blockers.filter((blocker) =>
      !shareOnlyBlockers.has(blocker));
    if (blockers.length > 0) {
      throw new HttpsError("failed-precondition",
        "This offer can’t be sent from here. Share its link yourself.",
        {reason: "offer_request_blocked", blockers});
    }
  } catch (error) {
    if (!(error instanceof OfferDomainError)) throw error;
    const codes = {invalid: "invalid-argument", denied: "permission-denied",
      conflict: "failed-precondition"} as const;
    throw new HttpsError(codes[error.code], error.message,
      error.code === "conflict" ? {reason: "offer_review_required"} :
        undefined);
  }
}

/**
 * The words the guest would get: the email's when that lane is on, since it
 * is the fuller of the two, else the WhatsApp message's.
 * @param {RenderedMessage} content What each lane would send.
 * @param {Lane[]} enabled The lanes switched on.
 * @return {string|null} The words, or null when no such lane carries them.
 */
function previewText(content: RenderedMessage, enabled: Lane[]):
  string | null {
  if (content.email && enabled.includes("email")) return content.email.text;
  const {whatsapp} = content;
  return whatsapp && enabled.includes("whatsapp") ?
    CATCH_TEMPLATES[whatsapp.template].text(whatsapp.variables) : null;
}

/**
 * Queues an offer's payment request once per lane, then sends it. Asking
 * again for the same offer sends nothing more; a reissued offer is a new
 * request. Each lane says what happened, so the host knows whether to share
 * it themselves. A preview answers the same and queues nothing.
 */
export const sendEventOfferPaymentRequestSpec = (
  deps: PaymentRequestDeps = defaultDeps,
): CallableSpec<Payload, SignedInActor, Response> => ({
  name: "sendEventOfferPaymentRequest",
  policy: eventManagers,
  input: validateSendEventOfferPaymentRequestCallablePayload,
  handle: async ({data, actor}) => {
    const db = deps.firestore();
    // Opening an offer previews it, so previews never use up the sends.
    const previewOnly = data.previewOnly === true;
    await deps.checkRateLimit(db, actor.uid, previewOnly ?
      "previewEventOfferPaymentRequest" : "sendEventOfferPaymentRequest",
    {maxRequests: previewOnly ? 60 : 30, windowMs: 60 * 1000});
    const now = deps.now();
    await requireShareableOffer(db, actor.uid, data, now);
    const enabled = lanesFor(deps.config(), "paymentRequest");
    const offerId = eventOfferId(data);
    const {lanes, queued, message} = await db.runTransaction(async (tx) => {
      const contact = (await tx.get(db.collection("organizerContacts")
        .doc(data.contactId))).data();
      const context: Context = {mode: "live", messageType: "paymentRequest",
        subjectId: paymentRequestSubject({offerId,
          generation: data.expectedGeneration}),
        uid: contact?.linkedUid ?? null};
      const resolved = await paymentRequestMessage.resolve({db, tx, context,
        now, account: deps.account});
      if (resolved.kind === "stop") {
        throw new HttpsError("failed-precondition",
          "This offer can’t be sent from here. Share its link yourself.",
          {reason: "offer_request_blocked", blockers: [resolved.reason]});
      }
      const {content, recipient} = resolved;
      const known = await Promise.all(paymentRequestMessage.lanes.map(
        async (lane): Promise<{lane: Lane; status: LaneStatus}> => {
          const [id] = transactionalMessageIds(context, [lane], now);
          const address = lane === "email" ? recipient.email :
            recipient.phoneE164;
          const status = (await tx.get(db.collection(messages).doc(id)))
            .exists ? "alreadyRequested" :
            !content[lane] ? "notSupported" :
              !enabled.includes(lane) ? "off" :
                !address ? "unreachable" :
                  previewOnly ? "ready" : "queued";
          return {lane, status};
        }));
      if (previewOnly) {
        return {lanes: known, queued: [],
          message: previewText(content, enabled)};
      }
      const fresh = known.filter(({status}) => status === "queued")
        .map(({lane}) => lane);
      const prepared = await prepareTransactionalMessages(db, tx,
        {context, lanes: fresh, createdAt: now, now});
      prepared.commit();
      return {lanes: known, queued: prepared.messageIds,
        message: undefined};
    });
    if (message !== undefined) return {offerId, lanes, message};
    try {
      await deps.deliver(db, queued);
    } catch {
      // Queued is enough: the transactional sweep sends what is due.
      logger.warn("Payment request left to the sweep",
        {count: queued.length});
    }
    return {offerId, lanes};
  },
});

export const sendEventOfferPaymentRequest =
  callable(sendEventOfferPaymentRequestSpec());
