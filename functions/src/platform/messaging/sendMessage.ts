import {logger} from "firebase-functions";
import {pushInstallationsQuery, pushTokensNewestFirst, type PushAppRole}
  from "../push/consumerPushToken";
import {allowsPushPreference, type FcmParams,
  type NotificationPreferenceDocument} from "../push/notifications";
import {channelsForPhone} from "./channels";
import {chooseChannels, type SkipReason} from "./chooser";
import {messageRules, type MessageRule, type MessageType} from
  "./messageTypes";
import {openChannel} from "./openChannel";
import {readRecordIfAny} from
  "../records/checkedReads";
import {validateStoredUser} from
  "../records/storedUser";

/** Hands one push to one device. Only tests replace it. */
export type SendToDevice = (push: FcmParams) => Promise<unknown>;

type Device = Readonly<Record<string, unknown>>;
type Person = NotificationPreferenceDocument | undefined;

/** What the app shows, and where a tap leads. */
export type AppContent = Omit<FcmParams, "token">;

export interface Message {
  readonly type: MessageType;
  readonly uid: string;
  readonly content: AppContent;
  /** Which of our apps it is for; the guest app unless said. */
  readonly app?: PushAppRole;
  /** The person's users document, when the caller has just read it. */
  readonly person?: {readonly settings: Person};
  /** The person muted this sender or conversation. */
  readonly muted?: boolean;
}

export type Outcome =
  | {readonly status: "accepted"}
  | {readonly status: "failed"; readonly error: unknown}
  | {readonly status: "notSent"; readonly reason: SkipReason};

const DEAD_DEVICE = "messaging/registration-token-not-registered";

/**
 * Sends one message to one person by the channel its rule, the country and
 * the person's settings choose. Call it after the change it reports is saved:
 * a failed send is logged and returned, never thrown, so it can't undo or
 * misreport that change. It keeps no record, so a caller that may run twice
 * guards against sending twice.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {Message} message What to say, and to whom.
 * @param {SendToDevice} sendToDevice The push sender.
 * @return {Promise<Outcome>} What came of it.
 */
export async function sendMessage(
  db: FirebaseFirestore.Firestore,
  message: Message,
  sendToDevice?: SendToDevice,
): Promise<Outcome> {
  try {
    const chosen = await readDevices(db, message);
    if (chosen.reason) {
      return {status: "notSent", reason: chosen.reason};
    }
    return await sendToDevices(db, message, chosen.tokens, sendToDevice);
  } catch (error) {
    logFailure(message, error);
    return {status: "failed", error};
  }
}

/** Whether a message would ring the person's phone now, without sending. */
export async function messageReachesApp(
  db: FirebaseFirestore.Firestore,
  message: Omit<Message, "content">,
): Promise<boolean> {
  const [app, chosen] = await Promise.all([
    openChannel(db, message.type, "app"), readDevices(db, message)]);
  return app !== null && chosen.reason === null;
}

async function readDevices(db: FirebaseFirestore.Firestore,
  message: Omit<Message, "content">): Promise<DeviceChoice> {
  const [settings, installations] = await Promise.all([
    message.person ? message.person.settings : readSettings(db, message.uid),
    pushInstallationsQuery(db, message.uid).get(),
  ]);
  return chooseDevices({...message, settings,
    devices: installations.docs.map((row) => row.data())});
}

interface DeviceChoice {
  readonly tokens: readonly string[];
  /** Why no device rings; null when one does. */
  readonly reason: SkipReason | null;
}

/**
 * The devices a message rings, or why it rings none. For a caller that must
 * decide inside its own transaction; everyone else uses sendMessage.
 */
export function chooseDevices(input: {
  type: MessageType;
  app?: PushAppRole;
  settings: Person;
  muted?: boolean;
  devices: readonly Device[];
}): DeviceChoice {
  const rule = messageRules[input.type];
  const app = input.app ?? "consumer";
  const tokens = pushTokensNewestFirst(input.devices, app);
  const choice = chooseChannels(rule, {
    country: channelsForPhone(null),
    settingOff: input.muted === true || settingOff(rule, input.settings, app),
    permission: {},
    reachable: new Set(tokens.length > 0 ? ["app"] : []),
  });
  const reason = choice.legs.flat().includes("app") ? null :
    choice.skipped.app ?? "unreachable";
  return {tokens: reason ? [] : tokens, reason};
}

