import type {
  MatchDocument,
  SwipeDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import {recordParticipantSignalFactsBestEffort} from "./participantSignals";
import {
  buildAttendanceSignalFact,
  buildChatSignalFacts,
  buildMatchSignalFacts,
  buildSwipeSignalFacts,
} from "./signalBuilders";

/*
 * The signals other contexts report. Each builds its facts and records them
 * best-effort, so a caller hands over what happened and never sees the facts.
 */

export async function recordSwipeSignal(
  db: FirebaseFirestore.Firestore,
  swiperId: string,
  targetId: string,
  swipe: SwipeDocument
): Promise<void> {
  await recordParticipantSignalFactsBestEffort(db,
    buildSwipeSignalFacts(swiperId, targetId, swipe));
}

export async function recordMatchSignal(
  db: FirebaseFirestore.Firestore,
  matchId: string,
  match: MatchDocument
): Promise<void> {
  await recordParticipantSignalFactsBestEffort(db,
    buildMatchSignalFacts(matchId, match));
}

export async function recordChatSignal(
  db: FirebaseFirestore.Firestore,
  message: Parameters<typeof buildChatSignalFacts>[0]
): Promise<void> {
  await recordParticipantSignalFactsBestEffort(db,
    buildChatSignalFacts(message));
}

export async function recordAttendanceSignal(
  db: FirebaseFirestore.Firestore,
  attendance: Parameters<typeof buildAttendanceSignalFact>[0]
): Promise<void> {
  await recordParticipantSignalFactsBestEffort(db,
    [buildAttendanceSignalFact(attendance)]);
}
