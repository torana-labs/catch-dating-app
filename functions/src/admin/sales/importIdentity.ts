/* eslint-disable max-len */
import path from "node:path";
import {pathToFileURL} from "node:url";
import {marketForIdOrAlias} from "../../locations/marketConfig";
import {identityKeyKind, identityKeys, normalizeEmail, normalizePhone} from "../../organizers/phoneLeads/identityKeys";
import {identityLeadId} from "../../organizers/phoneLeads/store";
import {readOrganizerInventory, type OrganizerReference} from "../../organizers/organizerInventory";

// Resolves an import row that names no organizer id to the organizer it
// describes. Two sources answer, and they must agree:
//   1. The identity-lead index: a phone or email Sales already holds for an
//      organizer (keyed hashes only; see docs/shadow_profiles.md).
//   2. Supply Intake's organizer matcher over the organizer inventory, for
//      Instagram handles, sites and names. The matcher is advisory; a row is
//      resolved by it only when its single strong candidate shares an
//      identity key with the row. A name alone never resolves a row.
// Disagreement, several candidates or a name-only candidate leaves the row
// for identity review with its candidates listed. Nothing here writes.

/** Identity columns an import row may carry. Each cell may hold several values. */
export interface ImportIdentityHints {
  instagram?: string | null;
  website?: string | null;
  email?: string | null;
  phone?: string | null;
  city?: string | null;
  /** Free text such as "DM @example.club or call +91 98765 43210". */
  contact?: string | null;
}

export type IdentityMethod = "row" | "lead_index" | "organizer_match";

export interface IdentityResolution {
  verdict: "given" | "matched" | "ambiguous" | "unmatched";
  organizerId: string | null;
  method: IdentityMethod | null;
  /** Organizers a reviewer should compare the row with, strongest first. */
  candidateIds: string[];
}

export interface MatchCandidate {
  organizerId: string;
  band: string;
  sharedIdentityKeys: string[];
}

export interface IdentityLookup {
  /** For each phone or email key, the organizers its lead entry names. */
  leadOrganizers(keys: string[]): Promise<Map<string, string[]>>;
  match(subject: {name: string; identityKeys: string[]; markets: string[]}):
    Promise<{verdict: "match" | "ambiguous" | "none"; candidates: MatchCandidate[]}>;
}

