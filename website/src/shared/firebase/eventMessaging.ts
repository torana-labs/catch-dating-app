import type {EventAssistanceGuestViewCallableResponse} from "../../../../functions/src/platform/generated/eventAssistanceGuestViewCallableResponse";
import type {EventAssistanceSmsPreferenceCallableResponse} from "../../../../functions/src/platform/generated/eventAssistanceSmsPreferenceCallableResponse";
import type {EventAssistanceSmsWithdrawalCallableResponse} from "../../../../functions/src/platform/generated/eventAssistanceSmsWithdrawalCallableResponse";
import type {EventRcsPreferenceCallableResponse} from "../../../../functions/src/platform/generated/eventRcsPreferenceOutput";
import type {EventRcsWithdrawalCallableResponse} from "../../../../functions/src/platform/generated/eventRcsWithdrawalOutput";
import type {EventWhatsappPreferenceCallableResponse} from "../../../../functions/src/platform/generated/eventWhatsappPreferenceCallableResponse";
import type {EventWhatsappWithdrawalCallableResponse} from "../../../../functions/src/platform/generated/eventWhatsappWithdrawalCallableResponse";
import type {GetEventAssistanceGuestViewCallablePayload} from "../../../../functions/src/platform/generated/getEventAssistanceGuestViewCallablePayload";
import type {GetEventAssistanceSmsPreferenceCallablePayload} from "../../../../functions/src/platform/generated/getEventAssistanceSmsPreferenceCallablePayload";
import type {GetEventAssistanceSmsWithdrawalCallablePayload} from "../../../../functions/src/platform/generated/getEventAssistanceSmsWithdrawalCallablePayload";
import type {GetEventRcsPreferenceCallablePayload} from "../../../../functions/src/platform/generated/getEventRcsPreferenceInput";
import type {GetEventRcsWithdrawalCallablePayload} from "../../../../functions/src/platform/generated/getEventRcsWithdrawalInput";
import type {GetEventWhatsappPreferenceCallablePayload} from "../../../../functions/src/platform/generated/getEventWhatsappPreferenceCallablePayload";
import type {GetEventWhatsappWithdrawalCallablePayload} from "../../../../functions/src/platform/generated/getEventWhatsappWithdrawalCallablePayload";
import type {ListEventRcsPreferencesCallablePayload} from "../../../../functions/src/platform/generated/listEventRcsPreferencesInput";
import type {ListEventRcsPreferencesCallableResponse} from "../../../../functions/src/platform/generated/listEventRcsPreferencesOutput";
import type {ListEventSmsPreferencesCallablePayload} from "../../../../functions/src/platform/generated/listEventSmsPreferencesInput";
import type {ListEventSmsPreferencesCallableResponse} from "../../../../functions/src/platform/generated/listEventSmsPreferencesOutput";
import type {ListEventWhatsappPreferencesCallablePayload} from "../../../../functions/src/platform/generated/listEventWhatsappPreferencesInput";
import type {ListEventWhatsappPreferencesCallableResponse} from "../../../../functions/src/platform/generated/listEventWhatsappPreferencesOutput";
import type {SetEventAssistanceSmsPreferenceCallablePayload} from "../../../../functions/src/platform/generated/setEventAssistanceSmsPreferenceCallablePayload";
import type {SetEventRcsPreferenceCallablePayload} from "../../../../functions/src/platform/generated/setEventRcsPreferenceInput";
import type {SetEventWhatsappPreferenceCallablePayload} from "../../../../functions/src/platform/generated/setEventWhatsappPreferenceCallablePayload";
import type {SubmitEventAssistanceGuestChoiceCallablePayload} from "../../../../functions/src/platform/generated/submitEventAssistanceGuestChoiceCallablePayload";
import type {SubmitEventAssistanceGuestChoiceCallableResponse} from "../../../../functions/src/platform/generated/submitEventAssistanceGuestChoiceCallableResponse";
import type {WithdrawEventAssistanceSmsCallablePayload} from "../../../../functions/src/platform/generated/withdrawEventAssistanceSmsCallablePayload";
import type {WithdrawEventRcsCallablePayload} from "../../../../functions/src/platform/generated/withdrawEventRcsInput";
import type {WithdrawEventWhatsappCallablePayload} from "../../../../functions/src/platform/generated/withdrawEventWhatsappCallablePayload";
import {eventRuntimeFirebaseConfigured} from "./firebaseConfig";
import {invokeWebsiteCallable} from "./runtime";

