import {createHash} from "crypto";
import {HttpsError} from "firebase-functions/v2/https";
import type {EventBookingDocument} from
  "../../platform/generated/firestoreAdminTypes";
import {FirestoreSeatIdentityAuthority, seatIdentityAliasId,
  seatIdentityValueHash,
  seatVerifiedPhoneProofId} from
  "./seatIdentityAuthority";
import {
  applyFirestoreSeat,
  assertCurrentReadySeatSnapshot,
  FirestoreSeatTransaction,
  prepareFirestoreSeat,
} from "./seatAuthority/firestoreAdapter";
import {UNFINISHED_PAYMENT_MESSAGE} from "./accountDeletionBookings";
import {isPublicPaymentBooking} from
  "./publicRegistration/catchBookingBridge";
import {deriveEventSeatPolicy} from "../events/eventSeatPolicy";
import {type EventBookingCountersPatch, updateEventBookingCounters} from
  "../events/eventDocumentWrites";

const ID = /^[A-Za-z0-9][A-Za-z0-9_-]{0,119}$/u;

function unavailable(message: string): never {
  throw new HttpsError("failed-precondition", message);
}

function decrement(value: unknown, label: string): number {
  if (!Number.isSafeInteger(value) || Number(value) < 1) {
    unavailable(`${label} needs reconciliation before account deletion.`);
  }
  return Number(value) - 1;
}

/**
 * Each participation is removed against the event's seat ledger, as booking.
 * The caller must finish this before unlinking retained Host attendees.
 */
