import type {EventAssistanceGuestViewCallableResponse} from "../../../../functions/src/shared/generated/eventAssistanceGuestViewCallableResponse";
import type {EventWhatsappPreferenceCallableResponse} from "../../../../functions/src/shared/generated/eventWhatsappPreferenceCallableResponse";
import type {EventWhatsappWithdrawalCallableResponse} from "../../../../functions/src/shared/generated/eventWhatsappWithdrawalCallableResponse";
import type {GetEventAssistanceGuestViewCallablePayload} from "../../../../functions/src/shared/generated/getEventAssistanceGuestViewCallablePayload";
import type {GetEventWhatsappPreferenceCallablePayload} from "../../../../functions/src/shared/generated/getEventWhatsappPreferenceCallablePayload";
import type {GetEventWhatsappWithdrawalCallablePayload} from "../../../../functions/src/shared/generated/getEventWhatsappWithdrawalCallablePayload";
import type {ListEventWhatsappPreferencesCallablePayload} from "../../../../functions/src/shared/generated/listEventWhatsappPreferencesInput";
import type {ListEventWhatsappPreferencesCallableResponse} from "../../../../functions/src/shared/generated/listEventWhatsappPreferencesOutput";
import type {SetEventWhatsappPreferenceCallablePayload} from "../../../../functions/src/shared/generated/setEventWhatsappPreferenceCallablePayload";
import type {SubmitEventAssistanceGuestChoiceCallablePayload} from "../../../../functions/src/shared/generated/submitEventAssistanceGuestChoiceCallablePayload";
import type {SubmitEventAssistanceGuestChoiceCallableResponse} from "../../../../functions/src/shared/generated/submitEventAssistanceGuestChoiceCallableResponse";
import type {WithdrawEventWhatsappCallablePayload} from "../../../../functions/src/shared/generated/withdrawEventWhatsappCallablePayload";
import {eventRuntimeFirebaseConfigured} from "../../firebaseConfig";
import {invokeWebsiteCallable} from "./runtime";

/**
 * Event messaging: assistance guest views and WhatsApp preferences and withdrawals.
 * Each preference and withdrawal callable takes {channel, request}; WhatsApp is the
 * only event-day channel (issue #2494 step 2; SMS and RCS retired in #1060).
 */
export async function getEventAssistanceGuestView(
  payload: GetEventAssistanceGuestViewCallablePayload
): Promise<EventAssistanceGuestViewCallableResponse> {
  return invokeWebsiteCallable("getEventAssistanceGuestView", payload,
    eventRuntimeFirebaseConfigured, "Event updates");
}

export async function submitEventAssistanceGuestChoice(
  payload: SubmitEventAssistanceGuestChoiceCallablePayload
): Promise<SubmitEventAssistanceGuestChoiceCallableResponse> {
  return invokeWebsiteCallable("submitEventAssistanceGuestChoice", payload,
    eventRuntimeFirebaseConfigured, "Event updates");
}

export async function getEventWhatsappWithdrawal(
  payload: GetEventWhatsappWithdrawalCallablePayload
): Promise<EventWhatsappWithdrawalCallableResponse> {
  return invokeWebsiteCallable("getEventMessageWithdrawal", {channel: "whatsapp", request: payload},
    eventRuntimeFirebaseConfigured, "Event WhatsApp withdrawal");
}
export async function withdrawEventWhatsapp(
  payload: WithdrawEventWhatsappCallablePayload
): Promise<EventWhatsappWithdrawalCallableResponse> {
  return invokeWebsiteCallable("withdrawEventMessage", {channel: "whatsapp", request: payload},
    eventRuntimeFirebaseConfigured, "Event WhatsApp withdrawal");
}

export async function listEventWhatsappPreferences(payload: ListEventWhatsappPreferencesCallablePayload): Promise<ListEventWhatsappPreferencesCallableResponse> {
  return invokeWebsiteCallable("listEventMessagePreferences", {channel: "whatsapp", request: payload},
    eventRuntimeFirebaseConfigured, "Event WhatsApp preferences");
}

export async function getEventWhatsappPreference(payload: GetEventWhatsappPreferenceCallablePayload): Promise<EventWhatsappPreferenceCallableResponse> {
  return invokeWebsiteCallable("getEventMessagePreference", {channel: "whatsapp", request: payload},
    eventRuntimeFirebaseConfigured, "Event WhatsApp preferences");
}

export async function setEventWhatsappPreference(payload: SetEventWhatsappPreferenceCallablePayload): Promise<EventWhatsappPreferenceCallableResponse> {
  return invokeWebsiteCallable("setEventMessagePreference", {channel: "whatsapp", request: payload},
    eventRuntimeFirebaseConfigured, "Event WhatsApp preferences");
}
