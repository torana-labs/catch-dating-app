import {onDocumentCreated} from "firebase-functions/v2/firestore";
import {refreshEventSuccessScorecard} from
  "../../../domain/insights/marketplace/eventSuccessScorecards";
import {
  recordChatSignal,
  recordMatchSignal,
  recordSwipeSignal,
} from "../../../domain/insights/marketplace/signalRecorders";
import {schemaProfileDecisionTriggerPath} from
  "../../../platform/generated/schemaPaths";
import {
  type MatchCreatedDeps,
  matchCreatedPlatformDeps,
  onMatchCreatedHandler,
} from "../../../domain/connections/matching/onMatchCreated";
import {
  type MessageCreatedDeps,
  messageCreatedPlatformDeps,
  onMessageCreatedHandler,
} from "../../../domain/connections/matching/onMessageCreated";
import {
  onSwipeCreatedHandler,
  type SwipeCreatedDeps,
  swipeCreatedPlatformDeps,
} from "../../../domain/connections/matching/onSwipeCreated";
import {readRecordIfAny} from
  "../../../platform/records/checkedReads";
import {validateSwipeDocument} from
  "../../../platform/generated/validators/swipeDocument";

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
    swipeData: readRecordIfAny(event.data,
      validateSwipeDocument),
  }, swipeCreatedDeps)
);
