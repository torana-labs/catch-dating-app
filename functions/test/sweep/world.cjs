"use strict";

// The practice world: one linked record of every kind the contracts describe,
// and the people who act in it. Everything is generated, so nothing here is
// or resembles a real person, organizer or event.

const {createHash} = require("node:crypto");
const fs = require("node:fs");
const path = require("node:path");
const {build, failures} = require("./contractValues.cjs");
const {ORGANIZER_PERMISSIONS} = require("../../lib/platform/generated/organizerPermissionMap.js");

const PEOPLE = {
  owner: "ownerSweepPerson00001",
  host: "hostSweepPerson000001",
  guest: "guestSweepPerson00001",
  stranger: "strangerSweepPers0001",
  staff: "staffSweepPerson00001",
  // Has an account and takes part in nothing, so no story ever lets them in.
  passerby: "passerbySweepPers0001",
};
const PHONES = {owner: "+919800000002", host: "+919800000003", guest: "+919800000001",
  stranger: "+919800000004", staff: "+919800000005", passerby: "+919800000006"};

const ROOT = path.resolve(__dirname, "../../..");

/** The one id the world uses for a field or path placeholder of this name. */
function idFor(name) {
  if (/^(?:owner|createdBy|updatedBy|actor|requestedBy|approvedBy)(?:User)?(?:Id|Uid)?$|^hostUserId$|^organizerOwnerUid$/u.test(name)) {
    return PEOPLE.owner;
  }
  if (/^(?:adminUid|staffUid|assigneeUid|reviewerUid|ownerUid)$/u.test(name)) return PEOPLE.staff;
  if (/(?:^uid|Uid|UserId|^userId|^targetId)$/u.test(name)) return PEOPLE.guest;
  if (!/(?:Id|Key)$/u.test(name)) return undefined;
  if (name === "planId") return "hmp_planSweep00000000001";
  // Twenty letters and digits, like the ids Firestore makes.
  const kind = name.replace(/Id$/u, "").slice(0, 14);
  return `${kind}${"Sweep0000000000000001".slice(kind.length - 20)}`;
}

/** Records whose id joins two others, as the code that reads them forms it. */
const JOINED = {
  eventHostPhotos: ["eventId", "photoId"],
  eventSuccessAssignmentDrafts: ["eventId", "moduleId"],
  eventSuccessAssignments: ["eventId", "moduleId"],
  organizerEventSuccessLayouts: ["organizerId", "layoutId"],
  organizerEventVenues: ["organizerId", "venueId"],
  programGuestIds: ["programId", "guestId"],
  programHampers: ["programId", "hotelId"],
  programPhotos: ["programId", "photoId"],
  programVendorBills: ["programId", "vendorId"],
  programWhatsappCannedReplies: ["programId", "cannedReplyId"],
  programWhatsappThreads: ["programId", "householdId"],
  programFunctionGuests: ["functionId", "guestId"],
  eventBookings: ["eventId", "uid"],
  savedEvents: ["uid", "eventId"],
  organizerFollows: ["organizerId", "uid"],
  organizerTeamMemberships: ["organizerId", "hostUid"],
  eventPrivateAccess: ["eventId"],
};

/** Values a field must have to mean anything, by name. */
function sensible(name) {
  if (/time_?zone$/iu.test(name)) return "Asia/Kolkata";
  if (/marketId$/iu.test(name)) return "in-mp-indore";
  if (/cityId$/iu.test(name)) return "in-indore";
  if (/^(?:city|citySlug|location)$/u.test(name)) return "indore";
  if (/currency$/iu.test(name)) return "INR";
  if (/country(?:Code)?$/iu.test(name)) return "IN";
  if (/locale$/iu.test(name)) return "en-IN";
  // Times and dates kept as text.
  if (/^(?:start|end|starts|ends)(?:Time|At)$/u.test(name)) return new Date(Date.now() + 7 * 86_400_000).toISOString();
  if (/^date$/u.test(name)) return new Date(Date.now() + 7 * 86_400_000).toISOString().slice(0, 10);
  if (/dateOfBirth|birthDate/iu.test(name)) return "1996-05-04";
  if (/^termsVersion$/u.test(name)) return "2026-01-01";
  if (/^legacyPaths?$/u.test(name)) return "/organizers/sample-organizer/";
  if (/^(?:canonicalPath|pagePath|submittedFromPath)$/u.test(name)) return "/organizers/indore/sample-organizer/";
  if (/^fileName$/u.test(name)) return "sample.csv";
  if (/^contentType$|^mimeType$/u.test(name)) return "image/jpeg";
  return undefined;
}

