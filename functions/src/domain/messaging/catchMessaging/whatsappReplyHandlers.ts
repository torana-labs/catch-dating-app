import {FieldValue, getFirestore} from "firebase-admin/firestore";
import {defineBoolean, defineString} from "firebase-functions/params";
import {HttpsError, type CallableRequest} from "firebase-functions/v2/https";
import {callableWithLimits} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {AdminSendCatchWhatsappReplyCallableResponse} from
  "../../../platform/generated/adminSendCatchWhatsappReplyCallableResponse";
import {validateAdminSendCatchWhatsappReplyCallablePayload} from
  "../../../platform/generated/validators/adminSendCatchWhatsappReplyInput";
import {validateAdminSendCatchWhatsappReplyCallableResponse} from
  "../../../platform/generated/validators/adminSendCatchWhatsappReplyOutput";
import {defaultSupportInboxDeps, SUPPORT_ROLES} from
  "../supportInbox/conversations";
import {catchReplyTemplateSender, catchReplyTextSender} from "./catchSender";
import {isHostLeadFollowUp, sendHostLeadFollowUp} from "./hostLeadFollowUp";
import {sendSupportConversationReply} from "./supportConversationReply";

type Send = (request: CallableRequest<unknown>) =>
  Promise<AdminSendCatchWhatsappReplyCallableResponse>;

/** Sends what staff wrote from our own number, by what it is for. */
export function catchReplyHandler(deps: {
  /** A staff reply to a Support conversation. */
  supportReply: Send;
  /** The follow-up template to a host lead. */
  leadFollowUp: Send;
}): Send {
  return async (request) => {
    const result = await (isHostLeadFollowUp(request.data) ?
      deps.leadFollowUp : deps.supportReply)(request);
    if (!validateAdminSendCatchWhatsappReplyCallableResponse(result)) {
      throw new HttpsError("internal", "Invalid reply result.");
    }
    return result;
  };
}

const enabled = defineBoolean("CATCH_WHATSAPP_REPLIES_ENABLED", {
  default: false,
});
const waba = defineString("CATCH_WHATSAPP_WABA_ID", {default: ""});
const phone = defineString("CATCH_WHATSAPP_PHONE_NUMBER_ID", {default: ""});

const common = {
  config: () => ({enabled: enabled.value(), wabaId: waba.value().trim(),
    phoneNumberId: phone.value().trim()}),
  db: getFirestore,
  now: Date.now,
  rateLimit: checkRateLimit,
  serverTimestamp: () => FieldValue.serverTimestamp(),
};

export const adminSendCatchWhatsappReply = callableWithLimits(
  {
    maxInstances: 2,
    concurrency: 10,
    timeoutSeconds: 30,
  },
  {
    name: "adminSendCatchWhatsappReply",
    policy: adminRoles(SUPPORT_ROLES),
    input: validateAdminSendCatchWhatsappReplyCallablePayload,
    handler: catchReplyHandler({
      supportReply: (request) => sendSupportConversationReply(request, {
        ...common,
        sender: catchReplyTextSender,
      }),
      leadFollowUp: (request) => sendHostLeadFollowUp(request, {
        ...common,
        sender: catchReplyTemplateSender("hostLeadReply"),
        findUidByPhone: defaultSupportInboxDeps.findUidByPhone,
      }),
    }),
  },
);
