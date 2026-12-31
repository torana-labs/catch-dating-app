import * as admin from "firebase-admin";
import {defineString} from "firebase-functions/params";
import {HttpsError} from "firebase-functions/v2/https";
import {CATCH_ENDPOINT_STOPS} from
  "../../../domain/messaging/catchMessaging/whatsappEndpointStops";
import {draftClaimed} from "../../../domain/organizers/tryItWorkspaceClaim";
import {catchEndpointHash, catchStopId} from
  "../../../domain/messaging/catchMessaging/whatsappReply";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {TryItWorkspaceDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import type {AdminListStoppedDraftsCallablePayload as Payload} from
  "../../../platform/generated/adminListStoppedDraftsCallablePayload";
import type {AdminListStoppedDraftsCallableResponse as Result} from
  "../../../platform/generated/adminListStoppedDraftsCallableResponse";
import {validateAdminListStoppedDraftsCallablePayload} from
  "../../../platform/generated/validators/adminListStoppedDraftsInput";
import {validateAdminListStoppedDraftsCallableResponse} from
  "../../../platform/generated/validators/adminListStoppedDraftsOutput";
import {
  callableWithLimits,
  type CallableContext,
  type CallableSpec,
} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import type {AdminContext} from "../../../platform/access/adminAuth";
import {
  authAccountsByPhone,
  loadTestRecords,
  type AccountsByPhone,
} from "../../../platform/records/testRecords";
import {cityOf} from "../recordsDirectory";

type Row = Result["rows"][number];
type Tool = Row["tools"][number];

const readLimit = 500;
const dayMillis = 24 * 60 * 60 * 1000;

/** The tool behind each command that changes a draft. */
const toolByCommand: Readonly<Record<string, Tool>> = {
  "organizer.import-from-link": "page",
  "event.import-from-link": "event",
  "form.import-from-link": "form",
  "guests.import-list": "guests",
  "sales.import-past": "sales",
  "night.plan": "night",
};

export interface StoppedDraftsDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => Date;
  /** The verified phone of each account that has one. */
  phonesByUid: (uids: string[]) => Promise<ReadonlyMap<string, string>>;
  accountsByPhone: AccountsByPhone;
  /** Our WhatsApp number, for its STOP list. */
  whatsappNumber: () => {wabaId: string; phoneNumberId: string};
  checkRateLimit: typeof checkRateLimit;
}

const wabaId = defineString("CATCH_WHATSAPP_WABA_ID", {default: ""});
const phoneNumberId = defineString("CATCH_WHATSAPP_PHONE_NUMBER_ID",
  {default: ""});

const defaultDeps: StoppedDraftsDeps = {
  firestore: () => admin.firestore(),
  now: () => new Date(),
  phonesByUid: async (uids) => {
    const phones = new Map<string, string>();
    for (let index = 0; index < uids.length; index += 100) {
      const {users} = await admin.auth().getUsers(
        uids.slice(index, index + 100).map((uid) => ({uid})));
      for (const user of users) {
        if (user.phoneNumber) phones.set(user.uid, user.phoneNumber);
      }
    }
    return phones;
  },
  accountsByPhone: authAccountsByPhone,
  whatsappNumber: () => ({wabaId: wabaId.value().trim(),
    phoneNumberId: phoneNumberId.value().trim()}),
  checkRateLimit,
};

/**
 * Which tools a draft used, the latest last. Drafts made before commands
 * were remembered only show what they left behind.
 * @param {TryItWorkspaceDocument} draft The workspace record.
 * @return {object} The tools, and the last one.
 */
export function draftTools(draft: TryItWorkspaceDocument):
  Pick<Row, "tool" | "tools"> {
  const tools = draft.commandIds ? draft.commandIds.flatMap((id) =>
    toolByCommand[id] ? [toolByCommand[id]] : []) : [
    ...(draft.tryItEventIds?.length ? ["event" as const] : []),
    ...(draft.tryItFormIds?.length ? ["form" as const] : [])];
  return {tools, tool: tools.at(-1) ??
    (draft.commandIds ? "setup" : "unknown")};
}

/**
 * The owner lists hosts who started a draft and stopped.
 * @param {StoppedDraftsDeps} deps Dependencies.
 * @return {CallableSpec} The callable.
 */
export function adminListStoppedDraftsSpec(
  deps: StoppedDraftsDeps = defaultDeps):
  CallableSpec<Payload, AdminContext, Result> {
  return {
    name: "adminListStoppedDrafts",
    policy: adminRoles(["admin", "adminOwner"] as const),
    input: validateAdminListStoppedDraftsCallablePayload,
    normalize: (value) => value ?? {},
    handle: (context) => adminListStoppedDraftsWork(context, deps),
  };
}

