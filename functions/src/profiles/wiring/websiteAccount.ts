import {onCall} from "firebase-functions/v2/https";
import {requirePublicConfiguredEvent} from "../../events/configuredEvent";
import {appCheckCallableOptions} from "../../shared/callableOptions";
import {
  type AccountDeps,
  manageWebsiteAccountHandler,
  websiteAccountPlatformDeps,
} from "../websiteAccount";

export const websiteAccountDeps: AccountDeps = {
  ...websiteAccountPlatformDeps,
  requirePublicEvent: requirePublicConfiguredEvent,
};

export const manageWebsiteAccount = onCall(
  appCheckCallableOptions,
  (request) => manageWebsiteAccountHandler(request, websiteAccountDeps)
);
