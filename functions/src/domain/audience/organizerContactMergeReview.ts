import {createHash} from "crypto";
import * as admin from "firebase-admin";
import {CallableRequest, HttpsError} from "firebase-functions/v2/https";
import {requireAuth} from "../../platform/access/auth";
import type {
  OrganizerContactDocument,
  OrganizerContactIdentityClaimDocument,
  OrganizerContactIdentityLinkDocument,
  OrganizerContactMergeReviewDecisionDocument,
} from "../../platform/generated/firestoreAdminTypes";
import type {ListOrganizerContactMergeCandidatesCallableResponse} from
  "../../platform/generated/listOrganizerContactMergeCandidatesCallableResponse";
import type {ReviewOrganizerContactMergeCandidateCallablePayload} from
  "../../platform/generated/reviewOrganizerContactMergeCandidateCallablePayload";
import type {ReviewOrganizerContactMergeCandidateCallableResponse} from
  "../../platform/generated/reviewOrganizerContactMergeCandidateCallableResponse";
import {
  validateReviewOrganizerContactMergeCandidateCallablePayload,
} from
  "../../platform/generated/validators/reviewOrganizerContactMergeCandidateInput";
import {requireOrganizerManager} from
  "../../platform/access/organizerManagerAuthority";
import {checkRateLimit} from "../../platform/callables/rateLimit";
import {validateCallableWithAjv} from "../../platform/callables/validation";
import {organizerManagers} from "../../platform/callables/policies";
import {callableWithLimits} from "../../platform/callables/callable";
import {readRecord, readRecordIfAny} from
  "../../platform/records/checkedReads";
import {validateOrganizerContactDocument} from
  "../../platform/generated/validators/organizerContactDocument";
import {validateOrganizerContactIdentityClaimDocument} from
  "../../platform/generated/validators/organizerContactIdentityClaimDocument";
import {validateOrganizerContactIdentityLinkDocument} from
  "../../platform/generated/validators/organizerContactIdentityLinkDocument";
import {validateOrganizerContactMergeReviewDecisionDocument} from
  "../../platform/generated/validators/organizerContactMergeReviewDecisionDocument";

const maxClaimScan = 200;
const maxLinkScan = 500;
const maxCandidateScan = 200;

type Candidate =
  ListOrganizerContactMergeCandidatesCallableResponse["candidates"][number];
type MatchKind = Candidate["matchKinds"][number];
type SourceKind = Candidate["sourceKinds"][number];

interface MergeReviewDeps {
  firestore: () => FirebaseFirestore.Firestore;
  now: () => FirebaseFirestore.Timestamp;
  checkRateLimit: typeof checkRateLimit;
}

const defaultDeps: MergeReviewDeps = {
  firestore: () => admin.firestore(),
  now: () => admin.firestore.Timestamp.now(),
  checkRateLimit,
};

export interface CandidateSeed {
  candidateId: string;
  contactIds: [string, string];
  matchKinds: Set<MatchKind>;
  identityHashes: Set<string>;
  confidence: Candidate["confidence"];
  updatedAtMillis: number;
}

/** Stores or reverses a durable different-people decision for one real pair. */
export async function reviewOrganizerContactMergeCandidateHandler(
  request: CallableRequest<unknown>,
  deps: MergeReviewDeps = defaultDeps
): Promise<ReviewOrganizerContactMergeCandidateCallableResponse> {
  const actorUid = requireAuth(request);
  const data = validateCallableWithAjv<
    ReviewOrganizerContactMergeCandidateCallablePayload
  >(
    request,
    validateReviewOrganizerContactMergeCandidateCallablePayload,
    normalizeReviewPayload
  );
  const contactIds = sortedPair(data.contactIds);
  const candidateId = organizerContactMergeCandidateId(
    data.organizerId,
    contactIds
  );
  if (candidateId !== data.candidateId) {
    throw new HttpsError("invalid-argument", "Merge candidate id is invalid.");
  }
  const db = deps.firestore();
  await deps.checkRateLimit(
    db,
    actorUid,
    "reviewOrganizerContactMergeCandidate",
    {maxRequests: 30, windowMs: 60 * 1000}
  );
  await requireOrganizerManager({db, organizerId: data.organizerId, actorUid, need: "contacts"});
  await assertActiveContacts(db, data.organizerId, contactIds);
  if (!await candidatePairExists(db, data.organizerId, contactIds)) {
    throw new HttpsError(
      "failed-precondition",
      "This verified duplicate candidate is no longer available."
    );
  }

  const decisionRef = db.collection("organizerContactMergeReviewDecisions")
    .doc(candidateId);
  return db.runTransaction(async (tx) => {
    const snapshot = await tx.get(decisionRef);
    const existing = readRecordIfAny(snapshot,
      validateOrganizerContactMergeReviewDecisionDocument);
    const now = deps.now();
    const decision = nextMergeReviewDecision({
      candidateId,
      organizerId: data.organizerId,
      contactIds,
      actorUid,
      requestedState: data.decision,
      expectedRevision: data.expectedRevision,
      existing,
      now,
    });
    tx.set(decisionRef, decision);
    return {
      organizerId: data.organizerId,
      candidateId,
      decisionState: decision.state,
      revision: decision.revision,
    };
  });
}

