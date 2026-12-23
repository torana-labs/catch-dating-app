import {Timestamp} from "firebase-admin/firestore";
import {AGENT_OAUTH_DOOR} from "./door";
import type {AgentReadMeter} from "./readKit";
import {AgentDoorRefusal, AgentRateRefusal} from "./refusal";

// What one connection may use (README.md, Limits). They slow bulk copying;
// they never keep an organizer from their own data, because an export file
// holds everyone at once.

export const CALLS_PER_MINUTE = 60;
export const PEOPLE_PER_DAY = 5000;
export const EXPORTS_PER_DAY = 10;
/** Below this many people a day, reading everyone twice isn't unusual. */
export const UNUSUAL_FLOOR = 200;

const DAY_MS = 24 * 60 * 60 * 1000;

interface LimitDeps {
  db: FirebaseFirestore.Firestore;
  now(): Date;
}

type Kind = "call" | "people" | "export";

/** The UTC day a daily limit counts in, such as 20261223. */
const dayOf = (now: Date) => now.toISOString().slice(0, 10).replace(/-/gu, "");

function budgetRef(deps: LimitDeps, kind: Kind, familyId: string, now: Date) {
  const window = kind === "call" ? `m_${Math.floor(now.getTime() / 60_000)}` :
    `d_${dayOf(now)}`;
  return deps.db.collection(AGENT_OAUTH_DOOR.collections.budgets)
    .doc(`${kind}_${familyId}_${window}`);
}

/** Adds to one counter, or refuses when that would pass its limit. */
async function charge(deps: LimitDeps, kind: Kind, familyId: string,
  amount: number, limit: number, refusal: AgentDoorRefusal):
  Promise<{before: number; after: number}> {
  const now = deps.now();
  const ref = budgetRef(deps, kind, familyId, now);
  return deps.db.runTransaction(async (tx) => {
    const before = Number((await tx.get(ref)).data()?.count ?? 0);
    const after = before + amount;
    if (after > limit) throw refusal;
    tx.set(ref, {schemaVersion: 1,
      classification: AGENT_OAUTH_DOOR.classification, budgetId: ref.id,
      windowKind: kind === "call" ? "minute" : "day", count: after,
      expiresAt: Timestamp.fromMillis(now.getTime() +
        (kind === "call" ? 120_000 : 2 * DAY_MS))});
    return {before, after};
  });
}

export async function chargeCall(deps: LimitDeps, familyId: string):
  Promise<void> {
  await charge(deps, "call", familyId, 1, CALLS_PER_MINUTE,
    new AgentRateRefusal("Too many calls. Try again in a minute."));
}

/** People and files one connection has used today, for its owner to see. */
export async function usedToday(deps: LimitDeps, familyId: string):
  Promise<{people: number; exports: number}> {
  const now = deps.now();
  const [people, exports] = await Promise.all((["people", "export"] as const)
    .map(async (kind) => Number((await budgetRef(deps, kind, familyId, now)
      .get()).data()?.count ?? 0)));
  return {people, exports};
}

/**
 * The meter one read counts against. `unusual` runs once a day, when the
 * connection has read more people than the organizer has contacts.
 */
export function readMeter(deps: LimitDeps, params: {familyId: string;
  organizerId: string; unusual: (people: number) => Promise<void>}):
  {meter: AgentReadMeter; used: {people: number; files: number}} {
  const used = {people: 0, files: 0};
  return {used, meter: {
    people: async (count) => {
      if (count < 1) return;
      const {before, after} = await charge(deps, "people", params.familyId,
        count, PEOPLE_PER_DAY, new AgentDoorRefusal(
          `This agent has read ${PEOPLE_PER_DAY} people today, the daily ` +
          "limit. people_export gives everyone in one file."));
      used.people += count;
      const contacts = Number((await deps.db
        .collection("organizerAudienceSummaries").doc(params.organizerId)
        .get()).data()?.contactCount ?? 0);
      const usual = Math.max(contacts, UNUSUAL_FLOOR);
      if (before <= usual && after > usual) await params.unusual(after);
    },
    exportFile: async () => {
      await charge(deps, "export", params.familyId, 1, EXPORTS_PER_DAY,
        new AgentDoorRefusal(`This agent has made ${EXPORTS_PER_DAY} ` +
          "export files today, the daily limit. Try again tomorrow."));
      used.files += 1;
    },
  }};
}
