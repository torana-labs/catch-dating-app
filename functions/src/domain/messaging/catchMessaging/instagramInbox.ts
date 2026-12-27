import * as admin from "firebase-admin";
import * as logger from "firebase-functions/logger";
import type {NominationSteps} from "../nominations";
import type {InstagramInboundMessage} from
  "../../organizers/instagramClaimProtocol";
import type {InstagramMessagingProvider} from
  "../../organizers/instagramMessagingProvider";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import {defaultSupportInboxDeps, recordSupportInbound} from
  "../supportInbox/conversations";
import {messageNominationsEnabled} from "./inboundRouterRuntime";
import {routeInstagramInbound} from "./instagramInboundRouter";

/**
 * An Instagram message without a claim code: a nomination while those are
 * switched on, otherwise a message for the team's Support inbox.
 */
export async function receiveInstagramMessage(
  message: InstagramInboundMessage,
  provider: () => InstagramMessagingProvider,
  nominationSteps: (db: FirebaseFirestore.Firestore) => NominationSteps
): Promise<void> {
  let outcome = "support";
  if (messageNominationsEnabled.value()) {
    const db = admin.firestore();
    outcome = await routeInstagramInbound({
      db,
      now: () => new Date(),
      checkRateLimit,
      nominations: nominationSteps(db),
      provider,
      serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
    }, message);
  }
  if (outcome === "support") {
    await recordSupportInbound(defaultSupportInboxDeps, {
      channel: "instagram",
      contactAddress: `ig:${message.senderId}`,
      text: message.text ?? "",
      sourceEventId: `instagram-${message.messageKey}`,
    });
  } else {
    logger.info("Instagram message routed", {outcome});
  }
}