/** Applies the revision and same-manager rules for a durable pair decision. */
export function nextMergeReviewDecision(params: {
  candidateId: string;
  organizerId: string;
  contactIds: [string, string];
  actorUid: string;
  requestedState: "differentPeople" | "reopen";
  expectedRevision: number | null;
  existing: OrganizerContactMergeReviewDecisionDocument | undefined;
  now: FirebaseFirestore.Timestamp;
}): OrganizerContactMergeReviewDecisionDocument {
  if (params.existing &&
      (params.existing.organizerId !== params.organizerId ||
       !samePair(params.existing.contactIds, params.contactIds))) {
    throw new HttpsError("already-exists", "Review decision id is in use.");
  }
  if ((params.existing?.revision ?? null) !== params.expectedRevision) {
    throw new HttpsError(
      "aborted",
      "This duplicate review changed. Refresh and try again."
    );
  }
  if (params.requestedState === "reopen") {
    if (!params.existing || params.existing.state !== "differentPeople") {
      throw new HttpsError(
        "failed-precondition",
        "This duplicate review is not dismissed."
      );
    }
    if (params.existing.reviewedByUid !== params.actorUid) {
      throw new HttpsError(
        "permission-denied",
        "Only the manager who made this decision can reverse it."
      );
    }
    return {
      ...params.existing,
      state: "reopened",
      reopenedByUid: params.actorUid,
      reopenedAt: params.now,
      revision: nextRevision(params.existing.revision, params.now),
      updatedAt: params.now,
    };
  }
  return {
    schemaVersion: 1,
    decisionId: params.candidateId,
    organizerId: params.organizerId,
    contactIds: params.contactIds,
    state: "differentPeople",
    reviewedByUid: params.actorUid,
    reviewedAt: params.now,
    reopenedByUid: null,
    reopenedAt: null,
    revision: nextRevision(params.existing?.revision ?? 0, params.now),
    updatedAt: params.now,
  };
}

/** Builds deterministic pairs only from verified conflicted claims. */
export function verifiedCandidateSeeds(
  organizerId: string,
  claims: Array<{id: string; data: OrganizerContactIdentityClaimDocument}>
): CandidateSeed[] {
  const byId = new Map<string, CandidateSeed>();
  for (const claim of claims) {
    if (claim.data.organizerId !== organizerId ||
        claim.data.state !== "conflicted") continue;
    const contactIds = [...new Set([
      claim.data.verifiedContactId,
      ...claim.data.conflictingContactIds,
    ])].sort();
    for (let left = 0; left < contactIds.length; left += 1) {
      for (let right = left + 1; right < contactIds.length; right += 1) {
        const pair: [string, string] = [contactIds[left], contactIds[right]];
        const candidateId = organizerContactMergeCandidateId(
          organizerId,
          pair
        );
        const existing = byId.get(candidateId);
        const updatedAtMillis = claim.data.updatedAt.toMillis();
        const seed = existing ?? {
          candidateId,
          contactIds: pair,
          matchKinds: new Set<MatchKind>(),
          identityHashes: new Set<string>(),
          confidence: "verified",
          updatedAtMillis,
        };
        seed.matchKinds.add(
          claim.data.kind === "uid" ? "sameVerifiedUid" : "sameVerifiedPhone"
        );
        seed.identityHashes.add(claim.data.identityHash);
        seed.updatedAtMillis = Math.max(seed.updatedAtMillis, updatedAtMillis);
        byId.set(candidateId, seed);
        if (byId.size > maxCandidateScan) break;
      }
      if (byId.size > maxCandidateScan) break;
    }
    if (byId.size > maxCandidateScan) break;
  }
  return [...byId.values()].sort(compareSeeds);
}

