import {assertPublicEventAge} from "../../profiles/eventProfileRequirements";
import {createHash} from "node:crypto";
import {HttpsError} from "firebase-functions/v2/https";
import type {
  EventDocument,
  OrganizerDocument,
  PublicEventPaymentDocument as Payment,
} from "../../../platform/generated/firestoreAdminTypes";
import type {LoadRecipientAuth} from "../../../platform/access/recipientAuth";
import type {PaymentRoutingSnapshot} from "../../payments/paymentRouting";
import {assertCollectionRoutingCurrent} from
  "../../payments/collectionRouting";
import {assertPaymentRouteSnapshot} from "../../payments/paymentRouting";
import {canonicalJson} from
  "../../formats/eventSetupPreferences/resolve";
import {
  FirestoreSeatTransaction,
  assertCurrentReadySeatSnapshot,
} from "../seatAuthority/firestoreAdapter";
import {heldSeatCount} from "../../events/eventSeatPolicy";
import {checkoutHoldMillisForRouting} from
  "../../payments/checkoutHold";
import {
  prepareCheckoutHold,
  applyCheckoutHold,
} from "../seatAuthority/checkoutSeatHold";
import {currentListPrice, fillPricingOf,
  rosterWithReservedWaitlistOffersInTransaction} from
  "../../events/eventPolicy";
import {
  assertCurrentPublicGuest,
  readPublicEventSource,
  publicGuestMembership,
} from "./authority";
import {preparePublicGuestIdentity} from "./identity";
import {
  publicCheckoutQuote,
  publicBookingPlaces,
  publicGuestNames,
  assertReviewedPublicQuote,
  readPublicWaitlistOfferAccess,
  type PublicCheckoutQuote,
} from "./policy";
import {registrationUnavailable} from
  "../../events/publicRegistrationTerms";
import {
  PUBLIC_PAYMENT_COLLECTION,
  openPublicEventPayment,
  publicPaymentId,
  parsePublicPayment,
} from "../../payments/publicEventPayments";
import {assertAccountMayBook} from "../../safety/accountStanding";
import type {PublicPaymentReturnSurface} from "./returnSurface";
import {publicHostMembershipQuoteTerms} from
  "../../payments/hostMemberships/publicCheckout";

/**
 * The list price a guest starting checkout now pays for each place. Without
 * early-bird pricing it is the event's own price and nothing else is read.
 * With it, the places taken are what the seat ledger and live waitlist
 * offers already hold, the same count that decides whether a place is left.
 */
async function currentCheckoutListPrice(input: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  eventId: string;
  event: EventDocument;
  uid: string;
  nowMillis: number;
}): Promise<number> {
  const {db, tx, eventId, event, uid, nowMillis} = input;
  if (!fillPricingOf(event.eventPolicy?.pricing)) return event.priceInPaise!;
  const ledger = await new FirestoreSeatTransaction(db, tx).ledger(eventId);
  if (!ledger) registrationUnavailable();
  const roster = await rosterWithReservedWaitlistOffersInTransaction(tx, db,
    eventId, {bookedCountsByCohort: {}, waitlistedCountsByCohort: {},
      totalBooked: ledger.occupied + heldSeatCount(ledger)},
    {nowMillis, excludeUid: uid});
  return currentListPrice(event, roster.totalBooked).priceInPaise;
}

/**
 * The quote one signed-in guest reviews and pays. An accepted waitlist offer
 * skips the paid-membership gate and its member price, as the app's Stripe
 * checkout does, so the offer is paid at the list price.
 */
export async function publicGuestCheckoutQuote(input: {
  db: FirebaseFirestore.Firestore;
  tx: FirebaseFirestore.Transaction;
  eventId: string;
  event: EventDocument;
  organizer: OrganizerDocument;
  uid: string;
  nowMillis: number;
  placeCount: number;
  hasWaitlistOfferAccess: boolean;
}): Promise<PublicCheckoutQuote> {
  const {db, tx, eventId, event, uid, nowMillis} = input;
  const listPriceInPaise = await currentCheckoutListPrice(input);
  return publicCheckoutQuote(eventId, event, input.organizer, nowMillis,
    await publicGuestMembership({db, tx, event, uid, nowMillis}),
    input.hasWaitlistOfferAccess ? null :
      await publicHostMembershipQuoteTerms({db, tx, eventId, event, uid,
        nowMillis, listPriceInPaise}),
    input.placeCount, input.hasWaitlistOfferAccess, listPriceInPaise);
}