export const MAX_REVIEW_CANDIDATES = 5;
const LEAD_KINDS = new Set(["phone", "email"]);
const SPLIT = /\s*(?:[;,|\n]|\s\/\s)\s*/u;
const EMAIL_IN_TEXT = /[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/giu;
const URL_IN_TEXT = /\b(?:https?:\/\/|www\.)[^\s,;()<>"']+/giu;
const HANDLE_IN_TEXT = /(?<![\w.@/])@([A-Za-z0-9._]{1,30})(?![\w@])/gu;
const PHONE_IN_TEXT = /(?<![\w])(?:\+|00)?\d[\d\s().-]{6,18}\d(?![\w])/gu;

const cells = (value: string | null | undefined) => typeof value === "string" ?
  value.split(SPLIT).map((part) => part.trim()).filter(Boolean).slice(0, 10) : [];

/** The phones, emails, handles and links a row's hint cells carry. */
export function identityValues(hints: ImportIdentityHints | null | undefined) {
  const phones = cells(hints?.phone);
  const emails = cells(hints?.email);
  const instagramHandles = cells(hints?.instagram);
  const links = cells(hints?.website);
  const contact = typeof hints?.contact === "string" ? hints.contact.slice(0, 2000) : "";
  if (contact) {
    emails.push(...(contact.match(EMAIL_IN_TEXT) ?? []));
    const urls = contact.match(URL_IN_TEXT) ?? [];
    for (const url of urls) {
      (/instagram\.com\//iu.test(url) ? instagramHandles : links).push(url.replace(/[.)]+$/u, ""));
    }
    const withoutLinks = urls.reduce((text, url) => text.replace(url, " "), contact.replace(EMAIL_IN_TEXT, " "));
    for (const match of withoutLinks.matchAll(HANDLE_IN_TEXT)) instagramHandles.push(match[1].replace(/\.+$/u, ""));
    phones.push(...(withoutLinks.match(PHONE_IN_TEXT) ?? []).filter((phone) =>
      phone.replace(/\D/gu, "").length >= 8));
  }
  const market = marketForIdOrAlias(typeof hints?.city === "string" ? hints.city.trim() : null);
  return {phones, emails, instagramHandles, links, dialCode: market?.dialCode ?? null,
    markets: market ? [market.slug] : []};
}

/** The most contact routes one import row keeps for Sales contacts. */
export const IMPORT_CONTACT_ROUTE_LIMIT = 6;

export interface ImportContactRoute {kind: "email" | "phone"; value: string}

/**
 * The emails and phones a row names, normalized as the identity index keys
 * them, so the People tab can offer each one as a Sales contact.
 */
export function importContactRoutes(hints: ImportIdentityHints | null | undefined): ImportContactRoute[] {
  const values = identityValues(hints);
  const routes = new Map<string, ImportContactRoute>();
  for (const phone of values.phones) {
    const value = normalizePhone(phone, values.dialCode ? {dialCode: values.dialCode} : {});
    if (value) routes.set(`phone:${value}`, {kind: "phone", value});
  }
  for (const email of values.emails) {
    const value = normalizeEmail(email);
    if (value) routes.set(`email:${value}`, {kind: "email", value});
  }
  return [...routes.values()].slice(0, IMPORT_CONTACT_ROUTE_LIMIT);
}

/** Resolves one row; a row that names its organizer is taken as given. */
export async function resolveImportIdentity(row: {organizerId: string | null; name: string;
  identity?: ImportIdentityHints | null}, lookup: IdentityLookup): Promise<IdentityResolution> {
  if (row.organizerId) return {verdict: "given", organizerId: row.organizerId, method: "row", candidateIds: []};
  const values = identityValues(row.identity);
  const keys = await identityKeys(values, values.dialCode ? {dialCode: values.dialCode} : {});
  const leadKeys = keys.filter((key) => LEAD_KINDS.has(identityKeyKind(key) ?? ""));
  const linkKeys = keys.filter((key) => !LEAD_KINDS.has(identityKeyKind(key) ?? ""));
  const leads = leadKeys.length ? await lookup.leadOrganizers(leadKeys) : new Map<string, string[]>();
  const leadIds = [...new Set([...leads.values()].flat())].sort();
  const matched = await lookup.match({name: row.name, identityKeys: linkKeys, markets: values.markets});
  const strong = matched.verdict === "match" && matched.candidates[0]?.sharedIdentityKeys.length ?
    matched.candidates[0].organizerId : null;
  const candidateIds = [...new Set([...leadIds, ...matched.candidates.map((candidate) => candidate.organizerId)])]
    .slice(0, MAX_REVIEW_CANDIDATES);
  const ambiguous = {verdict: "ambiguous" as const, organizerId: null, method: null, candidateIds};
  if (leadIds.length > 1) return ambiguous;
  if (leadIds.length === 1) {
    if (strong && strong !== leadIds[0]) return ambiguous;
    return {verdict: "matched", organizerId: leadIds[0], method: "lead_index", candidateIds: []};
  }
  if (strong) return {verdict: "matched", organizerId: strong, method: "organizer_match", candidateIds: []};
  return candidateIds.length ? ambiguous : {verdict: "unmatched", organizerId: null, method: null, candidateIds: []};
}

/** True when a row needs a lookup at all: no id, but something to look up. */
export function needsIdentityLookup(row: {organizerId: string | null; identity?: ImportIdentityHints | null}): boolean {
  return !row.organizerId && !!row.identity && Object.values(row.identity).some((value) =>
    typeof value === "string" && value.trim().length > 0);
}

interface MatcherModule {
  createOrganizerMatcher(input: {organizers: OrganizerReference[]}): {
    matchCandidate(candidate: {name: string; identityKeys: string[]; markets: string[]}): {
      verdict: "match" | "ambiguous" | "none";
      candidates: Array<{organizerId: string; band: string; sharedIdentityKeys?: string[]}>;
    };
  };
  organizerReferenceFromDocument(organizerId: string, document: unknown): OrganizerReference;
}

let matcherModule: Promise<MatcherModule> | null = null;
function loadMatcherModule(): Promise<MatcherModule> {
  matcherModule ??= import(pathToFileURL(path.resolve(__dirname, "..", "..", "operations", "src",
    "workflows/supply-intake/organizer-matching/matcher.mjs")).href).catch((error: unknown) => {
    matcherModule = null;
    throw error;
  }) as Promise<MatcherModule>;
  return matcherModule;
}

/**
 * The Firestore-backed lookup. The organizer inventory is read once, and only
 * when the first row needs it, so a batch that names every organizer id reads
 * nothing extra.
 */
export function firestoreIdentityLookup(db: FirebaseFirestore.Firestore,
  options: {secret?: string} = {}): IdentityLookup {
  let matcher: Promise<ReturnType<MatcherModule["createOrganizerMatcher"]>> | null = null;
  return {
    async leadOrganizers(keys) {
      const ids = await Promise.all(keys.map((key) => options.secret === undefined ?
        identityLeadId(key) : identityLeadId(key, options.secret)));
      const pairs = keys.map((key, index) => [key, ids[index]] as const)
        .filter((pair): pair is readonly [string, string] => typeof pair[1] === "string");
      const result = new Map<string, string[]>();
      if (!pairs.length) return result;
      const snaps = await db.getAll(...pairs.map(([, id]) => db.collection("organizerPhoneLeads").doc(id)));
      snaps.forEach((snap, index) => {
        const entries = snap.exists && snap.data()?.entries && typeof snap.data()?.entries === "object" ?
          Object.values(snap.data()?.entries as Record<string, {organizerId?: unknown}>) : [];
        const organizerIds = [...new Set(entries.map((entry) => entry?.organizerId)
          .filter((id): id is string => typeof id === "string"))];
        if (organizerIds.length) result.set(pairs[index][0], organizerIds);
      });
      return result;
    },
    async match(subject) {
      matcher ??= (async () => {
        const module = await loadMatcherModule();
        const inventory = await readOrganizerInventory(db, module.organizerReferenceFromDocument);
        return module.createOrganizerMatcher({organizers: inventory.organizers});
      })().catch((error: unknown) => {
        matcher = null;
        throw error;
      });
      const result = (await matcher).matchCandidate(subject);
      return {verdict: result.verdict, candidates: result.candidates.map((candidate) => ({
        organizerId: candidate.organizerId, band: candidate.band,
        sharedIdentityKeys: candidate.sharedIdentityKeys ?? []}))};
    },
  };
}
