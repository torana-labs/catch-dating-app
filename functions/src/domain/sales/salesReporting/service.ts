import type {ValidateFunction} from "ajv";
import type {Firestore} from "firebase-admin/firestore";
import {HttpsError} from "firebase-functions/v2/https";
import type {SalesPrincipal} from "../types";
import {reportableHosts, summarizeFunnel, summarizeLifecycle, validateInput, type ReportRow} from "./model";
import {draftClauseIds, summarizeOutreach} from "./outreach";
import {readRecords} from
  "../../../platform/records/checkedReads";
import {validateOrganizerGrowthFactsDocument} from
  "../../../platform/generated/validators/organizerGrowthFactsDocument";
import {validateSalesOutreachDraftsDocument} from
  "../../../platform/generated/validators/salesOutreachDraftsDocument";
import {validateSalesIntelligenceClauseDocument} from
  "../../../platform/generated/validators/salesIntelligenceClausesDocument";

const MAX_OUTREACH_ACTIVITIES = 5000;

export interface FunnelDeps {db: Firestore; now: () => Date;
  authorize: () => Promise<void>}
export async function getSalesFunnel(deps: FunnelDeps,
  principal: SalesPrincipal, raw: unknown) {
  if (!principal.uid || principal.clientId || principal.organizerIds ||
      !principal.roles.some((role) => ["admin", "adminOwner"].includes(role))) {
    throw new HttpsError("permission-denied", "Company reporting requires a current employee session.");
  }
  const now = deps.now().toISOString();
  const input = validateInput(raw, now);
  await deps.authorize();
  const report = await deps.db.runTransaction(async (tx) => {
    const bounded = async (collection: string, limit: number, since?: string) => {
      let query: FirebaseFirestore.Query = deps.db.collection(collection);
      if (since) query = query.where("changedAt", ">=", since).where("changedAt", "<=", now);
      const snap = await tx.get(query.limit(limit + 1));
      if (snap.size > limit) {
        throw new HttpsError("resource-exhausted",
          "The reviewed report limit was exceeded. No partial company totals are shown.");
      }
      return snap.docs.map((doc) => ({id: doc.id, data: doc.data()} as ReportRow));
    };
    const [accounts, opportunities, tasks, history, restrictions] = await Promise.all([
      bounded("organizerSalesAccounts", 2000), bounded("salesOpportunities", 5000),
      bounded("salesTasks", 5000), bounded("salesOpportunityStageHistory", 5000, input.since),
      bounded("salesPrivacyRestrictions", 2000),
    ]);
    const restricted = new Set(restrictions.map((row) => row.id));
    const known = reportableHosts(accounts, restricted);
    const activitySnap = await tx.get(deps.db.collection("salesActivities")
      .where("type", "in", ["outreach_sent_manual", "reply"]).limit(MAX_OUTREACH_ACTIVITIES + 1));
    if (activitySnap.size > MAX_OUTREACH_ACTIVITIES) {
      throw new HttpsError("resource-exhausted",
        "The reviewed report limit was exceeded. No partial company totals are shown.");
    }
    const activities = activitySnap.docs.map((doc) => ({id: doc.id, data: doc.data()} as ReportRow));
    const readAll = async (collection: string, ids: string[],
      validate: ValidateFunction<object>) => {
      const unique = [...new Set(ids)].sort();
      if (unique.length === 0) return new Map<string, Record<string, unknown>>();
      const snaps = await tx.getAll(...unique.map((id) => deps.db.collection(collection).doc(id)));
      return new Map(readRecords(snaps.filter((snap) => snap.exists), validate)
        .map(({snap, data}) => [snap.id, data as Record<string, unknown>]));
    };
    const draftIds = activities.map(({data}) => data).filter((data) =>
      data.type === "outreach_sent_manual" && typeof data.draftId === "string" &&
      known.has(String(data.organizerId)) && String(data.occurredAt) >= input.since)
      .map((data) => String(data.draftId));
    const [facts, drafts, templateSnap] = await Promise.all([
      readAll("organizerGrowthFacts", [...known.keys()], validateOrganizerGrowthFactsDocument),
      readAll("salesOutreachDrafts", draftIds, validateSalesOutreachDraftsDocument),
      tx.get(deps.db.collection("salesSettings").doc("outreachTemplates")),
    ]);
    const clauses = await readAll("salesIntelligenceClauses", draftClauseIds(drafts.values()),
      validateSalesIntelligenceClauseDocument);
    const templates = new Map(((templateSnap.data()?.templates ?? []) as Array<{templateId?: unknown; text?: unknown}>)
      .filter((item) => typeof item.templateId === "string" && typeof item.text === "string")
      .map((item) => [String(item.templateId), String(item.text)]));
    return {...summarizeFunnel(input, now, accounts, opportunities, tasks, history, restricted),
      lifecycle: summarizeLifecycle(facts.values()),
      outreach: summarizeOutreach(input, now, new Set(known.keys()), activities, drafts, clauses, templates)};
  }, {readOnly: true});
  await deps.authorize();
  return report;
}
