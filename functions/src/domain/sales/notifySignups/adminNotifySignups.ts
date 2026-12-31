import * as admin from "firebase-admin";
import {HttpsError, type CallableRequest} from
  "firebase-functions/v2/https";
import {ADMIN_AUDIT_LOGS, writeAdminAuditLog} from
  "../../../platform/access/adminAudit";
import type {AdminContext} from "../../../platform/access/adminAuth";
import {
  type CallableContext,
  type CallableSpec,
  callableWithLimits,
  runCallable,
} from "../../../platform/callables/callable";
import {adminRoles} from "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {AdminListNotifySignupsCallablePayload as ListPayload} from
  "../../../platform/generated/adminListNotifySignupsCallablePayload";
import type {AdminListNotifySignupsCallableResponse as List} from
  "../../../platform/generated/adminListNotifySignupsCallableResponse";
import type {AdminManageNotifySignupsCallablePayload as ManagePayload} from
  "../../../platform/generated/adminManageNotifySignupsCallablePayload";
import type {AdminManageNotifySignupsCallableResponse as Managed} from
  "../../../platform/generated/adminManageNotifySignupsCallableResponse";
import {validateAdminListNotifySignupsCallablePayload} from
  "../../../platform/generated/validators/adminListNotifySignupsInput";
import {validateAdminListNotifySignupsCallableResponse} from
  "../../../platform/generated/validators/adminListNotifySignupsOutput";
import {validateAdminManageNotifySignupsCallablePayload} from
  "../../../platform/generated/validators/adminManageNotifySignupsInput";
import {marketForIdOrAlias} from "../../../platform/locations/marketConfig";
import {timestampMillis} from "../../../platform/records/dates";
import {LAUNCH_WAITLIST} from "../../messaging/cityOpeningMessage";
import {bridgeConfig, type BridgeConfig} from
  "../../messaging/transactional/config";
import {type Opening, queueOpening, reviewOpening} from "./cityOpening";
import {groupSignups, maskPhone, matching, noticeLabels, peopleIn,
  readSignups, type SignupFilter, signupId, signupsCsv} from "./signups";

/** Admin → Get notified: the list, the download and the city's message. */
export interface NotifySignupDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => number;
  config: () => BridgeConfig;
  checkRateLimit: typeof checkRateLimit;
  serverTimestamp: () => FirebaseFirestore.FieldValue;
}

const defaultDeps: NotifySignupDeps = {
  firestore: () => admin.firestore(),
  now: Date.now,
  config: bridgeConfig,
  checkRateLimit,
  serverTimestamp: () => admin.firestore.FieldValue.serverTimestamp(),
};

const EXPORTED = "exportNotifySignups";
const APPROVED = "approveCityOpening";
const SHOWN = 500;
const RECENT = 10;
// The people who see these numbers today work under these two roles.
const roles = ["admin", "adminOwner"] as const;
const mayApprove = (actor: AdminContext) =>
  actor.roles.includes("adminOwner");

export function adminListNotifySignupsSpec(deps = defaultDeps):
  CallableSpec<ListPayload, AdminContext, List> {
  return {
    name: "adminListNotifySignups",
    policy: adminRoles(roles),
    input: validateAdminListNotifySignupsCallablePayload,
    handle: (context) => list(context, deps),
  };
}

export function adminManageNotifySignupsSpec(deps = defaultDeps):
  CallableSpec<ManagePayload, AdminContext, Managed> {
  return {
    name: "adminManageNotifySignups",
    policy: adminRoles(roles),
    input: validateAdminManageNotifySignupsCallablePayload,
    handle: (context) => context.data.action === "export" ?
      exportNumbers(context, deps) : approveOpening(context, deps),
  };
}

async function list({data, actor}: CallableContext<ListPayload, AdminContext>,
  deps: NotifySignupDeps): Promise<List> {
  const db = deps.firestore();
  await deps.checkRateLimit(db, actor.uid, "adminListNotifySignups",
    {maxRequests: 60, windowMs: 60_000});
  const now = deps.now();
  const [{signups, complete}, exports] = await Promise.all([
    readSignups(db),
    /* firestore-index: adminAuditLogs (
      action:ASCENDING,
      createdAt:DESCENDING
    ) */
    db.collection(ADMIN_AUDIT_LOGS).where("action", "==", EXPORTED)
      .orderBy("createdAt", "desc").limit(RECENT).get()]);
  const shown = matching(signups, data);
  const result: List = {
    generatedAtMillis: now,
    complete,
    groups: groupSignups(signups, now),
    people: peopleIn(shown),
    signups: shown.slice(0, SHOWN).map((row) => ({
      signupId: signupId(row.noticeId), phoneMasked: maskPhone(row.phoneE164),
      label: row.label, notice: row.notice, askedAtMillis: row.askedAtMillis,
      newPlans: row.newPlans, marketing: row.marketing,
      messagedAtMillis: row.messagedAtMillis})),
    canApproveOpening: mayApprove(actor),
    opening: data.openingCityId ? (await reviewOpening(db, signups,
      cityOf(data.openingCityId), deps.config())).opening : null,
    recentExports: exports.docs.map((doc) => {
      const entry = doc.data();
      return {byUid: String(entry.actorUid),
        atMillis: timestampMillis(entry.createdAt) ?? 0,
        people: Number(entry.after?.people ?? 0),
        label: String(entry.after?.label ?? "Everyone")};
    }),
  };
  if (!validateAdminListNotifySignupsCallableResponse(result)) {
    throw new HttpsError("internal", "The sign-ups could not be read.");
  }
  return result;
}

