import {requirePublicConfiguredEvent} from "../../events/configuredEvent";
import {
  type AccountDeps,
  manageWebsiteAccountHandler,
  websiteAccountPlatformDeps,
} from "../websiteAccount";
import {signedIn} from "../../platform/callables/policies";
import {validateManageWebsiteAccountCallablePayload} from
  "../../shared/generated/validators/manageWebsiteAccountInput";
import {callable} from "../../platform/callables/callable";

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