const INVITE_TOKEN = "sampleInviteTokenForTheSweep0001";
const INVITE_HASH = createHash("sha256").update(INVITE_TOKEN).digest("hex");
const YEAR = 365 * 86_400_000;

/** Fields whose value decides whether the world hangs together. */
const FACTS = {
  organizers: () => ({hostUserId: PEOPLE.owner, ownerUserId: PEOPLE.owner, hostUserIds: [PEOPLE.owner, PEOPLE.host],
    // A host who may do everything the owner can hand out.
    hostPermissions: {[PEOPLE.host]: [...ORGANIZER_PERMISSIONS]}, hostAgentPermissions: null,
    status: "active", archived: false, archivedAt: null, archiveReason: null, name: "Sample Organizer"}),
  events: () => ({status: "active", publicationState: "published", cancelledAt: null, cancellationReason: null,
    name: "Sample Evening", hostUserId: PEOPLE.owner}),
  eventSuccessPlans: () => ({selectedModuleIds: ["compatibility_questionnaire", "contextual_openers", "decomposed_feedback",
    "first_hello_check_in", "guided_rotations", "micro_pods", "wingman_requests"]}),
  // One approved message with the two parts every text message needs.
  eventAssistanceSmsSenders: (now) => ({status: "ready",
    activation: {useCaseApprovalId: "useCaseApproval00001", senderApprovalId: "senderApproval000001",
      approvedAt: now.getTime() - 86_400_000, validUntil: now.getTime() + YEAR},
    quote: {revision: 1, currency: "INR", maxMicrosPerSegment: 200_000, validUntil: now.getTime() + YEAR},
    templates: [{templateId: "template000000000001", revision: 1, purpose: "joiningUpdate", dltTemplateId: "1000000000000000001",
      status: "approved", parts: [{kind: "variable", name: "instruction", maxCharacters: 120}, {kind: "literal", text: " "},
        {kind: "variable", name: "responseUrl", maxCharacters: 120}]}]}),
  eventInviteLinkSecrets: () => ({token: INVITE_TOKEN, tokenHash: INVITE_HASH}),
  eventInviteLinks: () => ({tokenHash: INVITE_HASH}),
  moneyIssueResolutions: () => ({issueId: "payments:payment0000000000001"}),
  organizerForms: () => ({submittedResponseCount: 5}),
  organizerSenderConnections: () => ({disconnectedAt: null,
    secretVersionResource: `projects/${process.env.GCLOUD_PROJECT ?? "sample"}/secrets/ORGANIZER_WHATSAPP_ACCESS_TOKENS/versions/1`}),
  supportConversations: () => ({contactAddress: PHONES.guest}),
  users: () => ({uid: PEOPLE.guest, phoneNumber: PHONES.guest, profileComplete: true}),
};

/** Sets a record's facts, except where that breaks its contract or [keep]. */
function applyFacts(contract, value, now, keep = []) {
  for (const [key, fact] of Object.entries(FACTS[contract.collection]?.(now) ?? {})) {
    if (keep.includes(key)) continue;
    const kept = value[key];
    const had = key in value;
    value[key] = fact;
    if (failures(contract.schema, value).length) {
      if (had) value[key] = kept;
      else delete value[key];
    }
  }
}