/**
 * Event messaging: assistance guest views and SMS, WhatsApp and RCS preferences and withdrawals.
 * Each preference and withdrawal action is one callable for every channel, taking
 * {channel, request} with the channel's own request (issue #2494 step 2).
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

export async function listEventSmsPreferences(payload: ListEventSmsPreferencesCallablePayload): Promise<ListEventSmsPreferencesCallableResponse> {
  return invokeWebsiteCallable("listEventMessagePreferences", {channel: "sms", request: payload},
    eventRuntimeFirebaseConfigured, "Event text preferences");
}

export async function getEventAssistanceSmsPreference(
  payload: GetEventAssistanceSmsPreferenceCallablePayload
): Promise<EventAssistanceSmsPreferenceCallableResponse> {
  return invokeWebsiteCallable("getEventMessagePreference", {channel: "sms", request: payload},
    eventRuntimeFirebaseConfigured, "Event text preferences");
}

export async function setEventAssistanceSmsPreference(
  payload: SetEventAssistanceSmsPreferenceCallablePayload
): Promise<EventAssistanceSmsPreferenceCallableResponse> {
  return invokeWebsiteCallable("setEventMessagePreference", {channel: "sms", request: payload},
    eventRuntimeFirebaseConfigured, "Event text preferences");
}

export async function getEventAssistanceSmsWithdrawal(
  payload: GetEventAssistanceSmsWithdrawalCallablePayload
): Promise<EventAssistanceSmsWithdrawalCallableResponse> {
  return invokeWebsiteCallable("getEventMessageWithdrawal", {channel: "sms", request: payload},
    eventRuntimeFirebaseConfigured, "Event text withdrawal");
}
export async function withdrawEventAssistanceSms(
  payload: WithdrawEventAssistanceSmsCallablePayload
): Promise<EventAssistanceSmsWithdrawalCallableResponse> {
  return invokeWebsiteCallable("withdrawEventMessage", {channel: "sms", request: payload},
    eventRuntimeFirebaseConfigured, "Event text withdrawal");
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

export async function getEventRcsWithdrawal(
  payload: GetEventRcsWithdrawalCallablePayload
): Promise<EventRcsWithdrawalCallableResponse> {
  return invokeWebsiteCallable("getEventMessageWithdrawal", {channel: "rcs", request: payload},
    eventRuntimeFirebaseConfigured, "Event RCS withdrawal");
}
export async function withdrawEventRcs(
  payload: WithdrawEventRcsCallablePayload
): Promise<EventRcsWithdrawalCallableResponse> {
  return invokeWebsiteCallable("withdrawEventMessage", {channel: "rcs", request: payload},
    eventRuntimeFirebaseConfigured, "Event RCS withdrawal");
}

export async function listEventRcsPreferences(payload: ListEventRcsPreferencesCallablePayload): Promise<ListEventRcsPreferencesCallableResponse> {
  return invokeWebsiteCallable("listEventMessagePreferences", {channel: "rcs", request: payload},
    eventRuntimeFirebaseConfigured, "Event RCS preferences");
}

export async function getEventRcsPreference(payload: GetEventRcsPreferenceCallablePayload): Promise<EventRcsPreferenceCallableResponse> {
  return invokeWebsiteCallable("getEventMessagePreference", {channel: "rcs", request: payload},
    eventRuntimeFirebaseConfigured, "Event RCS preferences");
}

export async function setEventRcsPreference(payload: SetEventRcsPreferenceCallablePayload): Promise<EventRcsPreferenceCallableResponse> {
  return invokeWebsiteCallable("setEventMessagePreference", {channel: "rcs", request: payload},
    eventRuntimeFirebaseConfigured, "Event RCS preferences");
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
