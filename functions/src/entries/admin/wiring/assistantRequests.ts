import {listingSuppressionHmacKey} from
  "../../../platform/listingSuppressions/registry";
import {razorpayKeySecret} from "../../../domain/payments/razorpay";
import {stripeSecretKey} from "../../../domain/payments/stripe";
import {callable, callableWithSecrets} from
  "../../../platform/callables/callable";
import {demoGrantKey} from "../../../domain/sales/salesDemo/callables";
import {
  adminDecideAssistantRequestSpec, adminListAssistantRequestsSpec,
} from "../../../surfaces/admin/agentDoor/requestCallables";
import {ADMIN_AGENT_CALLABLES} from "./agentCallables";

export const adminListAssistantRequests = callable(
  adminListAssistantRequestsSpec(ADMIN_AGENT_CALLABLES));

// It needs what every action a person could approve needs.
export const adminDecideAssistantRequest = callableWithSecrets(
  [razorpayKeySecret, stripeSecretKey, listingSuppressionHmacKey,
    demoGrantKey], {timeoutSeconds: 300},
  adminDecideAssistantRequestSpec(ADMIN_AGENT_CALLABLES));
