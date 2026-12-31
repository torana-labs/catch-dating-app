import Ajv from "ajv";
import {createHash} from "node:crypto";
import {HttpsError} from "firebase-functions/v2/https";
import type {SalesPrincipal} from "./types";

interface Rule {
  ruleId: string;
  claimKey: string;
  sourceTypes: string[];
  confidence: string[];
  minimumCount: number;
  distinctSignalIds: boolean;
  distinctSourceRoots: boolean;
  maxAgeDays: number | null;
  /** Only evidence with one of these private signal ids counts. */
  signalIds?: string[];
  /** Inferred evidence (an estimate, a guess) doesn't count. */
  observedOnly?: boolean;
}

/**
 * Current evidence matching a hold puts the Sales account on hold, so the
 * organizer is never contacted while it stands. Which signals hold is
 * private configuration, like every rule here.
 */
interface Hold {
  holdId: string;
  claimKey: string;
  signalIds: string[];
  confidence: string[];
}

interface QualificationPolicy {
  schemaVersion: 1;
  classification: "sales_private";
  status: "active";
  policyId: string;
  version: string;
  policyHash: string;
  rules: Rule[];
  holds?: Hold[];
  revision?: number;
  updatedAt?: string;
  updatedBy?: string;
}

const id = {
  type: "string",
  minLength: 1,
  maxLength: 96,
  pattern: "^[A-Za-z0-9][A-Za-z0-9._:-]*$",
};
const claimKey = {
  enum: ["identity", "recurrence", "operation", "stack", "other"],
};
const confidence = {
  type: "array",
  minItems: 1,
  maxItems: 3,
  uniqueItems: true,
  items: {enum: ["high", "medium", "low"]},
};
const signalIds = {
  type: "array",
  minItems: 1,
  maxItems: 20,
  uniqueItems: true,
  items: id,
};
const policySchema = {
  type: "object",
  additionalProperties: false,
  required: [
    "schemaVersion",
    "classification",
    "status",
    "policyId",
    "version",
    "policyHash",
    "rules",
  ],
  properties: {
    schemaVersion: {const: 1},
    classification: {const: "sales_private"},
    status: {const: "active"},
    policyId: id,
    version: id,
    policyHash: {type: "string", pattern: "^[a-f0-9]{64}$"},
    rules: {
      type: "array",
      minItems: 1,
      maxItems: 8,
      items: {
        type: "object",
        additionalProperties: false,
        required: [
          "ruleId",
          "claimKey",
          "sourceTypes",
          "confidence",
          "minimumCount",
          "distinctSignalIds",
          "distinctSourceRoots",
          "maxAgeDays",
        ],
        properties: {
          ruleId: id,
          claimKey,
          sourceTypes: {
            type: "array",
            minItems: 1,
            maxItems: 4,
            uniqueItems: true,
            items: {
              enum: [
                "first_party",
                "public_web",
                "human_note",
                "import_artifact",
              ],
            },
          },
          confidence,
          minimumCount: {type: "integer", minimum: 1, maximum: 5},
          distinctSignalIds: {type: "boolean"},
          distinctSourceRoots: {type: "boolean"},
          maxAgeDays: {type: ["integer", "null"], minimum: 0, maximum: 365},
          signalIds,
          observedOnly: {type: "boolean"},
        },
      },
    },
    holds: {
      type: "array",
      minItems: 1,
      maxItems: 8,
      items: {
        type: "object",
        additionalProperties: false,
        required: ["holdId", "claimKey", "signalIds", "confidence"],
        properties: {
          holdId: id,
          claimKey,
          signalIds,
          confidence,
        },
      },
    },
    // Written by sales.qualification.policy.save; not part of the hash.
    revision: {type: "integer", minimum: 1, maximum: 1_000_000_000},
    updatedAt: {type: "string", minLength: 1, maxLength: 48},
    updatedBy: {type: "string", minLength: 1, maxLength: 180},
  },
};
const rulesSchema = policySchema.properties.rules;
const holdsSchema = policySchema.properties.holds;
/** The part of the policy its owner writes; the server adds the rest. */
export const qualificationPolicyInputSchema = {
  type: "object",
  additionalProperties: false,
  required: ["policyId", "version", "rules"],
  properties: {policyId: id, version: id, rules: rulesSchema,
    holds: holdsSchema},
};
const validate = new Ajv({allErrors: true, strict: true}).compile(
  policySchema,
);