function cityOf(value: string): string {
  const market = marketForIdOrAlias(value);
  if (!market) {
    throw new HttpsError("invalid-argument", "We don't list that city.");
  }
  return market.marketId;
}

const filterLabel = ({notice, cityKey}: SignupFilter,
  city: string | undefined): string =>
  [notice ? noticeLabels[notice] : null, cityKey ? city ?? cityKey : null]
    .filter(Boolean).join(", ") || "Everyone";

async function exportNumbers(
  {request, data, actor}: CallableContext<ManagePayload, AdminContext>,
  deps: NotifySignupDeps): Promise<Managed> {
  const db = deps.firestore();
  await deps.checkRateLimit(db, actor.uid, "exportNotifySignups",
    {maxRequests: 10, windowMs: 60_000});
  const {notice, cityKey} = data;
  const rows = matching((await readSignups(db)).signups, {notice, cityKey});
  if (rows.length === 0) {
    throw new HttpsError("failed-precondition", "There is no one to export.");
  }
  // Recorded before the numbers leave: no record, no file.
  await writeAdminAuditLog(db, actor, {action: EXPORTED,
    targetPath: LAUNCH_WAITLIST, request, after: {
      notice: notice ?? null, cityKey: cityKey ?? null,
      label: filterLabel({notice, cityKey}, rows[0].label),
      people: peopleIn(rows), rows: rows.length},
    serverTimestamp: deps.serverTimestamp});
  const day = new Date(deps.now()).toISOString().slice(0, 10);
  return {queued: null, export: {fileName: `get-notified-${day}.csv`,
    csv: signupsCsv(rows), rowCount: rows.length}};
}

const refusals: Readonly<Record<NonNullable<Opening["blockedBy"]>, string>> = {
  cityNotOpen: "This city isn't open yet.",
  switchedOff: "This message isn't switched on yet.",
  paused: "WhatsApp messages are paused right now.",
  nobody: "Everyone who asked has already been told.",
};

async function approveOpening(
  {request, data, actor}: CallableContext<ManagePayload, AdminContext>,
  deps: NotifySignupDeps): Promise<Managed> {
  if (!mayApprove(actor)) {
    throw new HttpsError("permission-denied",
      "Only the owner can approve this message.");
  }
  if (!data.cityId || data.people === undefined || !data.reviewHash) {
    throw new HttpsError("invalid-argument", "Review the message first.");
  }
  const db = deps.firestore();
  await deps.checkRateLimit(db, actor.uid, APPROVED,
    {maxRequests: 5, windowMs: 60_000});
  const cityId = cityOf(data.cityId);
  const {opening, recipients} = await reviewOpening(db,
    (await readSignups(db)).signups, cityId, deps.config());
  if (opening.blockedBy) {
    throw new HttpsError("failed-precondition", refusals[opening.blockedBy],
      {reason: opening.blockedBy});
  }
  if (opening.people !== data.people ||
      opening.reviewHash !== data.reviewHash) {
    throw new HttpsError("aborted",
      "Who would get this has changed. Review it again.");
  }
  await writeAdminAuditLog(db, actor, {action: APPROVED,
    targetPath: LAUNCH_WAITLIST, request, after: {cityId,
      people: opening.people, message: opening.message,
      reviewHash: opening.reviewHash},
    serverTimestamp: deps.serverTimestamp});
  return {export: null, queued: await queueOpening(db, {cityId, recipients,
    approvedByUid: actor.uid, now: deps.now()})};
}

/** The deployed paths, for tests. */
export const adminListNotifySignupsHandler = (
  request: CallableRequest<unknown>, deps = defaultDeps): Promise<List> =>
  runCallable(adminListNotifySignupsSpec(deps), request);
export const adminManageNotifySignupsHandler = (
  request: CallableRequest<unknown>, deps = defaultDeps): Promise<Managed> =>
  runCallable(adminManageNotifySignupsSpec(deps), request);

export const adminListNotifySignups = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 5}, adminListNotifySignupsSpec());
// A large city takes a while to queue. Approving again after a timeout queues
// only the people it missed.
export const adminManageNotifySignups = callableWithLimits(
  {timeoutSeconds: 300, maxInstances: 2}, adminManageNotifySignupsSpec());
