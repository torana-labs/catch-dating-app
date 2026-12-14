import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import type {ValidateFunction} from "ajv";
import {callable, type CallableSpec} from "../../platform/callables/callable";
import {publicCallable, signedIn} from "../../platform/callables/policies";
import {validateGetEventMessagePreferenceCallablePayload} from
  "../../shared/generated/validators/getEventMessagePreferenceInput";
import {validateSetEventMessagePreferenceCallablePayload} from
  "../../shared/generated/validators/setEventMessagePreferenceInput";
import {validateListEventMessagePreferencesCallablePayload} from
  "../../shared/generated/validators/listEventMessagePreferencesInput";
import {validateGetEventMessageWithdrawalCallablePayload} from
  "../../shared/generated/validators/getEventMessageWithdrawalInput";
import {validateWithdrawEventMessageCallablePayload} from
  "../../shared/generated/validators/withdrawEventMessageInput";
import {
  getEventWhatsappPreferenceHandler,
  setEventWhatsappPreferenceHandler,
} from "./whatsappPreferenceHandlers";
import {listEventWhatsappPreferencesHandler} from
  "./whatsappPreferenceOptionsHandlers";
import {
  getEventWhatsappWithdrawalHandler,
  withdrawEventWhatsappHandler,
} from "./whatsappWithdrawalHandlers";

/**
 * One callable per event-day consent action (issue #2494 step 2): get, set
 * and list a verified guest's preference, and read and use a message
 * withdrawal link. Each takes {channel, request}; request is the channel's
 * own payload and the channel's handler validates it, applies its rate limit
 * and returns its own response.
 *
 * WhatsApp is the only live channel. SMS and RCS retired (#1060), but
 * released app builds still list every channel when the guest opens message
 * preferences, so the envelope keeps accepting sms and rcs: list answers an
 * empty sender page, which those builds show as unavailable and never follow
 * with get or set; every other action refuses.
 */
type Channel = "sms" | "rcs" | "whatsapp";
type Handler = (request: CallableRequest<unknown>) => Promise<unknown>;
type Envelope = {channel: Channel; request: unknown};

/**
 * One merged callable: the policy and the envelope are checked first, then
 * the channel's own handler runs with the channel's own request.
 */
function spec<A>(name: string, policy: CallableSpec<Envelope, A,
  unknown>["policy"], input: (value: unknown) => boolean,
handlers: Record<Channel, Handler>): CallableSpec<Envelope, A, unknown> {
  return {name, policy, input: input as ValidateFunction<Envelope>,
    handle: ({request, data}) =>
      handlers[data.channel]({...request, data: data.request})};
}

const retiredChannelId = /^[A-Za-z0-9][A-Za-z0-9._:-]{0,159}$/;

/** The empty sender page a released build shows as unavailable. */
export function listRetiredChannelPreferences(
  request: CallableRequest<unknown>, now: () => number = Date.now) {
  const data = request.data;
  const eventId = typeof data === "object" && data !== null ?
    (data as Record<string, unknown>).eventId : undefined;
  const attendeeId = typeof data === "object" && data !== null ?
    (data as Record<string, unknown>).attendeeId : undefined;
  if (typeof eventId !== "string" || !retiredChannelId.test(eventId) ||
      typeof attendeeId !== "string" || !retiredChannelId.test(attendeeId)) {
    throw new HttpsError("invalid-argument", "Invalid event message scope.");
  }
  return Promise.resolve({eventId, attendeeId, serverTime: now(),
    configuredSenderId: null, previousSenderIds: [], nextCursor: null});
}

/** Any other action on a retired channel. */
export function refuseRetiredChannel(): Promise<never> {
  return Promise.reject(new HttpsError("failed-precondition",
    "SMS and RCS event messages are no longer available."));
}

// A message link carries its own secret; the channel handler checks it and
// rate-limits by network and credential.
const withdrawalLink = publicCallable(
  "a message withdrawal link carries its own secret");

export const getEventMessagePreferenceSpec = spec(
  "getEventMessagePreference", signedIn,
  validateGetEventMessagePreferenceCallablePayload, {
    sms: refuseRetiredChannel,
    rcs: refuseRetiredChannel,
    whatsapp: (request) => getEventWhatsappPreferenceHandler(request),
  });
export const setEventMessagePreferenceSpec = spec(
  "setEventMessagePreference", signedIn,
  validateSetEventMessagePreferenceCallablePayload, {
    sms: refuseRetiredChannel,
    rcs: refuseRetiredChannel,
    whatsapp: (request) => setEventWhatsappPreferenceHandler(request),
  });
export const listEventMessagePreferencesSpec = spec(
  "listEventMessagePreferences", signedIn,
  validateListEventMessagePreferencesCallablePayload, {
    sms: (request) => listRetiredChannelPreferences(request),
    rcs: (request) => listRetiredChannelPreferences(request),
    whatsapp: (request) => listEventWhatsappPreferencesHandler(request),
  });
export const getEventMessageWithdrawalSpec = spec(
  "getEventMessageWithdrawal", withdrawalLink,
  validateGetEventMessageWithdrawalCallablePayload, {
    sms: refuseRetiredChannel,
    rcs: refuseRetiredChannel,
    whatsapp: (request) => getEventWhatsappWithdrawalHandler(request),
  });
export const withdrawEventMessageSpec = spec(
  "withdrawEventMessage", withdrawalLink,
  validateWithdrawEventMessageCallablePayload, {
    sms: refuseRetiredChannel,
    rcs: refuseRetiredChannel,
    whatsapp: (request) => withdrawEventWhatsappHandler(request),
  });

export const getEventMessagePreference = callable(
  getEventMessagePreferenceSpec);
export const setEventMessagePreference = callable(
  setEventMessagePreferenceSpec);
export const listEventMessagePreferences = callable(
  listEventMessagePreferencesSpec);
export const getEventMessageWithdrawal = callable(
  getEventMessageWithdrawalSpec);
export const withdrawEventMessage = callable(withdrawEventMessageSpec);