export function qualificationPolicyHash(
  policy: Pick<QualificationPolicy, "policyId" | "version" | "rules"> &
    Pick<Partial<QualificationPolicy>, "holds">,
): string {
  return createHash("sha256")
    .update(
      canonical({
        policyId: policy.policyId,
        version: policy.version,
        rules: policy.rules,
        // Absent for policies written before holds, so their hash is kept.
        ...(policy.holds ? {holds: policy.holds} : {}),
      }),
    )
    .digest("hex");
}

export function readQualificationPolicy(rawPolicy: unknown):
  QualificationPolicy {
  if (!validate(rawPolicy)) {
    throw new HttpsError("failed-precondition",
      "An active versioned qualification policy is required.");
  }
  const policy = rawPolicy as unknown as QualificationPolicy;
  if (new Set(policy.rules.map((rule) => rule.ruleId)).size !==
      policy.rules.length || new Set((policy.holds ?? []).map((hold) =>
    hold.holdId)).size !== (policy.holds ?? []).length ||
      qualificationPolicyHash(policy) !==
      policy.policyHash) {
    throw new HttpsError("failed-precondition",
      "Qualification policy integrity check failed.");
  }
  return policy;
}

/** Shared proof evaluation with a conservative expiry of its witnesses. */
export function evaluateQualification(rawPolicy: unknown,
  organizerId: string, rows: FirebaseFirestore.DocumentData[], now: string): {
    policyId: string; version: string; policyHash: string;
    qualified: boolean; expiresAt: string | null; failedRuleId: string | null;
  } {
  const policy = readQualificationPolicy(rawPolicy);
  if (rows.length > 50) {
    throw new HttpsError("resource-exhausted",
      "Evidence must be curated before qualification.");
  }
  const identity = {policyId: policy.policyId, version: policy.version,
    policyHash: policy.policyHash};
  const nowMs = Date.parse(now);
  const evidence = currentEvidence(organizerId, rows, nowMs);
  let expiry = Infinity;
  for (const rule of policy.rules) {
    const matches = evidence.filter((row) => row.claimKey === rule.claimKey &&
      rule.sourceTypes.includes(row.sourceType) &&
      rule.confidence.includes(row.confidence) &&
      (!rule.signalIds || rule.signalIds.includes(String(row.signalId))) &&
      (!rule.observedOnly || row.basis !== "inferred") &&
      (rule.maxAgeDays === null || nowMs - Date.parse(row.observedAt) <=
        rule.maxAgeDays * 86_400_000));
    const witness = independentWitness(matches, rule, 0, new Set(),
      new Set(), []);
    if (!witness) {
      return {...identity, qualified: false, expiresAt: null,
        failedRuleId: rule.ruleId};
    }
    for (const row of witness) {
      if (row.validThrough) {
        expiry = Math.min(expiry,
          Date.parse(row.validThrough) + 1);
      }
      if (rule.maxAgeDays !== null) {
        expiry = Math.min(expiry,
          Date.parse(row.observedAt) + rule.maxAgeDays * 86_400_000 + 1);
      }
    }
  }
  return {...identity, qualified: true, failedRuleId: null,
    expiresAt: Number.isFinite(expiry) ? new Date(expiry).toISOString() : null};
}

function currentEvidence(organizerId: string,
  rows: FirebaseFirestore.DocumentData[], nowMs: number):
  FirebaseFirestore.DocumentData[] {
  return rows.filter((row) =>
    row.classification === "sales_private" &&
    row.organizerId === organizerId && !row.contactId &&
    typeof row.observedAt === "string" &&
    Number.isFinite(Date.parse(row.observedAt)) &&
    Date.parse(row.observedAt) <= nowMs &&
    (!row.validThrough || Date.parse(row.validThrough) >= nowMs));
}

