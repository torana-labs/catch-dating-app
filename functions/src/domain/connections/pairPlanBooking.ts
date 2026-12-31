import {HttpsError} from "firebase-functions/v2/https";
import {crossPathsEventPlanId} from "./crossPaths/identifiers";
import {
  activityNotificationId,
  setActivityNotificationInTransaction,
} from "../../platform/push/notifications";
import type {PreparePairPlan} from "../bookings/pairPlan";

/**
 * Checks that a pair hold's invitation still stands and its plan is new.
 * Confirming opens the pair's conversation, confirms the hold and tells the
 * attendee, in the transaction that books the requester.
 */
export const preparePairPlan: PreparePairPlan = async (params) => {
  const {db, tx, eventId, holdId, hold} = params;
  const invitationRef = db.collection("crossPathsInvitations")
    .doc(hold.invitationId);
  const invitationSnap = await tx.get(invitationRef);
  if (
    !invitationSnap.exists ||
    invitationSnap.data()?.status !== "accepted" ||
    invitationSnap.data()?.pairHoldId !== holdId
  ) {
    throw new HttpsError(
      "failed-precondition",
      "This Cross Paths hold is no longer available."
    );
  }
  const conversationId = crossPathsEventPlanId(
    eventId,
    hold.requesterUid,
    hold.attendeeUid
  );
  const planRef = db.collection("matches").doc(conversationId);
  if ((await tx.get(planRef)).exists) {
    throw new HttpsError(
      "failed-precondition",
      "This Cross Paths event plan already exists."
    );
  }
  return {confirm: ({now, paymentId, planExpiresAt}) => {
    tx.create(planRef, {
      user1Id: hold.requesterUid,
      user2Id: hold.attendeeUid,
      eventIds: [eventId],
      createdAt: now,
      lastMessageAt: null,
      lastMessagePreview: null,
      lastMessageSenderId: null,
      unreadCounts: {
        [hold.requesterUid]: 0,
        [hold.attendeeUid]: 0,
      },
      status: "active",
      blockedBy: null,
      blockedAt: null,
      participantIds: [hold.requesterUid, hold.attendeeUid],
      conversationType: "crossPathsEventPlan",
      crossPathsInvitationId: hold.invitationId,
      eventPlanExpiresAt: planExpiresAt,
      closedAt: null,
    });
    tx.update(db.collection("crossPathsPairHolds").doc(holdId), {
      status: "confirmed",
      requesterBookingStatus: "confirmed",
      updatedAt: now,
      confirmedAt: now,
      paymentId,
      conversationId,
    });
    tx.update(invitationRef, {updatedAt: now, conversationId});
    setActivityNotificationInTransaction(tx, db, {
      id: activityNotificationId(
        "crossPathsInvitationAccepted",
        hold.invitationId
      ),
      uid: hold.attendeeUid,
      type: "crossPathsInvitationAccepted",
      title: "Your event plan is ready",
      body: "Both spots are confirmed. Open your Cross Paths event plan.",
      createdAt: now,
      eventId,
      matchId: conversationId,
      invitationId: hold.invitationId,
      actorUid: hold.requesterUid,
    });
  }};
};
