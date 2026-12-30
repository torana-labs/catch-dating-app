// @feature organizer-web-address
import * as admin from "firebase-admin";
import {type CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../../platform/access/auth";
import {requireOrganizerAccess} from
  "../../../platform/access/organizerManagerAuthority";
import {isOrganizerOwner} from "../../../platform/access/organizerHosts";
import {callableWithLimits} from "../../../platform/callables/callable";
import {organizerManagers, organizerOwner} from
  "../../../platform/callables/policies";
import {checkRateLimit} from "../../../platform/callables/rateLimit";
import type {OrganizerDomainCallableResponse} from
  "../../../platform/generated/organizerDomainCallableResponse";
import {validateCheckOrganizerDomainCallablePayload} from
  "../../../platform/generated/validators/checkOrganizerDomainInput";
import {validateGetOrganizerDomainCallablePayload} from
  "../../../platform/generated/validators/getOrganizerDomainInput";
import {validateRemoveOrganizerDomainCallablePayload} from
  "../../../platform/generated/validators/removeOrganizerDomainInput";
import {validateRequestOrganizerDomainCallablePayload} from
  "../../../platform/generated/validators/requestOrganizerDomainInput";
import {advanceCustomDomain} from "./advanceDomain";
import {customDomainSetup, type CustomDomainSetup} from "./domainConfig";
import {
  BLOCKING_STATUSES, holdsHostname, parseCustomDomain, screenHostname,
  type CustomDomainRecord, type DomainProbe, type HostnameRejection,
} from "./domainPolicy";
import {
  CustomDomainRefusal, probeCustomDomain, removeCustomDomain,
  reserveCustomDomain, retryCustomDomain, type RegistryActor,
} from "./domainRegistry";
import {
  mayHaveOwnAddress, organizerDomainResponse, parseCheckOrganizerDomainPayload,
  parseGetOrganizerDomainPayload, parseRemoveOrganizerDomainPayload,
  parseRequestOrganizerDomainPayload,
} from "./ownerDomainContract";

/**
 * The owner's side of an organizer's own web address (#1110): ask for one,
 * see what to add at the registrar, check it now, and remove it. Everyone on
 * the team can see it; only the owner of a claimed or verified organizer can
 * change it. Off, or half set up, every change is refused.
 */
type Response = OrganizerDomainCallableResponse;
type Db = FirebaseFirestore.Firestore;

export interface OwnerDomainDeps {
  firestore: () => Db;
  now: () => number;
  setup: () => CustomDomainSetup | null;
  probe: (hostname: string) => Promise<DomainProbe | null>;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: OwnerDomainDeps = {
  firestore: () => admin.firestore(),
  now: Date.now,
  setup: customDomainSetup,
  probe: probeCustomDomain,
  checkRateLimit,
};

const REJECTIONS: Record<HostnameRejection | "invalidPayload", string> = {
  invalidPayload: "Enter a web address, like www.yourname.com.",
  invalid: "Enter a web address, like www.yourname.com.",
  noRegistrableDomain: "Enter a web address, like www.yourname.com.",
  ipAddress: "Enter a web address, not a number address.",
  idn: "Use an address with only English letters, numbers and hyphens.",
  reservedHost: "This address belongs to a website service. " +
    "Use a web address you own.",
};

const CHANGED = "This address changed since you opened it. " +
  "Go back and open it again.";

function refused(message: string): HttpsError {
  return new HttpsError("failed-precondition", message);
}

/** Registry refusals in the owner's words; anything else is our fault. */
function explain(error: unknown): unknown {
  if (!(error instanceof CustomDomainRefusal)) return error;
  switch (error.code) {
  case "hostnameTaken":
    return refused("Another organizer is already using this address. " +
      "If it's yours, contact us.");
  case "alreadyHasDomain":
    return refused("You already have a web address here. " +
      "Remove it before you add another.");
  case "blocklisted":
    return refused("We can't use this address. Try a different one.");
  case "suspended":
    return refused("We've paused this address. Contact us to sort it out.");
  case "changed":
    return new HttpsError("aborted", CHANGED);
  }
}

interface Standing {
  role: Response["role"];
  manageBlockedReason: Response["manageBlockedReason"];
}

async function standing(db: Db, organizerId: string, uid: string,
  on: boolean): Promise<Standing> {
  const organizer = await requireOrganizerAccess({db, organizerId,
    actorUid: uid, need: "member"});
  const owner = isOrganizerOwner(organizer, uid);
  return {role: owner ? "owner" : "manager", manageBlockedReason:
    !on ? "featureDisabled" : !owner ? "notOwner" :
      !mayHaveOwnAddress(organizer) ? "unclaimed" : "none"};
}

function requireManaging({manageBlockedReason}: Standing): void {
  switch (manageBlockedReason) {
  case "none": return;
  case "notOwner":
    throw new HttpsError("permission-denied",
      "Only the organizer's owner can change the web address.");
  case "unclaimed":
    throw refused("Claim your organizer page before you add a web address.");
  case "featureDisabled":
    throw refused("Web addresses aren't available yet.");
  }
}

/** The organizer page's address that still holds, or null. */
export async function currentOrganizerDomain(db: Db, organizerId: string,
  nowMillis: number): Promise<CustomDomainRecord | null> {
  /* firestore-index: customDomains (
    target.organizerId:ASCENDING, status:ASCENDING) */
  const found = await db.collection("customDomains")
    .where("target.organizerId", "==", organizerId)
    .where("status", "in", [...BLOCKING_STATUSES]).limit(10).get();
  return found.docs.map((doc) => parseCustomDomain(doc.data()))
    .find((record) => record?.target.kind === "organizerPage" &&
      holdsHostname(record, nowMillis)) ?? null;
}

/** The owner, checked again inside each registry transaction. */
function ownerActor(uid: string): RegistryActor {
  return {kind: "owner", uid, authority: async ({db, organizerId, actorUid,
    transaction}) => {
    const organizer = await requireOrganizerAccess({db, organizerId,
      actorUid, need: "owner", transaction});
    if (!mayHaveOwnAddress(organizer)) {
      throw refused("Claim your organizer page before you add a web address.");
    }
  }};
}

async function limited(deps: OwnerDomainDeps, uid: string, action: string,
  maxRequests: number): Promise<Db> {
  const db = deps.firestore();
  await deps.checkRateLimit(db, uid, action, {maxRequests,
    windowMs: 60 * 1000});
  return db;
}

export async function getOrganizerDomainHandler(
  request: CallableRequest<unknown>, deps: OwnerDomainDeps = defaultDeps
): Promise<Response> {
  const uid = requireAuth(request);
  const data = parseGetOrganizerDomainPayload(request.data);
  if (!data) throw new HttpsError("invalid-argument", "Choose an organizer.");
  const db = await limited(deps, uid, "getOrganizerDomain", 60);
  const seen = await standing(db, data.organizerId, uid,
    deps.setup() !== null);
  const nowMillis = deps.now();
  const record = await currentOrganizerDomain(db, data.organizerId, nowMillis);
  // Only a waiting address needs DNS, to say which record is missing.
  const probe = record?.status === "pendingDns" ?
    await deps.probe(record.hostname) : null;
  return organizerDomainResponse({organizerId: data.organizerId, ...seen,
    record, probe, nowMillis: deps.now()});
}

export async function requestOrganizerDomainHandler(
  request: CallableRequest<unknown>, deps: OwnerDomainDeps = defaultDeps
): Promise<Response> {
  const uid = requireAuth(request);
  const data = parseRequestOrganizerDomainPayload(request.data);
  if ("error" in data) {
    throw new HttpsError("invalid-argument", REJECTIONS[data.error]);
  }
  const {organizerId, served, apexRedirect} = data;
  const db = await limited(deps, uid, "requestOrganizerDomain", 10);
  const setup = deps.setup();
  const seen = await standing(db, organizerId, uid, setup !== null);
  requireManaging(seen);
  // Asking twice for the same address shows the one already there.
  const current = await currentOrganizerDomain(db, organizerId, deps.now());
  let record = current?.hostname === served.hostname ? current : null;
  if (!record) {
    if (screenHostname(served).verdict === "reject") {
      throw explain(new CustomDomainRefusal("blocklisted", "Blocklisted"));
    }
    try {
      record = await reserveCustomDomain(db, {hostname: served.hostname,
        target: {kind: "organizerPage", organizerId}, apexRedirect,
        provider: "cloudflareSaas", expectedCname: setup!.cnameTarget,
        actor: ownerActor(uid)}, deps.now);
    } catch (error) {
      throw explain(error);
    }
  }
  return organizerDomainResponse({organizerId, ...seen, record,
    nowMillis: deps.now()});
}

async function requireCurrent(db: Db, organizerId: string, hostname: string,
  generation: number): Promise<CustomDomainRecord> {
  const record = parseCustomDomain((await db.collection("customDomains")
    .doc(hostname).get()).data());
  if (!record || record.generation !== generation ||
      record.target.kind !== "organizerPage" ||
      record.target.organizerId !== organizerId) {
    throw new HttpsError("aborted", CHANGED);
  }
  return record;
}

export async function checkOrganizerDomainHandler(
  request: CallableRequest<unknown>, deps: OwnerDomainDeps = defaultDeps
): Promise<Response> {
  const uid = requireAuth(request);
  const data = parseCheckOrganizerDomainPayload(request.data);
  if (!data) throw new HttpsError("invalid-argument", CHANGED);
  const db = await limited(deps, uid, "checkOrganizerDomain", 6);
  const setup = deps.setup();
  const seen = await standing(db, data.organizerId, uid, setup !== null);
  requireManaging(seen);
  let record = await requireCurrent(db, data.organizerId, data.hostname,
    data.generation);
  const actor = ownerActor(uid);
  try {
    if (record.status === "failed") {
      record = await retryCustomDomain(db, {fence: record, actor}, deps.now);
    }
    const advanced = await advanceCustomDomain({db, setup: setup!,
      probe: deps.probe, now: deps.now}, record, actor);
    return organizerDomainResponse({organizerId: data.organizerId, ...seen,
      ...advanced, showEnded: advanced.record.status === "expired",
      nowMillis: deps.now()});
  } catch (error) {
    throw explain(error);
  }
}

export async function removeOrganizerDomainHandler(
  request: CallableRequest<unknown>, deps: OwnerDomainDeps = defaultDeps
): Promise<Response> {
  const uid = requireAuth(request);
  const data = parseRemoveOrganizerDomainPayload(request.data);
  if (!data) throw new HttpsError("invalid-argument", CHANGED);
  const db = await limited(deps, uid, "removeOrganizerDomain", 10);
  const seen = await standing(db, data.organizerId, uid,
    deps.setup() !== null);
  // Taking an address away stays possible while the feature is off.
  if (seen.role !== "owner") {
    requireManaging({...seen, manageBlockedReason: "notOwner"});
  }
  await requireCurrent(db, data.organizerId, data.hostname, data.generation);
  try {
    // The page stops at once; the scheduled check deletes the provider's
    // entry, and tries again if the provider is down.
    const record = await removeCustomDomain(db, {fence: {
      hostname: data.hostname, generation: data.generation},
    actor: {kind: "owner", uid, authority: async (params) => {
      await requireOrganizerAccess({...params, need: "owner"});
    }}}, deps.now);
    return organizerDomainResponse({organizerId: data.organizerId, ...seen,
      record, showEnded: true, nowMillis: deps.now()});
  } catch (error) {
    throw explain(error);
  }
}

const limits = {timeoutSeconds: 60, maxInstances: 10};

export const getOrganizerDomain = callableWithLimits(limits, {
  name: "getOrganizerDomain",
  policy: organizerManagers,
  input: validateGetOrganizerDomainCallablePayload,
  handler: (request) => getOrganizerDomainHandler(request),
});

export const requestOrganizerDomain = callableWithLimits(limits, {
  name: "requestOrganizerDomain",
  policy: organizerOwner,
  input: validateRequestOrganizerDomainCallablePayload,
  handler: (request) => requestOrganizerDomainHandler(request),
});

export const checkOrganizerDomain = callableWithLimits(limits, {
  name: "checkOrganizerDomain",
  policy: organizerOwner,
  input: validateCheckOrganizerDomainCallablePayload,
  handler: (request) => checkOrganizerDomainHandler(request),
});

export const removeOrganizerDomain = callableWithLimits(limits, {
  name: "removeOrganizerDomain",
  policy: organizerOwner,
  input: validateRemoveOrganizerDomainCallablePayload,
  handler: (request) => removeOrganizerDomainHandler(request),
});
