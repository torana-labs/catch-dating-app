import * as admin from "firebase-admin";
import {onRequest} from "firebase-functions/v2/https";
import {receiveInstagramMessage} from "../../../domain/messaging/catchMessaging/instagramInbox";
import {listingSuppressionHmacKey} from "../../../platform/listingSuppressions/registry";
import {
  defaultMessageNominationDeps,
  instagramNominationSteps,
} from "../../../domain/supply/supplyIntake/messageNominations";
import {
  instagramAccessToken,
  instagramAppSecret,
  instagramVerifyToken,
  type InstagramWebhookSteps,
  receiveInstagramClaimWebhook,
} from "../../../domain/organizers/instagramClaimWebhook";
import {claimVerificationDeps} from "./claimVerification";

const webhookSteps: InstagramWebhookSteps = {
  claims: claimVerificationDeps,
  receiveOther: (message, provider) => receiveInstagramMessage(message,
    provider, (db) => instagramNominationSteps(defaultMessageNominationDeps(db,
      (uid) => admin.auth().getUser(uid)))),
};

export const instagramClaimWebhook = onRequest({
  // listingSuppressionHmacKey: message nominations reach the do-not-list check.
  secrets: [instagramAppSecret, instagramAccessToken, instagramVerifyToken,
    listingSuppressionHmacKey], maxInstances: 2,
  concurrency: 10, invoker: "public",
}, (request, response) =>
  receiveInstagramClaimWebhook(request, response, webhookSteps));
