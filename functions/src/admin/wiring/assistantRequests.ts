import {listingSuppressionHmacKey} from
  "../../listingSuppressions/registry";
import {razorpayKeySecret} from "../../payments/razorpay";
import {stripeSecretKey} from "../../payments/stripe";
import {callable, callableWithSecrets} from
  "../../platform/callables/callable";
import {demoGrantKey} from "../../salesDemo/callables";
import {
  adminDecideAssistantRequestSpec, adminListAssistantRequestsSpec,
} from "../agentDoor/requestCallables";
import {ADMIN_AGENT_CALLABLES} from "./agentCallables";

export const adminListAssistantRequests = callable(
  adminListAssistantRequestsSpec(ADMIN_AGENT_CALLABLES));

// It needs what every action a person could approve needs.
export const adminDecideAssistantRequest = callableWithSecrets(
  [razorpayKeySecret, stripeSecretKey, listingSuppressionHmacKey,
    demoGrantKey], {timeoutSeconds: 300},
  adminDecideAssistantRequestSpec(ADMIN_AGENT_CALLABLES));
