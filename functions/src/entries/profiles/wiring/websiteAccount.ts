import {requirePublicConfiguredEvent} from "../../../domain/events/configuredEvent";
import {
  type AccountDeps,
  manageWebsiteAccountHandler,
  websiteAccountPlatformDeps,
} from "../../../domain/profiles/websiteAccount";
import {signedIn} from "../../../platform/callables/policies";
import {validateManageWebsiteAccountCallablePayload} from
  "../../../platform/generated/validators/manageWebsiteAccountInput";
import {callable} from "../../../platform/callables/callable";

export const websiteAccountDeps: AccountDeps = {
  ...websiteAccountPlatformDeps,
  requirePublicEvent: requirePublicConfiguredEvent,
};

export const manageWebsiteAccount = callable({
  name: "manageWebsiteAccount",
  policy: signedIn,
  input: validateManageWebsiteAccountCallablePayload,
  handler: (request) =>
    manageWebsiteAccountHandler(request, websiteAccountDeps),
});
