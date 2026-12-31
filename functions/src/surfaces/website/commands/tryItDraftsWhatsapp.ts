import * as admin from "firebase-admin";
import {logger} from "firebase-functions";
import {defineBoolean, defineString} from "firebase-functions/params";
import {onSchedule} from "firebase-functions/v2/scheduler";
import {catchReplyTemplateSender, type CatchMessageType, type CatchTemplateSender} from "../../../domain/messaging/catchMessaging/catchSender";
import type {CatchTemplateName} from "../../../domain/messaging/catchMessaging/catchTemplates";
import {sendAutomaticTemplate, type AutomaticTemplateScope} from "../../../domain/messaging/catchMessaging/templateDelivery";
import {catchReplyHash} from "../../../domain/messaging/catchMessaging/whatsappReply";
import {defaultSupportInboxDeps, type SupportInboxDeps} from "../../../domain/messaging/supportInbox/conversations";
import {BRAND} from "../../../platform/generated/brand";
import {marketForIdOrAlias} from "../../../platform/locations/marketConfig";
import {TRY_IT_WORKSPACES, type StoredTryItWorkspace} from "./workspace";
import {workspaceDeletesAt} from "./workspaceExpiry";

// The two WhatsApp messages about a try-it workspace's drafts, from our own
// number, each with its own switch and both off until the owner turns them on:
//
// - host_drafts_link: the Your drafts link, to the caller's own verified
//   number, when they press "Send me the link on WhatsApp"
//   (tryItDrafts.ts). CATCH_WHATSAPP_DRAFTS_LINK_ENABLED.
// - host_drafts_reminder: once, one to three days before the drafts are
//   deleted, only to a host who had asked for that link (linkSentAt), and
//   only while the sweep would really delete them (workspaceDeletesAt).
//   CATCH_WHATSAPP_DRAFTS_REMINDER_ENABLED, which needs the link's switch.
//
// Each send is claimed on its Support message id before WhatsApp is called,
// so a repeat never sends twice: one link per change to the workspace, one
// reminder per expiry date. Nothing is sent after STOP.

const DAY_MS = 24 * 60 * 60 * 1000;
/** The daily job reminds workspaces that expire between these. */
export const REMINDER_LATEST_MS = DAY_MS;
export const REMINDER_EARLIEST_MS = 3 * DAY_MS;
/** Workspaces one run looks at, soonest to expire first. */
export const REMINDER_BATCH = 300;

export interface DraftsWhatsappConfig {
  linkEnabled: boolean;
  reminderEnabled: boolean;
  wabaId: string;
  phoneNumberId: string;
}

export interface DraftsWhatsappDeps {
  config: () => DraftsWhatsappConfig;
  db: () => FirebaseFirestore.Firestore;
  nowMillis: () => number;
  /** Null when this environment has no sender credential. */
  sender: (type: CatchMessageType) => (scope: AutomaticTemplateScope) => Promise<CatchTemplateSender | null>;
  findUidByPhone: SupportInboxDeps["findUidByPhone"];
  /** The account's verified phone, or null when it has none or is disabled. */
  phoneOf: (uid: string) => Promise<string | null>;
}

export type DraftsLinkOutcome = "accepted" | "replayed" | "stopped" | "unavailable" | "failed";

interface Send {
  template: CatchTemplateName;
  type: CatchMessageType;
  toE164: string;
  variables: Record<string, string>;
  /** What makes this send one message: the workspace and what it is about. */
  once: readonly (string | number)[];
}

async function send(deps: DraftsWhatsappDeps, message: Send): Promise<DraftsLinkOutcome> {
  const {wabaId, phoneNumberId} = deps.config();
  const result = await sendAutomaticTemplate({
    db: deps.db() as never, scope: {enabled: true, wabaId, phoneNumberId}, nowMillis: deps.nowMillis, sender: deps.sender(message.type),
    findUidByPhone: deps.findUidByPhone, toE164: message.toE164, displayName: message.variables.organizer_name,
    template: message.template, variables: message.variables,
    messageId: `cwdrafts_${catchReplyHash([wabaId, phoneNumberId, message.template, ...message.once.map(String)])}`,
    onClaim: () => undefined,
  });
  if (result.kind !== "delivered") return result.kind;
  // A send WhatsApp refused, or never confirmed, is not one to promise.
  return result.outcome.state === "accepted" ? "accepted" : "failed";
}

const nameOf = (organizer: Record<string, unknown> | undefined) =>
  typeof organizer?.name === "string" && organizer.name.trim() ? organizer.name.trim().slice(0, 120) : "your brand";

