import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import type {
  MatchDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {
  activityNotificationId,
  setActivityNotification,
  notificationProfileAvatar,
} from "../../../platform/push/notifications";
import {sendMessage, type SendToDevice} from "../../../platform/messaging/sendMessage";
import {demoMetadataFromSources} from "../../../platform/records/demoMetadata";
import {withEventReceipt} from "../../../platform/records/eventReceipts";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateMatchDocument} from
  "../../../platform/generated/validators/matchDocument";
import {validatePublicProfileDocument} from
  "../../../platform/generated/validators/publicProfileDocument";
import {validateUserProfileDocument} from
  "../../../platform/generated/validators/userProfileDocument";

export interface MatchCreatedEvent {
  params: {matchId: string};
  data?: {
    data(): FirebaseFirestore.DocumentData | undefined;
  };
}

export interface MatchCreatedDeps {
  firestore: () => FirebaseFirestore.Firestore;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
  sendNotification?: SendToDevice;
  /** Reports the new match to insights, which owns the signal facts. */
  recordMatchSignal: (db: FirebaseFirestore.Firestore, matchId: string,
    match: MatchDocument) => Promise<void>;
}

export const matchCreatedPlatformDeps:
Omit<MatchCreatedDeps, "recordMatchSignal"> = {
  firestore: () => admin.firestore(),
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
};

/**
 * Creates durable activity notifications and push notifications for a match.
 * @param {MatchCreatedEvent} event Firestore match-created event.
 * @param {MatchCreatedDeps} deps Injectable dependencies for tests.
 */
export async function onMatchCreatedHandler(
  event: MatchCreatedEvent,
  deps: MatchCreatedDeps
): Promise<void> {
  const {matchId} = event.params;
  const match = readRecordIfAny(event.data,
    validateMatchDocument);
  if (!match) return;
  if (match.conversationType && match.conversationType !== "match") {
    logger.info("Skipping non-match conversation notification", {matchId});
    return;
  }

  const db = deps.firestore();
  const {user1Id, user2Id} = match;
  const [user1Doc, user2Doc, profile1Doc, profile2Doc] = await Promise.all([
    db.collection("users").doc(user1Id).get(),
    db.collection("users").doc(user2Id).get(),
    db.collection("publicProfiles").doc(user1Id).get(),
    db.collection("publicProfiles").doc(user2Id).get(),
  ]);

  const user1 = readRecordIfAny(user1Doc,
    validateUserProfileDocument);
  const user2 = readRecordIfAny(user2Doc,
    validateUserProfileDocument);
  const profile1 = readRecordIfAny(profile1Doc,
    validatePublicProfileDocument);
  const profile2 = readRecordIfAny(profile2Doc,
    validatePublicProfileDocument);
  const profile1Name = profile1?.name ?? "Someone";
  const profile2Name = profile2?.name ?? "Someone";
  const latestEventId = latestMatchEventId(match);

  await deps.recordMatchSignal(db, matchId, match);

  await Promise.all([
    setActivityNotification(db, {
      id: activityNotificationId("match", matchId),
      uid: user1Id,
      type: "match",
      title: "You picked each other",
      body: `You and ${profile2Name} picked each other. Say hi!`,
      createdAt: deps.serverTimestamp(),
      matchId,
      eventId: latestEventId,
      actorUid: user2Id,
      actorName: profile2Name,
      ...demoMetadataFromSources(match),
    }),
    setActivityNotification(db, {
      id: activityNotificationId("match", matchId),
      uid: user2Id,
      type: "match",
      title: "You picked each other",
      body: `You and ${profile1Name} picked each other. Say hi!`,
      createdAt: deps.serverTimestamp(),
      matchId,
      eventId: latestEventId,
      actorUid: user1Id,
      actorName: profile1Name,
      ...demoMetadataFromSources(match),
    }),
  ]);

  // Guard the pushes behind an event receipt: this trigger is at-least-once,
  // and the activity notifications above are idempotent (deterministic id),
  // but a redelivery would otherwise send them again.
  await withEventReceipt(
    db,
    {
      id: matchId,
      handler: "onMatchCreated",
    },
    async () => {
      const recipients = [
        {uid: user1Id, user: user1, actor: profile2, name: profile2Name},
        {uid: user2Id, user: user2, actor: profile1, name: profile1Name},
      ];
      await Promise.all(recipients.map((recipient) => sendMessage(db, {
        type: "newMatch",
        uid: recipient.uid,
        person: {settings: recipient.user},
        content: {
          title: "You picked each other",
          body: `You and ${recipient.name} picked each other. Say hi!`,
          type: "match",
          matchId,
          notificationId: activityNotificationId("match", matchId),
          recipientUid: recipient.uid,
          appRole: "consumer",
          actorName: recipient.actor?.name,
          actorAvatarUrl: notificationProfileAvatar(recipient.actor),
        },
      }, deps.sendNotification)));
    }
  );
}

/**
 * Returns the newest shared event id for a match.
 *
 * @param {MatchDocument} match Match document data.
 * @return {string | undefined} Latest event id when one is available.
 */
function latestMatchEventId(match: MatchDocument): string | undefined {
  return match.eventIds.at(-1);
}