/** A label the active policy looks for on evidence of one kind. */
export interface PolicySignal {
  claimKey: string;
  signalId: string;
  /** Evidence with this label puts the account on hold. */
  holds: boolean;
}

/**
 * The labels the active policy looks for, so people pick one instead of
 * typing it: a mistyped label would skip a hold without a word. Empty without
 * a valid policy; recording evidence still refuses an invalid one.
 */
export function policySignals(rawPolicy: unknown): PolicySignal[] {
  if (!validate(rawPolicy)) return [];
  const policy = rawPolicy as unknown as QualificationPolicy;
  const signals = new Map<string, PolicySignal>();
  const add = (key: string, ids: string[], holds: boolean) => {
    for (const signalId of ids) {
      const entry = `${key}\u0000${signalId}`;
      signals.set(entry, {claimKey: key, signalId,
        holds: holds || signals.get(entry)?.holds === true});
    }
  };
  for (const rule of policy.rules) {
    add(rule.claimKey, rule.signalIds ?? [], false);
  }
  for (const hold of policy.holds ?? []) {
    add(hold.claimKey, hold.signalIds, true);
  }
  return [...signals.values()];
}

const SOURCE_WORDS: Record<string, string> = {first_party: "first_party",
  public_web: "public_web", human_note: "a note from an employee",
  import_artifact: "an import"};
const either = (values: readonly string[]) => values.join(" or ");

/** One rule in the words an assistant sends evidence with. */
function ruleWords(rule: Rule): string {
  return `${rule.minimumCount} ${rule.claimKey} ${
    rule.minimumCount === 1 ? "item" : "items"}` + [
    rule.signalIds ? `, signalId ${either(rule.signalIds)}` : "",
    `, sourceType ${either(rule.sourceTypes.map((type) =>
      SOURCE_WORDS[type] ?? type))}`,
    `, confidence ${either(rule.confidence)}`,
    rule.observedOnly ? ", seen on the page, not inferred" : "",
    rule.maxAgeDays === null ? "" :
      `, observedAt in the last ${rule.maxAgeDays} days`,
    rule.distinctSignalIds ? ", each with a different signalId" : "",
    rule.distinctSourceRoots ? ", each from a different website" : "",
  ].join("") + ".";
}

export interface EvidenceRules {
  /** Every one of these, or the host doesn't qualify. */
  needs: Array<Omit<Rule, "ruleId"> & {inWords: string}>;
  /** Evidence with one of these labels puts the host on hold. */
  putsOnHold: Array<{claimKey: string; signalIds: string[]}>;
}

/** What evidence has to show, for whoever collects it. */
export function evidenceRules(rawPolicy: unknown): EvidenceRules | null {
  if (!validate(rawPolicy)) return null;
  const policy = rawPolicy as unknown as QualificationPolicy;
  return {needs: policy.rules.map((rule) => ({
    claimKey: rule.claimKey, signalIds: rule.signalIds,
    sourceTypes: rule.sourceTypes, confidence: rule.confidence,
    minimumCount: rule.minimumCount, distinctSignalIds: rule.distinctSignalIds,
    distinctSourceRoots: rule.distinctSourceRoots, maxAgeDays: rule.maxAgeDays,
    observedOnly: rule.observedOnly, inWords: ruleWords(rule)})),
  putsOnHold: (policy.holds ?? []).map(({claimKey, signalIds}) =>
    ({claimKey, signalIds}))};
}

/**
 * Which part of the first unmet rule the evidence misses, and what would meet
 * it. Each test narrows what is left, so the first one that leaves too few
 * is the reason.
 */
