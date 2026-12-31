import {GUEST_PAYMENTS} from "../../payments/guestPayments";
import {assertFollowersFirstAllows} from "../../events/followersFirst";
import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../../platform/callables/validation";
import {validateManagePublicEventCheckoutCallablePayload as validateInput} from
  "../../../platform/generated/validators/managePublicEventCheckoutInput";
import {validateManagePublicEventCheckoutCallableResponse as
validateResult} from
  "../../../platform/generated/validators/managePublicEventCheckoutOutput";
import {validateConfigureEventRegistrationCallablePayload} from
  "../../../platform/generated/validators/configureEventRegistrationInput";
import {validateConfigureEventRegistrationCallableResponse} from
  "../../../platform/generated/validators/configureEventRegistrationOutput";
import type {ManagePublicEventCheckoutCallableResponse as Response} from
  "../../../platform/generated/managePublicEventCheckoutCallableResponse";
import {
  eventAdmissionCollectionReady,
  prepareCollectionRouting,
} from "../../payments/collectionRouting";
import {cancelPaidEventAdmission} from
  "../eventCheckout/eventPaymentCancellation";
import {resolveInviteAttributionToken} from "../../events/inviteLinks";
import {
  assertCurrentPublicGuest,
  readPublicEventSource,
  readRegistrationManager,
} from "./authority";
import {
  publicBookingPlaces,
  publicGuestNames,
  readPublicWaitlistOfferAccess,
} from "./policy";
import {registrationUnavailable} from
  "../../events/publicRegistrationTerms";
import {
  publicPaymentId,
  PUBLIC_PAYMENT_COLLECTION,
  parsePublicPayment,
  publicPaymentLedger,
} from "../../payments/publicEventPayments";
import {publicGuestCheckoutQuote, reservePublicPayment} from
  "./reservation";
import {publicPaymentExecutionFor} from "./runtime";
import {projectPublicPayment} from "./projection";
import {readPublicPaidAdmission} from "./admissionProof";
import {
  classifyRegistrationReceipt,
  configureEventRegistration as configure,
  registrationReceiptRef,
} from "./configure";
import {type AdClientIdentity, adClientIdentity} from
  "../../../platform/contact/adClientIdentity";
import type {ManagePublicEventCheckoutCallablePayload} from
  "../../../platform/generated/managePublicEventCheckoutCallablePayload";
