import {onDocumentCreated} from "firebase-functions/v2/firestore";
import {refreshEventSuccessScorecard} from
  "../../marketplace/eventSuccessScorecards";
import {
  recordChatSignal,
  recordMatchSignal,
  recordSwipeSignal,
} from "../../marketplace/signalRecorders";
import type {SwipeDocument} from
  "../../shared/generated/firestoreAdminTypes";
import {schemaProfileDecisionTriggerPath} from
  "../../shared/generated/schemaPaths";
import {
  type MatchCreatedDeps,
  matchCreatedPlatformDeps,
  onMatchCreatedHandler,
} from "../onMatchCreated";
import {
  type MessageCreatedDeps,
  messageCreatedPlatformDeps,
  onMessageCreatedHandler,
} from "../onMessageCreated";
import {
  onSwipeCreatedHandler,
  type SwipeCreatedDeps,
  swipeCreatedPlatformDeps,
} from "../onSwipeCreated";

const matchCreatedDeps: MatchCreatedDeps = {
  ...matchCreatedPlatformDeps,
  recordMatchSignal,
};

const messageCreatedDeps: MessageCreatedDeps = {
  ...messageCreatedPlatformDeps,
  recordChatSignal,
  refreshScorecard: refreshEventSuccessScorecard,
};

const swipeCreatedDeps: SwipeCreatedDeps = {
  ...swipeCreatedPlatformDeps,
  recordSwipeSignal,
  refreshScorecard: refreshEventSuccessScorecard,
};

export const onMatchCreated = onDocumentCreated(
  "matches/{matchId}",
  (event) => onMatchCreatedHandler(event, matchCreatedDeps)
);

/**
 * Retried: the receipt makes a retry a no-op once the transaction commits,
 * and the preview never moves back to an older message.
 */
export const onMessageCreated = onDocumentCreated(
  {document: "matches/{matchId}/messages/{messageId}", retry: true},
  (event) => onMessageCreatedHandler(event, messageCreatedDeps)
);

export const onSwipeCreated = onDocumentCreated(
  schemaProfileDecisionTriggerPath,
  (event) => onSwipeCreatedHandler({
    swiperId: event.params.swiperId,
    targetId: event.params.targetId,
    swipeData: event.data?.data() as SwipeDocument | undefined,
  }, swipeCreatedDeps)
);