export async function deleteAccountEventParticipations(params: {
  db: FirebaseFirestore.Firestore;
  uid: string;
  now: FirebaseFirestore.FieldValue;
  nowMillis: number;
}): Promise<void> {
  const {db, uid, now, nowMillis} = params;
  if (!ID.test(uid) || !Number.isSafeInteger(nowMillis) || nowMillis < 0) {
    unavailable("Account deletion seat scope is invalid.");
  }
  const participations = await db.collection("eventBookings")
    .where("uid", "==", uid).get();
  const linkedAttendees = await db.collection("eventAttendees")
    .where("linkedUid", "==", uid).get();
  const byEvent = new Map<string, FirebaseFirestore.QueryDocumentSnapshot>();
  for (const found of participations.docs) {
    const eventId = found.data().eventId;
    if (!ID.test(eventId) || byEvent.has(eventId)) {
      unavailable("Account participation sources need reconciliation.");
    }
    byEvent.set(eventId, found);
  }
  const eventIds = new Set(byEvent.keys());
  // A checkout can establish a UID identity before admission creates a roster
  // row. Discover those events too; the outer deletion tombstone prevents
  // checkout authority from adding new holds while cleanup is running.
  const uidAliases = await db.collection("eventSeatIdentityAliases")
    .where("valueHash", "==", seatIdentityValueHash("uid", uid)).get();
  for (const alias of uidAliases.docs) {
    const value = alias.data();
    if (value.kind !== "uid" || !ID.test(value.eventId)) {
      unavailable("Account checkout identity needs reconciliation.");
    }
    eventIds.add(value.eventId);
  }
  for (const attendee of linkedAttendees.docs) {
    const eventId = attendee.data().eventId;
    if (!ID.test(eventId)) {
      unavailable("Linked attendee event identity is malformed.");
    }
    eventIds.add(eventId);
  }
  for (const eventId of eventIds) {
    const found = byEvent.get(eventId);
    await db.runTransaction(async (tx) => {
      const currentSnap = found ? await tx.get(found.ref) : null;
      const current = currentSnap?.data() as EventBookingDocument |
        undefined;
      if (current && (current.uid !== uid || current.eventId !== eventId)) {
        unavailable("Current participation identity is malformed.");
      }
      const eventRef = db.collection("events").doc(eventId);
      const eventSnap = await tx.get(eventRef);
      const event = eventSnap.data();
      const linked = await tx.get(db.collection("eventAttendees")
        .where("eventId", "==", eventId)
        .where("linkedUid", "==", uid).limit(3));
      if (linked.docs.length > 2) {
        unavailable("Linked attendee sources need reconciliation.");
      }
      const alias = (await tx.get(db.collection("eventSeatIdentityAliases")
        .doc(seatIdentityAliasId(eventId, "uid", uid)))).data();
      if (alias?.state === "ready" && alias.canonicalKey) {
        const held = await new FirestoreSeatTransaction(db, tx)
          .reservation(eventId, alias.canonicalKey);
        if (held?.checkoutHold || held?.temporaryHold) {
          unavailable(UNFINISHED_PAYMENT_MESSAGE);
        }
      }
      const status = current?.status;
      if (status !== undefined && !["signedUp", "attended", "waitlisted",
        "cancelled", "deleted"]
        .includes(status)) {
        unavailable("Participation status is malformed.");
      }
      if ((!current || status === "deleted") && linked.docs.length === 0) {
        const aliasRef = db.collection("eventSeatIdentityAliases")
          .doc(seatIdentityAliasId(eventId, "uid", uid));
        const proofRef = db.collection("eventSeatVerifiedPhones")
          .doc(seatVerifiedPhoneProofId(eventId, uid));
        const [aliasSnap, proofSnap] = await Promise.all([
          tx.get(aliasRef), tx.get(proofRef),
        ]);
        const alias = aliasSnap.data();
        const proof = proofSnap.data();
        if (alias) {
          if (alias.eventId !== eventId || alias.kind !== "uid" ||
              alias.valueHash !== seatIdentityValueHash("uid", uid) ||
              !ID.test(alias.canonicalKey)) {
            unavailable("Deleted account seat identity is malformed.");
          }
          const reservation = await new FirestoreSeatTransaction(db, tx)
            .reservation(eventId, alias.canonicalKey);
          if (alias.state === "ready" &&
              (reservation?.active || reservation?.checkoutHold ||
                reservation?.temporaryHold)) {
            unavailable("Deleted account still owns an active seat " +
              "or checkout.");
          }
        }
        if (proof && (proof.eventId !== eventId || proof.uid !== uid)) {
          unavailable("Deleted account phone proof is malformed.");
        }
        if (alias && alias.state !== "retired") {
          tx.update(aliasRef, {state: "retired"});
        }
        if (proof && (proof.state !== "revoked" ||
            proof.phoneE164 !== null)) {
          tx.update(proofRef, {state: "revoked", phoneE164: null});
        }
        return;
      }
      if (!event || !ID.test(event.organizerId) ||
          event.organizerId !== undefined &&
          event.organizerId !== event.organizerId ||
          current && (current.organizerId !== event.organizerId ||
            current.organizerId !== undefined &&
            current.organizerId !== event.organizerId)) {
        unavailable("Ready event or participation tenant is malformed.");
      }
      const ledgerTx = new FirestoreSeatTransaction(db, tx);
      const ledger = await ledgerTx.ledger(eventId);
      if (!ledger || ledger.state !== "ready" ||
          !Number.isSafeInteger(ledger.occupied) ||
          ledger.occupied < 0) {
        unavailable("Ready seat ledger is unavailable.");
      }
      const policy = deriveEventSeatPolicy(event);
      if (policy.organizerId !== event.organizerId ||
          policy.capacity !== ledger.capacity ||
          policy.policyHash !== ledger.policyHash ||
          policy.policyVersion !== ledger.policyVersion) {
        unavailable("Event seat policy needs reconciliation.");
      }
      const active = status === "signedUp" || status === "attended";
      let retainHostSeat = false;
      const catchRows: FirebaseFirestore.QueryDocumentSnapshot[] = [];
      const identity = await new FirestoreSeatIdentityAuthority().resolve({
        db, tx, eventId, organizerId: event.organizerId,
        subject: {kind: "verifiedUid", uid},
      });
      if (!identity) unavailable("Current Catch seat is unresolved.");
      const proofRef = db.collection("eventSeatVerifiedPhones")
        .doc(seatVerifiedPhoneProofId(eventId, uid));
      const proof = (await tx.get(proofRef)).data();
      const uidAliasRef = db.collection("eventSeatIdentityAliases")
        .doc(seatIdentityAliasId(eventId, "uid", uid));
      if (!proof || proof.state !== "current" ||
          !(proof.phoneE164 === null ||
            typeof proof.phoneE164 === "string")) {
        unavailable("Current verified phone proof is unavailable.");
      }
      let seatPreparation: Awaited<ReturnType<
        typeof prepareFirestoreSeat>> | null = null;
      const independent = linked.docs.filter((guest) => {
        const row = guest.data();
        if (!["registered", "checkedIn"].includes(row.status)) {
          return false;
        }
        if (!["catchBooking", "hostImport", "hostManual", "webOtp",
          "providerSync"].includes(row.source)) {
          unavailable("Linked attendee source needs reconciliation.");
        }
        if (row.source === "catchBooking") {
          catchRows.push(guest);
          return false;
        }
        return true;
      });
      if (independent.length > 1 || catchRows.length > 1) {
        unavailable("Linked Host seats need reconciliation.");
      }
      for (const guest of [...independent, ...catchRows]) {
        const hostIdentity = await new FirestoreSeatIdentityAuthority()
          .resolve({db, tx, eventId, organizerId: event.organizerId,
            subject: {kind: "importAttendee",
              attendeeId: guest.id}});
        if (!hostIdentity || hostIdentity.key !== identity.key ||
            hostIdentity.revision !== identity.revision) {
          unavailable("Linked attendee seat needs reconciliation.");
        }
      }
      retainHostSeat = independent.length === 1;
      const reservation = await ledgerTx.reservation(eventId, identity.key);
      assertCurrentReadySeatSnapshot({event, eventId,
        organizerId: event.organizerId, identity, ledger, reservation});
      if (reservation?.checkoutHold || reservation?.temporaryHold) {
        unavailable(UNFINISHED_PAYMENT_MESSAGE);
      }
      // The organizer's cancellation of a paid website booking gives back the
      // seat and keeps the booking in the guest's history.
      const seatGivenBack = active && !retainHostSeat &&
        event.status === "cancelled" && !reservation?.active &&
        isPublicPaymentBooking(current?.paymentId);
      if (active && !seatGivenBack || retainHostSeat) {
        if (!reservation?.active ||
            reservation.identityRevision !== identity.revision) {
          unavailable("Current occupied reservation is unavailable.");
        }
      } else if (reservation?.active) {
        unavailable("Unaccounted active reservation needs reconciliation.");
      }
      if (!active && catchRows.length > 0) {
        unavailable("Catch attendee has no active participation.");
      }
      if (active) {
        if (!retainHostSeat && !seatGivenBack) {
          const requestId = "delete_" + createHash("sha256")
            .update(`${eventId}\u001f${uid}\u001f${reservation!.revision}`)
            .digest("hex").slice(0, 48);
          seatPreparation = await prepareFirestoreSeat({db, tx,
            identityAuthority: {resolve: async () => identity},
            command: {eventId, subject: {kind: "verifiedUid" as const, uid},
              operation: "release", requestId,
              expectedLedgerRevision: ledger.revision,
              expectedCapacityRevision: ledger.capacityRevision,
              expectedMigrationRevision: ledger.migrationRevision,
              expectedReservationRevision: reservation!.revision,
              nowMillis}});
        }
      }
      const patch: EventBookingCountersPatch = {};
      if (active) {
        const expected = ledger.occupied -
          (retainHostSeat || seatGivenBack ? 0 : 1);
        if (expected < 0) unavailable("Seat count needs reconciliation.");
        patch.bookedCount = expected;
        if (current?.genderAtSignup) {
          const genders = event.genderCounts;
          if (!genders || typeof genders !== "object" ||
              Array.isArray(genders)) {
            unavailable("Event gender counts need reconciliation.");
          }
          patch[`genderCounts.${current.genderAtSignup}`] = decrement(
            genders[current.genderAtSignup], "Event gender count");
        }
      }
      if (status === "attended" &&
          !independent.some((row) => row.data().status === "checkedIn")) {
        patch.checkedInCount = decrement(event.checkedInCount,
          "Event check-in count");
      } else if (status === "waitlisted") {
        patch.waitlistedCount = decrement(event.waitlistedCount,
          "Event waitlist count");
      }
      // Every authority read, including imported-seat proof, precedes writes.
      if (seatPreparation) applyFirestoreSeat(seatPreparation);
      tx.update(uidAliasRef, {state: "retired"});
      tx.update(proofRef, {phoneE164: null, state: "revoked"});
      if (active && !retainHostSeat && proof.phoneE164 !== null) {
        tx.update(db.collection("eventSeatIdentityAliases")
          .doc(seatIdentityAliasId(eventId, "phone", proof.phoneE164)),
        {state: "retired"});
      }
      for (const row of linked.docs) {
        tx.update(row.ref, {linkedUid: null, linkedAt: null,
          ...(catchRows.some((guest) => guest.id === row.id) ?
            {status: "cancelled"} : {}),
          ...deletedBookingFields(row.data(), now), updatedAt: now});
      }
      if (Object.keys(patch).length > 0) {
        updateEventBookingCounters(tx, eventRef, patch);
      }
      if (current && status !== "deleted") {
        tx.set(found!.ref, {status: "deleted", updatedAt: now,
          deletedAt: now}, {merge: true});
      }
      // The booking cohort (sexual orientation) goes with the account.
      tx.delete(db.collection("eventBookingPrivateFacts")
        .doc(`${eventId}_${uid}`));
      // So does what the admission policy showed the organiser (#2493).
      tx.delete(db.collection("eventGuestDisclosures")
        .doc(`${eventId}__${uid}`));
    });
  }
}

/**
 * A Catch booking row of a deleted account: cancelled. Host-supplied rows
 * only lose the link; the booking itself records the deletion.
 * @param {FirebaseFirestore.DocumentData} row Linked roster row.
 * @param {unknown} now Deletion time.
 * @return {Record<string, unknown>} Extra update fields.
 */
function deletedBookingFields(
  row: FirebaseFirestore.DocumentData,
  now: unknown
): Record<string, unknown> {
  if (row.source !== "catchBooking") return {};
  return {status: "cancelled", cancelledAt: row.cancelledAt ?? now,
    preCheckInStatus: null};
}