/**
 * Rings the devices chooseDevices gave. A conversation rings them all, and one
 * that answers is enough. Anything else rings the newest, and moves on to the
 * next only when Google says that device is gone, so nobody is told twice.
 */
export async function sendToDevices(
  db: FirebaseFirestore.Firestore,
  message: Pick<Message, "type" | "uid" | "content">,
  tokens: readonly string[],
  sendToDevice?: SendToDevice,
): Promise<Outcome> {
  const app = await openChannel(db, message.type, "app");
  if (!app) {
    return {status: "notSent", reason: "paused"};
  }
  const hand = sendToDevice ?? ((push) => app.ring(app.encode(push)));
  const ring = (inTurn: readonly string[]) =>
    ringNewest(db, message.uid, inTurn,
      (token) => hand({...message.content, token}));
  // Each entry is rung on its own, so all of them finish before this returns.
  const rings = await Promise.allSettled(
    messageRules[message.type].devices === "every" ?
      tokens.map((token) => ring([token])) : [ring(tokens)]);
  if (rings.some((result) => result.status === "fulfilled")) {
    return {status: "accepted"};
  }
  const error = rings.find((result) => result.status === "rejected")?.reason;
  logFailure(message, error);
  return {status: "failed", error};
}

/**
 * Rings the newest device, and the next only when Google says that one is
 * gone. For a sender that keeps its own record; everyone else uses
 * sendMessage. Throws when no device certainly rang.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} uid The person.
 * @param {readonly string[]} tokens Their devices, newest first.
 * @param {Function} ring Rings one device.
 * @return {Promise<T>} What the device that rang returned.
 */
export async function ringNewest<T>(db: FirebaseFirestore.Firestore,
  uid: string, tokens: readonly string[], ring: (token: string) => Promise<T>):
  Promise<T> {
  let last: unknown = new Error("No device to ring.");
  for (const token of tokens) {
    try {
      return await ring(token);
    } catch (error) {
      last = error;
      if (errorCode(error) !== DEAD_DEVICE) break;
      await forgetDevice(db, uid, token);
    }
  }
  throw last;
}

function settingOff(rule: MessageRule, settings: Person, app: PushAppRole) {
  if (rule.setting === null) return false;
  // Someone who only uses the Host app has no guest settings, and hears from
  // it until they say otherwise.
  if (app === "host" && !settings) return false;
  return !allowsPushPreference(settings, rule.setting);
}

async function readSettings(db: FirebaseFirestore.Firestore, uid: string):
  Promise<Person> {
  // Settings that can't be read refuse the message: one may turn it off.
  return readRecordIfAny(await db.collection("users").doc(uid).get(),
    validateStoredUser);
}

/**
 * Removes a device Google says is gone, so the next message sees that the
 * app can't reach it. A device that has registered again since is kept.
 */
async function forgetDevice(db: FirebaseFirestore.Firestore, uid: string,
  token: string): Promise<void> {
  try {
    const rows = await pushInstallationsQuery(db, uid).get();
    await Promise.all(rows.docs.filter((row) => row.data().token === token)
      .map((row) => row.ref.delete({lastUpdateTime: row.updateTime})));
  } catch (error) {
    logger.warn("A dead device was not removed.",
      {errorCode: errorCode(error)});
  }
}

function logFailure(message: Pick<Message, "type" | "content">,
  error: unknown) {
  logger.error("A message was not sent.", {messageType: message.type,
    eventId: message.content.eventId, errorCode: errorCode(error), error});
}

function errorCode(error: unknown): string {
  const code = (error as {code?: unknown} | null)?.code;
  return typeof code === "string" ? code : "unknown";
}