import type {EventDocument, OrganizerDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {eventLocationName, isEventPubliclyAccessible} from
  "../../events/eventPublicationAccess";
import {eventManagers} from "../../../platform/callables/policies";
import {callableWithLimits} from "../../../platform/callables/callable";

/** Clients match `details.reason`, never the message text. */
export const ORGANIZER_PAYMENTS_NOT_READY = "organizerPaymentsNotReady";

/** Paid booking is closed because the organizer's collection account is not
 * ready. Catch never falls back to collecting the payment itself.
 */
export function organizerPaymentsNotReady(): never {
  throw new HttpsError(
    "failed-precondition",
    "Paid booking is unavailable until the organizer connects their " +
      "payment account. You have not been charged.",
    {reason: ORGANIZER_PAYMENTS_NOT_READY},
  );
}

/** A routing refusal means no collection account can take this payment. */
async function routingOrNotReady<T>(prepare: () => Promise<T>): Promise<T> {
  try {
    return await prepare();
  } catch (error) {
    if (error instanceof HttpsError && error.code === "failed-precondition") {
      organizerPaymentsNotReady();
    }
    throw error;
  }
}

/** Where a paid event's sales go; refuses when payments aren't ready. */
export function paidBookingRouting(db: FirebaseFirestore.Firestore,
  organizerId: string, amountMinor: number) {
  return routingOrNotReady(() => prepareCollectionRouting({db, organizerId,
    purpose: "eventAdmission", connectionId: null, amountMinor}));
}

export const publicCheckoutDefaults = {
  db: () => admin.firestore(),
  rateLimit: checkRateLimit,
  now: Date.now,
  guest: assertCurrentPublicGuest,
  source: readPublicEventSource,
  prepareRouting: prepareCollectionRouting,
  collectionReady: eventAdmissionCollectionReady,
  reserve: reservePublicPayment,
  execution: publicPaymentExecutionFor,
  project: projectPublicPayment,
  invite: resolveInviteAttributionToken,
  cancel: cancelPaidEventAdmission,
};

type AdClick = Extract<ManagePublicEventCheckoutCallablePayload,
  {action: "prepare"}>["adContext"];

export type PublicCheckoutDeps = typeof publicCheckoutDefaults & {
  /** Supply: keeps the ad click that led to this checkout. Never throws. */
  adContext: (checkout: {
    db: FirebaseFirestore.Firestore;
    paymentId: string;
    uid: string;
    eventId: string;
    organizerId: string;
    click: AdClick;
    client: AdClientIdentity;
    nowMillis: number;
  }) => Promise<unknown>;
};

export async function managePublicEventCheckoutHandler(
  request: CallableRequest<unknown>,
  deps: PublicCheckoutDeps,
): Promise<Response> {
  const uid = requireAuth(request);
  const phone = request.auth?.token.phone_number;
  if (typeof phone !== "string" || !/^\+[1-9][0-9]{7,14}$/u.test(phone)) {
    throw new HttpsError(
      "unauthenticated",
      "Verify your phone to continue.",
    );
  }
  const data = validateCallableWithAjv(request, validateInput);
  const db = deps.db();
  await deps.rateLimit(db, uid, "managePublicEventCheckout", {
    maxRequests: 30, windowMs: 60 * 1000,
  });
  await db.runTransaction((tx) =>
    deps.guest({db, tx, uid, phoneE164: phone}),
  );
  const result: Response = {
    quote: null,
    payment: null,
    admission: null,
    serverTimeMillis: deps.now(),
  };
  if (data.action === "quote") {
    const quoted = await db.runTransaction(async (tx) => {
      const {event, organizer} = await deps.source({
        db,
        tx,
        eventId: data.eventId,
      });
      // An accepted waitlist offer is admission the host already granted.
      const hasWaitlistOfferAccess = await readPublicWaitlistOfferAccess({
        db, tx, eventId: data.eventId, uid, nowMillis: deps.now()});
      await assertFollowersFirstAllows({db, tx,
        event: event as {organizerId: string}, userId: uid,
        nowMillis: deps.now(), bypass: hasWaitlistOfferAccess});
      return {organizerId: event.organizerId!,
        quote: await publicGuestCheckoutQuote({db, tx,
          eventId: data.eventId, event, organizer, uid,
          nowMillis: deps.now(), placeCount: data.placeCount ?? 1,
          hasWaitlistOfferAccess})};
    });
    // Say so before the guest reviews a price nobody can collect.
    if (!(await deps.collectionReady({db, organizerId: quoted.organizerId,
      nowMillis: deps.now()}))) organizerPaymentsNotReady();
    result.quote = quoted.quote;
  } else if (data.action === "find") {
    const rows = await db
      .collection(GUEST_PAYMENTS)
      .where("purpose", "==", "publicEvent")
      .where("eventId", "==", data.eventId)
      .where("recipientUid", "==", uid)
      .orderBy("createdAt", "desc")
      .limit(1)
      .get();
    if (rows.docs[0]) {
      Object.assign(
        result,
        await deps.project({
          db,
          uid,
          paymentId: rows.docs[0].id,
          nowMillis: deps.now(),
        }),
      );
    }
    await withEventDetails(db, result, data.includeEventDetails === true);
  } else {
    const paymentId =
      data.action === "prepare" ?
        publicPaymentId(data.eventId, uid, data.requestId) :
        data.paymentId;
    const snap = await db
      .collection(PUBLIC_PAYMENT_COLLECTION)
      .doc(paymentId)
      .get();
    let payment = snap.exists ?
      parsePublicPayment(snap.data(), paymentId) :
      null;
    if (payment && payment.recipientUid !== uid) {
      throw new HttpsError("permission-denied", "Payment unavailable.");
    }
    if (data.action === "prepare") {
      // A wrong guest-name count is the caller's mistake: say so before any
      // provider routing work. The reservation checks it again.
      publicGuestNames(data.guestNames,
        publicBookingPlaces(data.reviewedQuote.placeCount));
      let routing = payment?.routing;
      let inviteLinkId = payment?.inviteLinkId ?? null;
      if (!payment) {
        const source = await db.runTransaction(async (tx) => {
          const source = await deps.source({
            db,
            tx,
            eventId: data.eventId,
          });
          const hasWaitlistOfferAccess = await readPublicWaitlistOfferAccess({
            db, tx, eventId: data.eventId, uid, nowMillis: deps.now()});
          await assertFollowersFirstAllows({db, tx,
            event: source.event as {organizerId: string}, userId: uid,
            nowMillis: deps.now(), bypass: hasWaitlistOfferAccess});
          const quote = await publicGuestCheckoutQuote({db, tx,
            eventId: data.eventId, event: source.event,
            organizer: source.organizer, uid, nowMillis: deps.now(),
            placeCount: data.reviewedQuote.placeCount ?? 1,
            hasWaitlistOfferAccess});
          return {organizerId: source.event.organizerId!, quote};
        });
        routing = await routingOrNotReady(() => deps.prepareRouting({
          db,
          organizerId: source.organizerId,
          purpose: "eventAdmission",
          connectionId: null,
          amountMinor: source.quote.amountPaise,
        }));
        inviteLinkId =
          (
            await deps.invite({
              db,
              eventId: data.eventId,
              inviteToken: data.inviteToken,
            })
          )?.inviteLinkId ?? null;
      }
      const reserved = await deps.reserve({
        db,
        eventId: data.eventId,
        uid,
        phoneE164: phone,
        displayName: data.displayName,
        ...(data.email ? {email: data.email} : {}),
        guestNames: data.guestNames,
        requestId: data.requestId,
        reviewedQuote: data.reviewedQuote,
        routing: routing!,
        inviteLinkId,
        ...(data.returnSurface ? {returnSurface: data.returnSurface} : {}),
        nowMillis: deps.now,
      });
      if ("admission" in reserved) {
        result.admission = reserved.admission;
        return checked(result, deps.now());
      }
      payment = reserved.payment;
      await deps.adContext({
        db,
        paymentId: reserved.paymentId,
        uid,
        eventId: data.eventId,
        organizerId: reserved.payment.organizerId,
        click: data.adContext,
        client: adClientIdentity(request),
        nowMillis: deps.now(),
      });
    }
    if (!payment) registrationUnavailable();
    if (data.action === "cancelAdmission") {
      if (
        !(await deps.cancel({
          db,
          paymentId,
          nowMillis: deps.now(),
          ledger: publicPaymentLedger,
          readAdmission: readPublicPaidAdmission,
          guest: {
            uid,
            expectedRefundAmountPaise: data.expectedRefundAmountPaise,
          },
        }))
      ) {
        registrationUnavailable(
          "This admission cannot be cancelled. Refresh its status.",
        );
      }
      payment = parsePublicPayment(
        (
          await db
            .collection(PUBLIC_PAYMENT_COLLECTION)
            .doc(paymentId)
            .get()
        ).data(),
        paymentId,
      );
    }
    if (payment.admissionReceiptId && payment.status === "admitted") {
      await deps.cancel({
        db,
        paymentId,
        nowMillis: deps.now(),
        ledger: publicPaymentLedger,
        readAdmission: readPublicPaidAdmission,
      });
    }
    // Preserve history and queued refunds even while a merchant is offline.
    if (
      !payment.admissionReceiptId &&
      !["refunded", "reviewRequired"].includes(payment.status) &&
      !(
        payment.status === "expired" &&
        (data.action !== "status" || !data.callback)
      )
    ) {
      const processor = await deps.execution({db, paymentId});
      if (data.action === "status" && data.callback) {
        await processor.verifyClientCallback({
          uid,
          providerPaymentId: data.callback.paymentId,
          signature: data.callback.signature,
        });
      } else if (data.action === "prepare") await processor.ensureOrder();
      else await processor.reconcile();
    }
    Object.assign(
      result,
      await deps.project({db, paymentId, uid, nowMillis: deps.now()}),
    );
    await withEventDetails(db, result,
      data.action === "status" && data.includeEventDetails === true);
  }
  return checked(result, deps.now());
}

/** Adds who runs the event and where it meets to a guest's own receipt. The
 * place shows to a guest who holds a place, or while the event is public. */
async function withEventDetails(db: FirebaseFirestore.Firestore,
  result: Response, requested: boolean): Promise<void> {
  if (!requested || !result.payment) return;
  const event = (await db.collection("events").doc(result.payment.eventId)
    .get()).data() as Partial<EventDocument> | undefined;
  if (!event?.organizerId) return;
  const organizer = (await db.collection("organizers").doc(event.organizerId)
    .get()).data() as Partial<OrganizerDocument> | undefined;
  const organizerName = organizer?.name?.trim().slice(0, 200);
  if (!organizerName) return;
  const placeShown = result.admission !== null ||
    isEventPubliclyAccessible(event);
  result.eventDetails = {
    organizerName,
    locationName: placeShown ? eventLocationName(event) : null,
    endTimeMillis: event.endTime?.toMillis() ?? null,
  };
}
function checked(result: Response, now: number): Response {
  result.serverTimeMillis = now;
  if (!validateResult(result)) {
    throw new HttpsError("internal", "Invalid checkout result.");
  }
  return result;
}

export async function configureEventRegistrationHandler(
  request: CallableRequest<unknown>,
) {
  const actorUid = requireAuth(request);
  const command = validateCallableWithAjv(
    request,
    validateConfigureEventRegistrationCallablePayload,
  );
  const db = admin.firestore();
  await checkRateLimit(db, actorUid, "configureEventRegistration", {
    maxRequests: 20, windowMs: 60 * 1000,
  });
  // Read-only provider preparation follows manager authorization; the final
  // transaction rechecks manager, revision, policy and frozen routing binding.
  const source = await db.runTransaction((tx) =>
    readRegistrationManager({
      db,
      tx,
      actorUid,
      eventId: command.eventId,
      organizerId: command.organizerId,
    }),
  );
  // Only an exact retry skips routing; it replays without a provider call.
  // A reused request id with another payload still fails in the transaction.
  const prior = await registrationReceiptRef(db, command).get();
  if (classifyRegistrationReceipt(prior, actorUid, command, Date.now()) ===
      "replay") {
    return configure({db, actorUid, command});
  }
  const routing =
    command.mode === "paid" ?
      await paidBookingRouting(db, command.organizerId,
        source.event.priceInPaise ?? 0) :
      undefined;
  const result = await configure({db, actorUid, command, routing});
  if (!validateConfigureEventRegistrationCallableResponse(result)) {
    throw new HttpsError("internal", "Invalid registration result.");
  }
  return result;
}
export const configureEventRegistration = callableWithLimits(
  {
    timeoutSeconds: 120,
    maxInstances: 10,
    concurrency: 10,
  },
  {
    name: "configureEventRegistration",
    policy: eventManagers,
    input: validateConfigureEventRegistrationCallablePayload,
    handler: (request) => configureEventRegistrationHandler(request),
  },
);