/** Sends the caller the link to their drafts, at most once until the drafts change again. */
export async function sendDraftsLink(deps: DraftsWhatsappDeps, caller: {uid: string; phone: string}): Promise<DraftsLinkOutcome> {
  if (!deps.config().linkEnabled) return "unavailable";
  const db = deps.db();
  const ref = db.collection(TRY_IT_WORKSPACES).doc(caller.uid);
  const pointer = (await ref.get()).data() as StoredTryItWorkspace | undefined;
  if (!pointer || pointer.state === "expired") return "unavailable";
  const organizer = (await db.collection("organizers").doc(pointer.organizerId).get()).data();
  const outcome = await send(deps, {template: "host_drafts_link", type: "hostLeadReply", toE164: caller.phone,
    variables: {organizer_name: nameOf(organizer)}, once: [caller.uid, pointer.generation, pointer.lastCommandAt]});
  if (outcome === "accepted") {
    await ref.update({linkSentAt: new Date(deps.nowMillis()).toISOString()});
  }
  // A repeat after a send that failed is still a failure: the link never went.
  if (outcome === "replayed" && !(pointer.linkSentAt && pointer.linkSentAt >= pointer.lastCommandAt)) return "failed";
  return outcome;
}

/** "30 January", where the organizer is. */
export function keepUntilDate(expiresAt: string, marketId: unknown): string {
  const timeZone = (typeof marketId === "string" ? marketForIdOrAlias(marketId)?.timeZone : null) ?? "Asia/Kolkata";
  return new Intl.DateTimeFormat("en-GB", {timeZone, day: "numeric", month: "long"}).format(new Date(expiresAt));
}

export type DraftsReminderOutcome = DraftsLinkOutcome | "not_asked" | "kept" | "no_phone" | "error";

/** Reminds the hosts whose drafts are deleted in one to three days, once each. */
export async function remindDueTryItDrafts(deps: DraftsWhatsappDeps = defaultDraftsWhatsappDeps):
  Promise<Partial<Record<DraftsReminderOutcome, number>>> {
  const {linkEnabled, reminderEnabled} = deps.config();
  if (!linkEnabled || !reminderEnabled) return {};
  const db = deps.db();
  const at = (ms: number) => new Date(deps.nowMillis() + ms).toISOString();
  const due = await db.collection(TRY_IT_WORKSPACES).where("expiresAt", ">", at(REMINDER_LATEST_MS))
    .where("expiresAt", "<=", at(REMINDER_EARLIEST_MS)).orderBy("expiresAt", "asc").limit(REMINDER_BATCH).get();
  const counts: Partial<Record<DraftsReminderOutcome, number>> = {};
  for (const doc of due.docs) {
    const outcome = await remindOne(deps, doc.data() as StoredTryItWorkspace).catch((error: unknown) => {
      logger.warn("A drafts reminder was not sent.", {error: error instanceof Error ? error.name : "unknown"});
      return "error" as const;
    });
    counts[outcome] = (counts[outcome] ?? 0) + 1;
  }
  if (due.size === REMINDER_BATCH) logger.warn("More drafts were due a reminder than one run reads.", {batch: REMINDER_BATCH});
  return counts;
}

async function remindOne(deps: DraftsWhatsappDeps, pointer: StoredTryItWorkspace): Promise<DraftsReminderOutcome> {
  if (!pointer.linkSentAt) return "not_asked";
  const db = deps.db();
  const deletesAt = await workspaceDeletesAt(db, pointer);
  if (!deletesAt) return "kept";
  const toE164 = await deps.phoneOf(pointer.uid);
  if (!toE164) return "no_phone";
  const organizer = (await db.collection("organizers").doc(pointer.organizerId).get()).data();
  return send(deps, {template: "host_drafts_reminder", type: "hostDraftsReminder", toE164,
    variables: {organizer_name: nameOf(organizer), keep_until: keepUntilDate(deletesAt, organizer?.locationMarketId)},
    once: [pointer.uid, pointer.generation, deletesAt]});
}

const linkEnabled = defineBoolean("CATCH_WHATSAPP_DRAFTS_LINK_ENABLED", {default: false});
const reminderEnabled = defineBoolean("CATCH_WHATSAPP_DRAFTS_REMINDER_ENABLED", {default: false});
const repliesEnabled = defineBoolean("CATCH_WHATSAPP_REPLIES_ENABLED", {default: false});
const wabaId = defineString("CATCH_WHATSAPP_WABA_ID", {default: ""});
const phoneNumberId = defineString("CATCH_WHATSAPP_PHONE_NUMBER_ID", {default: ""});

export const defaultDraftsWhatsappDeps: DraftsWhatsappDeps = {
  config: () => {
    const link = linkEnabled.value() && repliesEnabled.value();
    return {linkEnabled: link, reminderEnabled: link && reminderEnabled.value(),
      wabaId: wabaId.value().trim(), phoneNumberId: phoneNumberId.value().trim()};
  },
  db: () => admin.firestore(),
  nowMillis: Date.now,
  sender: (type) => catchReplyTemplateSender(type),
  findUidByPhone: defaultSupportInboxDeps.findUidByPhone,
  async phoneOf(uid) {
    const user = await admin.auth().getUser(uid).catch(() => null);
    return user && !user.disabled ? user.phoneNumber ?? null : null;
  },
};

export const remindTryItDrafts = onSchedule({
  schedule: "17 11 * * *", timeZone: "Asia/Kolkata", timeoutSeconds: 300, maxInstances: 1,
}, async () => {
  logger.info(`${BRAND.name} drafts reminders checked.`, await remindDueTryItDrafts());
});