/** Builds proposed pairs only from exact unverified phone or email hashes. */
export function proposedCandidateSeeds(
  organizerId: string,
  links: Array<{id: string; data: OrganizerContactIdentityLinkDocument}>
): CandidateSeed[] {
  const grouped = new Map<string, Array<{
    contactId: string;
    identityHash: string;
    kind: "phone" | "email";
    updatedAtMillis: number;
  }>>();
  for (const link of links) {
    if (link.data.organizerId !== organizerId ||
        link.data.confidence !== "proposed" ||
        (link.data.kind !== "phone" && link.data.kind !== "email")) continue;
    const key = `${link.data.kind}|${link.data.identityHash}`;
    const group = grouped.get(key) ?? [];
    group.push({
      contactId: link.data.contactId,
      identityHash: link.data.identityHash,
      kind: link.data.kind,
      updatedAtMillis: link.data.updatedAt.toMillis(),
    });
    grouped.set(key, group);
  }
  const seeds: CandidateSeed[] = [];
  for (const group of grouped.values()) {
    const contactIds = [...new Set(group.map((link) => link.contactId))].sort();
    if (contactIds.length < 2) continue;
    for (let left = 0; left < contactIds.length; left += 1) {
      for (let right = left + 1; right < contactIds.length; right += 1) {
        seeds.push({
          candidateId: organizerContactMergeCandidateId(
            organizerId,
            [contactIds[left], contactIds[right]]
          ),
          contactIds: [contactIds[left], contactIds[right]],
          matchKinds: new Set([group[0].kind === "phone" ?
            "sameImportedPhone" : "sameEmail"]),
          identityHashes: new Set([group[0].identityHash]),
          confidence: "proposed",
          updatedAtMillis: Math.max(...group.map((link) =>
            link.updatedAtMillis)),
        });
        if (seeds.length > maxCandidateScan) break;
      }
      if (seeds.length > maxCandidateScan) break;
    }
    if (seeds.length > maxCandidateScan) break;
  }
  return mergeCandidateSeeds(seeds);
}

function mergeCandidateSeeds(seeds: CandidateSeed[]): CandidateSeed[] {
  const byId = new Map<string, CandidateSeed>();
  for (const seed of seeds) {
    const existing = byId.get(seed.candidateId);
    if (!existing) {
      byId.set(seed.candidateId, seed);
      continue;
    }
    for (const kind of seed.matchKinds) existing.matchKinds.add(kind);
    for (const hash of seed.identityHashes) existing.identityHashes.add(hash);
    if (seed.confidence === "verified") existing.confidence = "verified";
    existing.updatedAtMillis = Math.max(
      existing.updatedAtMillis,
      seed.updatedAtMillis
    );
  }
  return [...byId.values()].sort(compareSeeds);
}

/** Deterministic pair id shared by the pair's view and its review. */
export function organizerContactMergeCandidateId(
  organizerId: string,
  contactIds: readonly string[]
): string {
  const pair = sortedPair(contactIds);
  return `ocmc_${createHash("sha256")
    .update(`${organizerId}|${pair[0]}|${pair[1]}`)
    .digest("hex").slice(0, 48)}`;
}

/**
 * One candidate pair with its evidence, as hostContactMergeCandidateViews
 * holds it. Whether a dismissed pair can be reopened depends on the reader.
 * @param {object} params The seed and the facts read for it.
 * @return {Omit<Candidate, "canReopen">} The candidate row.
 */
export function mergeCandidateRow(params: {
  organizerId: string;
  seed: CandidateSeed;
  contacts: ReadonlyMap<string, OrganizerContactDocument>;
  events: ReadonlyMap<string, ReadonlySet<string>>;
  supportingLinks: readonly OrganizerContactIdentityLinkDocument[];
  decision: OrganizerContactMergeReviewDecisionDocument | undefined;
}): Omit<Candidate, "canReopen"> {
  const {seed} = params;
  const left = params.contacts.get(seed.contactIds[0])!;
  const right = params.contacts.get(seed.contactIds[1])!;
  const leftEvents = params.events.get(seed.contactIds[0]) ??
    new Set<string>();
  const rightEvents = params.events.get(seed.contactIds[1]) ??
    new Set<string>();
  const sharedEventIds = [...leftEvents]
    .filter((eventId) => rightEvents.has(eventId))
    .sort();
  const supportingLinks = params.supportingLinks.filter((link) =>
    seed.identityHashes.has(link.identityHash) &&
    seed.contactIds.includes(link.contactId)
  );
  const sourceKinds = new Set<SourceKind>([
    left.primarySource,
    right.primarySource,
    ...supportingLinks.map((link) => link.source),
  ]);
  const decision = params.decision;
  const validDecision = decision?.organizerId === params.organizerId &&
    samePair(decision.contactIds, seed.contactIds) ? decision : undefined;
  return {
    candidateId: seed.candidateId,
    contacts: seed.contactIds.map((contactId) => {
      const contact = params.contacts.get(contactId)!;
      return {
        contactId,
        displayName: contact.displayNameOverride ?? contact.displayName,
        phoneE164: contact.phoneE164,
        email: contact.email,
        linkedAccount: contact.linkedUid !== null,
        primarySource: contact.primarySource,
        revision: contact.revision,
      };
    }),
    matchKinds: [...seed.matchKinds].sort(),
    confidence: seed.confidence,
    sourceKinds: [...sourceKinds].sort(),
    sharedEventIds: sharedEventIds.slice(0, 20),
    sharedEventCount: sharedEventIds.length,
    updatedAtMillis: seed.updatedAtMillis,
    decisionState: validDecision?.state ?? "none",
    decisionRevision: validDecision?.revision ?? null,
  };
}