export function unmetRule(rawPolicy: unknown, organizerId: string,
  rows: FirebaseFirestore.DocumentData[], now: string):
  {message: string; remedy: string} | null {
  const {failedRuleId} = evaluateQualification(rawPolicy, organizerId, rows,
    now);
  const rule = readQualificationPolicy(rawPolicy).rules
    .find(({ruleId}) => ruleId === failedRuleId);
  if (!rule) return null;
  const nowMs = Date.parse(now);
  const kind = rule.claimKey;
  let left = currentEvidence(organizerId, rows, nowMs);
  const tests: Array<[(row: FirebaseFirestore.DocumentData) => boolean,
    string]> = [
      [(row) => row.claimKey === kind, `there is no current ${kind} evidence`],
      [(row) => rule.signalIds?.includes(String(row.signalId)) ?? true,
        `the ${kind} evidence doesn't have a signalId this rule counts`],
      [(row) => rule.sourceTypes.includes(row.sourceType),
        `the ${kind} evidence has a sourceType this rule doesn't count`],
      [(row) => rule.confidence.includes(row.confidence),
        `the ${kind} evidence isn't confident enough`],
      [(row) => !rule.observedOnly || row.basis !== "inferred",
        `the ${kind} evidence is inferred, not seen`],
      [(row) => rule.maxAgeDays === null ||
      nowMs - Date.parse(row.observedAt) <= rule.maxAgeDays * 86_400_000,
      `the ${kind} evidence is too old`],
    ];
  const remedy = `Send ${ruleWords(rule)}`;
  for (const [test, reason] of tests) {
    left = left.filter(test);
    if (left.length < rule.minimumCount) {
      return {remedy, message: "The evidence doesn't qualify this host yet: " +
        `${left.length ? `only ${left.length} of the ${rule.minimumCount} ` +
          "items it needs count" : reason}.`};
    }
  }
  return {remedy, message: "The evidence doesn't qualify this host yet: the " +
    `${kind} items repeat the same ${rule.distinctSourceRoots ? "website" :
      "signalId"}.`};
}

/** The first hold that current evidence meets, or null. */
export function matchingHold(rawPolicy: unknown, organizerId: string,
  rows: FirebaseFirestore.DocumentData[], now: string):
  {holdId: string; evidenceId: string} | null {
  const policy = readQualificationPolicy(rawPolicy);
  const evidence = currentEvidence(organizerId, rows, Date.parse(now));
  for (const hold of policy.holds ?? []) {
    const row = evidence.find((item) => item.claimKey === hold.claimKey &&
      hold.signalIds.includes(String(item.signalId)) &&
      hold.confidence.includes(item.confidence));
    if (row) return {holdId: hold.holdId, evidenceId: String(row.evidenceId)};
  }
  return null;
}

/**
 * The hold the organizer's current evidence meets, if a policy is set. A
 * missing policy holds nothing; a policy that fails its checks throws.
 */
export async function currentHold(tx: FirebaseFirestore.Transaction,
  db: FirebaseFirestore.Firestore, organizerId: string, now: string,
  extra: FirebaseFirestore.DocumentData[] = []):
  Promise<{holdId: string; evidenceId: string} | null> {
  const policySnap = await tx.get(db.collection("salesSettings")
    .doc("qualificationPolicy"));
  if (!policySnap.exists) return null;
  readQualificationPolicy(policySnap.data());
  const evidenceSnap = await tx.get(db.collection("salesEvidence")
    .where("organizerId", "==", organizerId).limit(51));
  return matchingHold(policySnap.data(), organizerId,
    [...evidenceSnap.docs.map((doc) => doc.data()), ...extra], now);
}

export interface QualificationPolicyInput {
  requestId: string;
  expectedRevision: number;
  policy: Pick<QualificationPolicy, "policyId" | "version" | "rules" | "holds">;
}

/**
 * Saves the private qualification policy and computes its hash. Changed rules
 * need a new version, so every account qualified under the old rules is
 * re-qualified before outreach rather than silently judged by new ones.
 */