/** Records that mean "no longer": a healthy world starts without them. */
const ABSENT = new Set(["deletedUsers", "blocks", "accountSafetyStates", "accountSafetyActions", "rateLimits"]);

function recordContracts() {
  const directory = path.join(ROOT, "contracts/firestore");
  const inlined = require("./contractRegistry.cjs").schemas();
  return fs.readdirSync(directory).filter((file) => file.endsWith(".json")).sort().map((file) => {
    const source = JSON.parse(fs.readFileSync(path.join(directory, file), "utf8"));
    return contractOf(file, source, inlined.get(source.title) ?? source);
  });
}

/** What the operations contracts say about the records they own (runs, work items, leases, receipts). */
function operationContracts() {
  const directory = path.join(ROOT, "contracts/operations");
  const read = (file) => JSON.parse(fs.readFileSync(path.join(directory, file), "utf8"));
  const shared = read("common.schema.json").definitions;
  const inlined = require("./contractRegistry.cjs").schemas();
  // The shared file names its own definitions without saying which file they are in.
  const inline = (node, inShared = false) => {
    if (Array.isArray(node)) return node.map((entry) => inline(entry, inShared));
    if (!node || typeof node !== "object") return node;
    const name = typeof node.$ref === "string" && node.$ref.split(inShared ? "#/definitions/" : "common.schema.json#/definitions/")[1];
    if (name) return inline(shared[name], true);
    return Object.fromEntries(Object.entries(node).map(([key, value]) => [key, inline(value, inShared)]));
  };
  return fs.readdirSync(directory).filter((file) => file.endsWith(".json")).sort().map((file) => [file, read(file)])
    .filter(([, source]) => source["x-firestore-path"]).map(([file, source]) => contractOf(file, source, inlined.get(source.title) ?? inline(source)));
}

const contractOf = (file, source, schema) => ({file, title: source.title, path: source["x-firestore-path"], idField: source["x-document-id-field"],
  collection: source["x-firestore-collection"], schema});

const bind = (name, schema) => {
  if (schema.type && ![schema.type].flat().includes("string")) return undefined;
  if (schema.enum || "const" in schema) return undefined;
  return sensible(name) ?? idFor(name);
};

/**
 * One record of every kind. [optional] "all" fills every field a contract
 * allows; "none" leaves out what it does not require, as older records do.
 */
function records({now, optional, timestamp}) {
  const built = [];
  const refused = [];
  for (const contract of recordContracts()) {
    if (ABSENT.has(contract.collection) || /(?:Locks?|Tombstones?|Suppressions?)$/u.test(contract.collection ?? "")) continue;
    let documentPath = contract.path.replace(/\{([^}]+)\}/gu, (_, name) => idFor(name) ?? "entrySweep0000000001");
    if (JOINED[contract.collection]) {
      documentPath = `${contract.collection}/${JOINED[contract.collection].map((name) =>
        name === "hostUid" ? PEOPLE.host : idFor(name)).join("_")}`;
    }
    if (/[^\w\-/.:+]/u.test(documentPath)) {
      refused.push(`${contract.title}: path ${contract.path}`);
      continue;
    }
    const attempt = (chosen) => {
      const value = build(contract.schema, {bind, optional: chosen, now});
      const id = documentPath.split("/").at(-1);
      if (contract.idField && contract.idField in value && typeof value[contract.idField] === "string") {
        const kept = value[contract.idField];
        value[contract.idField] = id;
        if (failures(contract.schema, value).length) value[contract.idField] = kept;
      }
      applyFacts(contract, value, now);
      const [wrong] = failures(contract.schema, value);
      if (wrong) throw new Error(`${wrong.instancePath} ${wrong.message}`);
      return value;
    };
    let value;
    try {
      value = attempt(optional);
    } catch (full) {
      // Some optional fields exclude each other: start from what a record
      // must have, and add each of the others that fits.
      try {
        const fits = new Set();
        value = attempt(fits);
        for (const name of optional === "all" ? Object.keys(contract.schema.properties ?? {}) : []) {
          if (name in value) continue;
          try {
            value = attempt(new Set([...fits, name]));
            fits.add(name);
          } catch {
            // Left out.
          }
        }
      } catch {
        refused.push(`${contract.title}: ${full.message}`);
        continue;
      }
    }
    built.push({path: documentPath, contract, plain: value, data: hydrate(value, timestamp)});
  }
  // The other people have accounts as well, so nobody fails for lacking one.
  const profile = built.find(({path: at}) => at === `users/${PEOPLE.guest}`);
  if (profile) {
    for (const [role, uid] of Object.entries(PEOPLE)) {
      if (role === "guest") continue;
      const data = {...profile.data, phoneNumber: PHONES[role]};
      if ("uid" in data) data.uid = uid;
      built.push({path: `users/${uid}`, contract: profile.contract, plain: written(data), data});
    }
  }
  // One collection, two kinds of record: a program's function is an event too.
  const events = recordContracts().find(({collection}) => collection === "events");
  built.push(programFunction(events, {now, optional, timestamp}));
  return {built, refused};
}