async function adminListStoppedDraftsWork(
  {data, actor}: CallableContext<Payload, AdminContext>,
  deps: StoppedDraftsDeps): Promise<Result> {
  const db = deps.firestore();
  await deps.checkRateLimit(db, actor.uid, "adminListStoppedDrafts",
    {maxRequests: 30, windowMs: 60 * 1000});
  const now = deps.now();
  const drafts = db.collection("tryItWorkspaces");
  // Kept drafts are the claimed ones; the rest are deleted by expiresAt.
  const [tests, active, kept] = await Promise.all([
    loadTestRecords(db, deps.accountsByPhone),
    drafts.where("expiresAt", ">", "").orderBy("expiresAt", "asc")
      .limit(readLimit).get(),
    drafts.where("state", "==", "kept").limit(readLimit).get(),
  ]);
  const started = [...active.docs, ...kept.docs]
    .map((doc) => doc.data() as TryItWorkspaceDocument)
    // An organizer who was already here did not start a draft.
    .filter((draft) => draft.keptReason !== "existing_organizer");
  const isTest = (draft: TryItWorkspaceDocument) =>
    tests.uids.has(draft.uid) || tests.organizerIds.has(draft.organizerId);
  const shown = data.includeTest ? started :
    started.filter((draft) => !isTest(draft));
  const organizers = await organizersOf(db, shown);
  const phones = await deps.phonesByUid(shown
    .filter((draft) => draft.source?.helpNotice)
    .map((draft) => draft.uid));
  const rows = await Promise.all(shown.map(async (draft): Promise<Row> => {
    const organizer = organizers.get(draft.organizerId);
    const contact = await contactOf(db, deps, draft, phones);
    const name = organizer?.name;
    return {
      organizerId: draft.organizerId,
      name: typeof name === "string" && name.trim() ?
        name.trim().slice(0, 200) : "No name yet",
      cityLabel: cityOf(typeof organizer?.locationMarketId === "string" ?
        organizer.locationMarketId : undefined).label,
      ...draftTools(draft),
      page: draft.source?.page ?? null,
      claimed: await draftClaimed(db, draft, organizer),
      startedAt: draft.createdAt,
      lastStepAt: draft.lastCommandAt,
      daysLeft: draft.expiresAt ? Math.max(0, Math.floor(
        (Date.parse(draft.expiresAt) - now.getTime()) / dayMillis)) : null,
      ...contact,
    };
  }));
  const unclaimed = rows.filter((row) => !row.claimed);
  const result: Result = {
    generatedAt: now.toISOString(),
    complete: active.docs.length < readLimit && kept.docs.length < readLimit,
    totals: {unclaimed: unclaimed.length,
      mayMessage: unclaimed.filter((row) =>
        row.contact === "mayMessage").length,
      claimed: rows.length - unclaimed.length,
      test: started.length - shown.length},
    rows: (data.includeClaimed ? [...unclaimed,
      ...rows.filter((row) => row.claimed)
        .sort((a, b) => b.lastStepAt.localeCompare(a.lastStepAt))] :
      unclaimed).slice(0, readLimit),
  };
  if (!validateAdminListStoppedDraftsCallableResponse(result)) {
    throw new HttpsError("internal", "Stopped drafts could not be read.");
  }
  return result;
}

/** Whether anyone may message this person, and the number only when so. */
async function contactOf(db: FirebaseFirestore.Firestore,
  deps: StoppedDraftsDeps, draft: TryItWorkspaceDocument,
  phones: ReadonlyMap<string, string>):
  Promise<Pick<Row, "contact" | "phone">> {
  if (!draft.source?.helpNotice) return {contact: "notTold", phone: null};
  const phone = phones.get(draft.uid);
  if (!phone) return {contact: "noNumber", phone: null};
  const stopped = await db.collection(CATCH_ENDPOINT_STOPS).doc(
    catchStopId(deps.whatsappNumber(), catchEndpointHash(phone))).get();
  return stopped.exists ? {contact: "optedOut", phone: null} :
    {contact: "mayMessage", phone};
}

async function organizersOf(db: FirebaseFirestore.Firestore,
  drafts: TryItWorkspaceDocument[]):
  Promise<Map<string, Record<string, unknown>>> {
  const ids = [...new Set(drafts.map((draft) => draft.organizerId))];
  const found = new Map<string, Record<string, unknown>>();
  for (let index = 0; index < ids.length; index += 100) {
    for (const snapshot of await db.getAll(...ids.slice(index, index + 100)
      .map((id) => db.collection("organizers").doc(id)))) {
      const data = snapshot.data();
      if (data) found.set(snapshot.id, data);
    }
  }
  return found;
}

export const adminListStoppedDrafts = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 5},
  adminListStoppedDraftsSpec());