async function assertActiveContacts(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  contactIds: [string, string]
): Promise<void> {
  const snapshots = await Promise.all(contactIds.map((contactId) =>
    db.collection("organizerContacts").doc(contactId).get()
  ));
  for (const snapshot of snapshots) {
    const contact = readRecordIfAny(snapshot,
      validateOrganizerContactDocument);
    if (!contact || contact.organizerId !== organizerId ||
        contact.deletedAt !== null || contact.hiddenAt != null ||
        contact.identityState === "merged") {
      throw new HttpsError("not-found", "Audience contact not found.");
    }
  }
}

async function candidatePairExists(
  db: FirebaseFirestore.Firestore,
  organizerId: string,
  contactIds: [string, string]
): Promise<boolean> {
  const [claimSnapshot, linkSnapshot] = await Promise.all([
    db.collection("organizerContactIdentityClaims")
      .where("organizerId", "==", organizerId)
      .where("state", "==", "conflicted")
      .orderBy("updatedAt", "desc")
      .orderBy(admin.firestore.FieldPath.documentId(), "desc")
      .limit(maxClaimScan + 1)
      .get(),
    db.collection("organizerContactIdentityLinks")
      .where("organizerId", "==", organizerId)
      .where("confidence", "==", "proposed")
      .orderBy("updatedAt", "desc")
      .orderBy(admin.firestore.FieldPath.documentId(), "desc")
      .limit(maxLinkScan + 1)
      .get(),
  ]);
  const verified = claimSnapshot.docs.some((document) => {
    const claim = readRecord(document,
      validateOrganizerContactIdentityClaimDocument);
    const candidates = new Set([
      claim.verifiedContactId,
      ...claim.conflictingContactIds,
    ]);
    return contactIds.every((contactId) => candidates.has(contactId));
  });
  if (verified) return true;
  return proposedCandidateSeeds(
    organizerId,
    linkSnapshot.docs.map((document) => ({
      id: document.id,
      data: readRecord(document,
        validateOrganizerContactIdentityLinkDocument),
    }))
  ).some((seed) => samePair(seed.contactIds, contactIds));
}

function compareSeeds(left: CandidateSeed, right: CandidateSeed): number {
  if (left.updatedAtMillis !== right.updatedAtMillis) {
    return right.updatedAtMillis - left.updatedAtMillis;
  }
  return right.candidateId.localeCompare(left.candidateId);
}

function sortedPair(contactIds: readonly string[]): [string, string] {
  if (contactIds.length !== 2 || contactIds[0] === contactIds[1] ||
      contactIds.some((contactId) => !contactId || contactId.includes("/"))) {
    throw new HttpsError("invalid-argument", "Contact pair is invalid.");
  }
  return [...contactIds].sort() as [string, string];
}

function samePair(
  left: readonly string[],
  right: readonly string[]
): boolean {
  const leftPair = [...left].sort();
  const rightPair = [...right].sort();
  return leftPair.length === 2 && rightPair.length === 2 &&
    leftPair[0] === rightPair[0] && leftPair[1] === rightPair[1];
}

function nextRevision(
  current: number,
  now: FirebaseFirestore.Timestamp
): number {
  return Math.max(current + 1, now.toMillis(), 1);
}

function normalizeReviewPayload(value: unknown): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) return value;
  const normalized = normalizePayloadStrings(
    value,
    ["organizerId", "candidateId"]
  ) as Record<string, unknown>;
  if (Array.isArray(normalized.contactIds)) {
    normalized.contactIds = normalized.contactIds.map((contactId) =>
      typeof contactId === "string" ? contactId.trim() : contactId
    );
  }
  return normalized;
}

function normalizePayloadStrings(
  value: unknown,
  fields: string[]
): unknown {
  if (!value || typeof value !== "object" || Array.isArray(value)) return value;
  const input = {...value} as Record<string, unknown>;
  for (const field of fields) {
    if (typeof input[field] === "string") input[field] = input[field].trim();
  }
  return input;
}

export const reviewOrganizerContactMergeCandidate = callableWithLimits(
  {timeoutSeconds: 60, maxInstances: 10},
  {
    name: "reviewOrganizerContactMergeCandidate",
    policy: organizerManagers,
    input: validateReviewOrganizerContactMergeCandidateCallablePayload,
    handler: (request) => reviewOrganizerContactMergeCandidateHandler(request),
  },
);