/** The program's function, from the contracts' own example of one. */
function programFunction(contract, {now, optional, timestamp}) {
  const plain = JSON.parse(fs.readFileSync(path.join(ROOT, "contracts/fixtures/valid/event_program_doc.json"), "utf8"));
  const seconds = Math.floor(now.getTime() / 1000);
  Object.assign(plain, {organizerId: idFor("organizerId"), programId: idFor("programId"),
    startTime: {_seconds: seconds + 7 * 86_400, _nanoseconds: 0}, endTime: {_seconds: seconds + 7 * 86_400 + 14_400, _nanoseconds: 0}});
  // Calls say they last saw revision 1, as every other sample record is.
  plain.programDetails.revision = 1;
  if (optional === "none") {
    for (const part of [plain.programDetails, plain]) {
      for (const [key, value] of Object.entries(part)) {
        delete part[key];
        if (failures(contract.schema, plain).length) part[key] = value;
      }
    }
  }
  const [wrong] = failures(contract.schema, plain);
  if (wrong) throw new Error(`The sample function: ${wrong.instancePath} ${wrong.message}`);
  return {path: `events/${idFor("functionId")}`, contract, plain, data: hydrate(plain, timestamp)};
}

/** Turns the contracts' written form of a time into a Firestore time. */
function hydrate(value, timestamp) {
  if (Array.isArray(value)) return value.map((entry) => hydrate(entry, timestamp));
  if (!value || typeof value !== "object") return value;
  if ("_seconds" in value && "_nanoseconds" in value) return timestamp(value._seconds, value._nanoseconds);
  return Object.fromEntries(Object.entries(value).map(([key, entry]) => [key, hydrate(entry, timestamp)]));
}

/** The reverse, so a stored record can be checked against its contract. */
function written(value) {
  if (Array.isArray(value)) return value.map(written);
  if (!value || typeof value !== "object") return value;
  if (typeof value.toMillis === "function" && "seconds" in value) return {_seconds: value.seconds, _nanoseconds: value.nanoseconds};
  if (Buffer.isBuffer(value)) return value.toString("base64");
  if (typeof value.path === "string" && value.firestore) return value.path;
  return Object.fromEntries(Object.entries(value).map(([key, entry]) => [key, written(entry)]));
}

/** The contracts a document at [documentPath] may follow. */
function contractsAt(contracts, documentPath) {
  const parts = documentPath.split("/");
  return contracts.filter(({path: pattern}) => {
    const wanted = pattern.split("/");
    return wanted.length === parts.length && wanted.every((part, index) => part.startsWith("{") || part === parts[index]);
  });
}

module.exports = {PEOPLE, PHONES, applyFacts, bind, contractsAt, hydrate, idFor, operationContracts, recordContracts, records, written};
