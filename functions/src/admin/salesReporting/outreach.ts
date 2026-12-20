/* eslint-disable max-len */
import type {ReportRow} from "./model";

/** The four sentence slots a draft fills, each from one approved clause. */
export const COPY_SLOTS = ["observation", "capability", "reference", "cta"] as const;
export type CopySlot = typeof COPY_SLOTS[number];
const SELECTION_FIELD: Record<CopySlot, string> = {
  observation: "observationId", capability: "capabilityId",
  reference: "referenceId", cta: "ctaId",
};

export interface OutreachGroup {key: string; sends: number; replied: number}
export interface CopyFeatureGroup {slot: CopySlot; templateId: string | null;
  templateText: string | null; sends: number; replied: number}
export interface OutreachSummary {
  /** Sends in the window that a reply followed before the next send to that host. */
  attribution: "reply_before_next_send";
  sends: number;
  replied: number;
  /** Sends whose draft could not be read; they count in every total except copy features. */
  sendsWithoutDraft: number;
  byChannel: OutreachGroup[];
  byRecipientType: OutreachGroup[];
  byCopyFeature: CopyFeatureGroup[];
}

const ms = (value: unknown) => typeof value === "string" ? Date.parse(value) : NaN;

/**
 * Reply rates from what Sales already records: each confirmed send
 * (outreach_sent_manual) is replied when a reply activity for the same host
 * follows it before that host's next send. Copy features are the clauses the
 * send's draft used: a template's id when the clause came from the Owner's
 * library, or the slot alone when it was written for that host.
 */
export function summarizeOutreach(input: {since: string}, now: string,
  knownHosts: ReadonlySet<string>, activities: ReportRow[],
  drafts: ReadonlyMap<string, Record<string, unknown>>,
  clauses: ReadonlyMap<string, Record<string, unknown>>,
  templates: ReadonlyMap<string, string>): OutreachSummary {
  const relevant = activities.map(({data}) => data).filter((data) =>
    data.classification === "sales_private" && knownHosts.has(String(data.organizerId)) &&
    (data.type === "outreach_sent_manual" || data.type === "reply") &&
    Number.isFinite(ms(data.occurredAt)) && ms(data.occurredAt) <= ms(now));
  const byHost = new Map<string, Array<Record<string, unknown>>>();
  for (const data of relevant) {
    const host = String(data.organizerId);
    byHost.set(host, [...(byHost.get(host) ?? []), data]);
  }
  const sends: Array<{data: Record<string, unknown>; replied: boolean}> = [];
  for (const rows of byHost.values()) {
    rows.sort((left, right) => ms(left.occurredAt) - ms(right.occurredAt));
    rows.forEach((data, index) => {
      if (data.type !== "outreach_sent_manual" || ms(data.occurredAt) < ms(input.since)) return;
      const later = rows.slice(index + 1);
      const next = later.findIndex((row) => row.type === "outreach_sent_manual");
      const until = next === -1 ? later : later.slice(0, next);
      sends.push({data, replied: until.some((row) => row.type === "reply")});
    });
  }
  const group = (keyOf: (data: Record<string, unknown>) => string): OutreachGroup[] => {
    const groups = new Map<string, OutreachGroup>();
    for (const {data, replied} of sends) {
      const key = keyOf(data);
      const current = groups.get(key) ?? {key, sends: 0, replied: 0};
      groups.set(key, {key, sends: current.sends + 1, replied: current.replied + (replied ? 1 : 0)});
    }
    return [...groups.values()].sort((left, right) => right.sends - left.sends || left.key.localeCompare(right.key));
  };
  const features = new Map<string, CopyFeatureGroup>();
  let sendsWithoutDraft = 0;
  for (const {data, replied} of sends) {
    const draft = typeof data.draftId === "string" ? drafts.get(data.draftId) : undefined;
    const selection = (draft?.draft as {selection?: Record<string, unknown>} | undefined)?.selection;
    if (!selection) {
      sendsWithoutDraft += 1;
      continue;
    }
    for (const slot of COPY_SLOTS) {
      const clauseId = selection[SELECTION_FIELD[slot]];
      if (typeof clauseId !== "string") continue;
      const template = (clauses.get(clauseId)?.template as {templateId?: unknown} | undefined)?.templateId;
      const templateId = typeof template === "string" ? template : null;
      const key = `${slot}\u0000${templateId ?? ""}`;
      const current = features.get(key) ?? {slot, templateId,
        templateText: templateId ? templates.get(templateId) ?? null : null, sends: 0, replied: 0};
      features.set(key, {...current, sends: current.sends + 1, replied: current.replied + (replied ? 1 : 0)});
    }
  }
  return {
    attribution: "reply_before_next_send",
    sends: sends.length,
    replied: sends.filter(({replied}) => replied).length,
    sendsWithoutDraft,
    byChannel: group((data) => typeof data.channel === "string" ? data.channel : "unknown"),
    byRecipientType: group((data) => typeof data.recipientType === "string" ? data.recipientType : "unknown"),
    byCopyFeature: [...features.values()].sort((left, right) =>
      COPY_SLOTS.indexOf(left.slot) - COPY_SLOTS.indexOf(right.slot) || right.sends - left.sends ||
      String(left.templateId).localeCompare(String(right.templateId))),
  };
}

/** The clause ids every send's draft used, so the caller can read exactly those. */
export function draftClauseIds(drafts: Iterable<Record<string, unknown>>): string[] {
  const ids = new Set<string>();
  for (const draft of drafts) {
    const selection = (draft.draft as {selection?: Record<string, unknown>} | undefined)?.selection;
    for (const slot of COPY_SLOTS) {
      const value = selection?.[SELECTION_FIELD[slot]];
      if (typeof value === "string") ids.add(value);
    }
  }
  return [...ids].sort();
}