export async function reservePublicPayment(input: {
  db: FirebaseFirestore.Firestore;
  eventId: string;
  uid: string;
  phoneE164: string;
  displayName: string;
  /** Where the guest wants booking emails; absent when they gave none. */
  email?: string;
  /** One name per place after the booker's; absent for one place. */
  guestNames?: string[];
  requestId: string;
  reviewedQuote: PublicCheckoutQuote;
  routing: PaymentRoutingSnapshot;
  inviteLinkId: string | null;
  /** "app" when the guest app prepares it; absent for the website. */
  returnSurface?: PublicPaymentReturnSurface;
  nowMillis?: () => number;
  loadCurrentAuthUser?: LoadRecipientAuth;
}): Promise<
  | { paymentId: string; payment: Payment; replayed: boolean }
  | {
      admission: {
        eventId: string;
        attendeeId: string;
        status: "registered" | "checkedIn";
        placeCount: number;
      };
    }
> {
  const {
    db,
    eventId,
    uid,
    phoneE164,
    requestId,
    routing,
    reviewedQuote,
    inviteLinkId,
    returnSurface,
  } = input;
  const displayName = input.displayName.trim().replace(/\s+/gu, " ");
  if (!displayName || displayName.length > 120) registrationUnavailable();
  const email = input.email?.trim().toLowerCase();
  // The reviewed quote names the places; absent (older clients) is one.
  const places = publicBookingPlaces(reviewedQuote.placeCount);
  const guestNames = publicGuestNames(input.guestNames, places);
  const paymentId = publicPaymentId(eventId, uid, requestId);
  const requestHash = createHash("sha256")
    .update(
      canonicalJson({
        eventId,
        uid,
        phoneE164,
        displayName,
        // Absent when none was given, so an older request replays.
        ...(email ? {email} : {}),
        // Absent for one place, so an older single-place request replays.
        ...(guestNames.length > 0 ? {guestNames} : {}),
        requestId,
        reviewedQuote,
        inviteLinkId,
        // Absent for the website, so its requests and older ones replay.
        ...(returnSurface ? {returnSurface} : {}),
      }),
    )
    .digest("hex");
  return db.runTransaction(async (tx) => {
    await assertCurrentPublicGuest({...input, tx});
    const paymentRef = db
      .collection(PUBLIC_PAYMENT_COLLECTION)
      .doc(paymentId);
    const prior = await tx.get(paymentRef);
    if (prior.exists) {
      const payment = parsePublicPayment(prior.data(), paymentId);
      if (payment.requestHash !== requestHash) {
        throw new HttpsError(
          "already-exists",
          "This checkout is out of date. Refresh the page and try again.",
        );
      }
      return {paymentId, payment, replayed: true};
    }
    const nowMillis = (input.nowMillis ?? Date.now)();
    const {event, organizer} = await readPublicEventSource({
      db,
      tx,
      eventId,
    });
    await assertAccountMayBook(tx, db, uid, event.organizerId, nowMillis);
    await assertPublicEventAge({db, tx, uid, event, nowMillis});
    const hasWaitlistOfferAccess = await readPublicWaitlistOfferAccess({db,
      tx, eventId, uid, nowMillis});
    const quote = await publicGuestCheckoutQuote({db, tx, eventId, event,
      organizer, uid, nowMillis, placeCount: places, hasWaitlistOfferAccess});
    assertReviewedPublicQuote(reviewedQuote, quote);
    const organizerId = event.organizerId!;
    // The seat is held as long as the provider's checkout page lasts.
    const holdMillis = checkoutHoldMillisForRouting(routing);
    if (nowMillis + holdMillis >= quote.startTimeMillis) {
      registrationUnavailable("Checkout is closed for this event.");
    }
    const identity = await preparePublicGuestIdentity({
      db,
      tx,
      eventId,
      organizerId,
      uid,
      phoneE164,
      nowMillis,
    });
    const seats = new FirestoreSeatTransaction(db, tx);
    const [ledger, reservation] = await Promise.all([
      seats.ledger(eventId),
      seats.reservation(eventId, identity.identity.key),
    ]);
    assertCurrentReadySeatSnapshot({
      event,
      eventId,
      organizerId,
      identity: identity.identity,
      ledger,
      reservation,
    });
    if (!ledger) registrationUnavailable();
    const existingStatus = identity.existing?.status;
    if (existingStatus === "registered" || existingStatus === "checkedIn") {
      if (!reservation?.active || reservation.checkoutHold ||
          reservation.temporaryHold) {
        registrationUnavailable();
      }
      identity.apply();
      return {
        admission: {
          eventId,
          attendeeId: identity.attendeeId,
          status: existingStatus,
          placeCount: identity.existing?.partySize ?? 1,
        },
      };
    }
    if (reservation?.active || reservation?.checkoutHold ||
        reservation?.temporaryHold) {
      registrationUnavailable(
        "Finish your current checkout before retrying.",
      );
    }
    assertPaymentRouteSnapshot(routing, {
      organizerId,
      purpose: "eventAdmission",
      currency: quote.currency,
      amountMinor: quote.amountPaise,
    });
    await assertCollectionRoutingCurrent({
      db,
      tx,
      snapshot: routing,
      nowMillis,
    });
    const roster = await rosterWithReservedWaitlistOffersInTransaction(
      tx,
      db,
      eventId,
      {
        bookedCountsByCohort: {},
        waitlistedCountsByCohort: {},
        totalBooked: ledger.occupied + heldSeatCount(ledger),
      },
      // The guest's own accepted offer is the seat they are taking, so it
      // does not count against them; every other offer still does.
      {nowMillis, ...(hasWaitlistOfferAccess ? {excludeUid: uid} : {})},
    );
    const placesLeft = ledger.capacity === null ? Number.POSITIVE_INFINITY :
      ledger.capacity - roster.totalBooked;
    if (placesLeft <= 0) {
      registrationUnavailable("This event is now full.");
    }
    if (placesLeft < places) {
      throw new HttpsError("failed-precondition",
        `Only ${placesLeft} ${placesLeft === 1 ? "place is" : "places are"} ` +
          "left. Choose fewer places.",
        {reason: "notEnoughPlaces", placesLeft});
    }
    const hold = await prepareCheckoutHold({
      tx: seats,
      command: {
        eventId,
        subject: identity.identity,
        operation: "checkoutHold",
        paymentId,
        places,
        requestId: `hold_${paymentId}`,
        expectedLedgerRevision: ledger.revision,
        expectedCapacityRevision: ledger.capacityRevision,
        expectedMigrationRevision: ledger.migrationRevision,
        expectedReservationRevision: reservation?.revision ?? 0,
        nowMillis,
        holdMillis,
      },
      resolveIdentity: async () => identity.identity,
    });
    // The payment validates before any write; the transaction commits all.
    const payment = openPublicEventPayment(tx, paymentRef, {
      eventId,
      organizerId,
      recipientUid: uid,
      phoneE164,
      displayName,
      ...(email ? {email} : {}),
      requestId,
      requestHash,
      inviteLinkId,
      attendeeId: identity.attendeeId,
      eventName: quote.eventName,
      registrationRevision: quote.registrationRevision,
      canonicalSeatKey: identity.identity.key,
      identityRevision: identity.identity.revision,
      migrationRevision: ledger.migrationRevision,
      routing,
      cancellationPolicy: quote.cancellationPolicy,
      amountPaise: quote.amountPaise,
      placeCount: places,
      unitAmountPaise: quote.unitAmountPaise ?? quote.amountPaise,
      ...(quote.memberPlaceCount ? {memberPlaceCount: quote.memberPlaceCount,
        guestUnitAmountPaise: quote.guestUnitAmountPaise} : {}),
      ...(guestNames.length > 0 ? {guestNames} : {}),
      ...(returnSurface ? {returnSurface} : {}),
      currency: quote.currency,
    }, nowMillis);
    identity.apply();
    applyCheckoutHold(seats, hold);
    return {paymentId, payment, replayed: false};
  });
}