export async function saveQualificationPolicy(
  tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore,
  principal: SalesPrincipal, input: QualificationPolicyInput, now: string,
): Promise<Record<string, unknown>> {
  const ref = db.collection("salesSettings").doc("qualificationPolicy");
  const prior = (await tx.get(ref)).data();
  const revision = Number(prior?.revision ?? 0);
  if (revision !== input.expectedRevision) {
    throw new HttpsError("aborted",
      "The qualification policy changed since review.");
  }
  const {policyId, version, rules, holds} = input.policy;
  const policyHash = qualificationPolicyHash({policyId, version, rules,
    ...(holds ? {holds} : {})});
  if (prior?.policyId === policyId && prior?.version === version &&
      prior?.policyHash !== policyHash) {
    throw new HttpsError("invalid-argument",
      "The rules changed, so give the policy a new version.");
  }
  const document = {schemaVersion: 1, classification: "sales_private",
    status: "active", policyId, version, rules, ...(holds ? {holds} : {}),
    policyHash, revision: revision + 1, updatedAt: now,
    updatedBy: principal.uid};
  readQualificationPolicy(document);
  tx.set(ref, document);
  return {policy: {policyId, version, policyHash, revision: revision + 1,
    updatedAt: now, rules: rules.length, holds: holds?.length ?? 0}};
}

export async function assertQualifiedByRuntimePolicy(
  tx: FirebaseFirestore.Transaction, db: FirebaseFirestore.Firestore,
  organizerId: string, now: string,
): Promise<{policyId: string; version: string; policyHash: string}> {
  const policySnap = await tx.get(db.collection("salesSettings")
    .doc("qualificationPolicy"));
  // Validate before spending the evidence read allowance.
  readQualificationPolicy(policySnap.data());
  const evidenceSnap = await tx.get(db.collection("salesEvidence")
    .where("organizerId", "==", organizerId).limit(51));
  const result = evaluateQualification(policySnap.data(), organizerId,
    evidenceSnap.docs.map((doc) => doc.data()), now);
  if (!result.qualified) {
    throw new HttpsError("failed-precondition",
      `Qualification evidence is incomplete for rule ${result.failedRuleId}.`);
  }
  return {policyId: result.policyId, version: result.version,
    policyHash: result.policyHash};
}

function independentWitness(rows: FirebaseFirestore.DocumentData[],
  rule: Rule, index: number, signalIds: Set<string>, roots: Set<string>,
  selected: FirebaseFirestore.DocumentData[]):
  FirebaseFirestore.DocumentData[] | null {
  if (selected.length >= rule.minimumCount) return selected;
  if (index >= rows.length || selected.length + rows.length - index <
      rule.minimumCount) return null;
  const row = rows[index];
  const signal = typeof row.signalId === "string" ? row.signalId : "";
  const root = sourceRoot(row.sourceRef);
  if ((!rule.distinctSignalIds || (signal && !signalIds.has(signal))) &&
      (!rule.distinctSourceRoots || (root && !roots.has(root)))) {
    const nextSignals = new Set(signalIds);
    const nextRoots = new Set(roots);
    nextSignals.add(signal); nextRoots.add(root);
    const witness = independentWitness(rows, rule, index + 1,
      nextSignals, nextRoots, [...selected, row]);
    if (witness) return witness;
  }
  return independentWitness(rows, rule, index + 1, signalIds, roots, selected);
}

function sourceRoot(value: unknown): string {
  if (typeof value !== "string") return "";
  try {
    const url = new URL(value);
    return url.hostname.toLowerCase();
  } catch {
    return value.trim().toLowerCase();
  }
}

function canonical(value: unknown): string {
  if (Array.isArray(value)) return `[${value.map(canonical).join(",")}]`;
  if (value && typeof value === "object") {
    return `{${Object.entries(value)
      .sort(([a], [b]) => a.localeCompare(b))
      .map(([key, child]) => `${JSON.stringify(key)}:${canonical(child)}`)
      .join(",")}}`;
  }
  return JSON.stringify(value);
}
