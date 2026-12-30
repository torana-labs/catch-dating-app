import {FieldPath} from "firebase-admin/firestore";
import {marketForIdOrAlias} from "../../platform/locations/marketConfig";
import {endpointKinds, normalizeInstagram} from "./contactEndpoints";
import {salesError} from "./errors";
import {salesLifecycle} from "./lifecycle";
import {hasCurrentDraftContact} from "./suppression";
import type {SalesAccount, SalesOpportunity} from "./types";
import {readCopy, readRecords} from
  "../../platform/records/checkedReads";
import {validateOrganizerSalesAccountDocument} from
  "../../platform/generated/validators/organizerSalesAccountDocument";
import {validateSalesOpportunityDocument} from
  "../../platform/generated/validators/salesOpportunityDocument";

// Finding hosts, and saying what stands between one host and a message.

const ACCOUNTS = "organizerSalesAccounts";
/** Accounts read per step, and at most, when a filter has no index. */
const SCAN_PAGE = 100;
const SCAN_LIMIT = 1000;
const IN_LIMIT = 30;
/** Deals read per group of hosts; a host rarely has more than a few. */
const DEALS_LIMIT = 1500;

const plain = (value: string) => value.normalize("NFKD").toLowerCase()
  .replace(/[^a-z0-9]+/gu, " ").trim();

function words(value: string): string[] {
  return [...new Set(plain(value).split(" ")
    .filter((word) => word.length >= 2))].slice(0, 40);
}

/**
 * What a typed name searches for. The longest finished word goes to the index;
 * every word must then match, the last one by its start while it's typed.
 */
function searchWords(value: string): {
  indexed: string; matches: (tokens: string[]) => boolean;
} {
  const typed = words(value);
  if (!typed.length) {
    throw salesError("invalid-argument", "search_too_short",
      "Search query has no usable token.",
      "Search with at least two letters or numbers of the host's name.");
  }
  const finished = typed.length > 1 ? typed.slice(0, -1) : typed;
  const indexed = finished.reduce((longest, word) =>
    word.length > longest.length ? word : longest);
  const last = typed[typed.length - 1];
  return {indexed, matches: (tokens) =>
    finished.every((word) => tokens.includes(word)) &&
    tokens.some((token) => token.startsWith(last))};
}

/** The handle a query names on purpose: "@name" or a profile link. */
function handleQuery(query: string): string | null {
  return /^@|instagram\.com\//iu.test(query.trim()) ?
    normalizeInstagram(query) : null;
}

async function idsWithHandle(db: FirebaseFirestore.Firestore, handle: string):
  Promise<string[]> {
  const found = await db.collection("organizers")
    .where("instagramHandle", "in", [handle, `@${handle}`]).limit(10).get();
  return found.docs.map((doc) => doc.id);
}

const chunks = <T>(values: T[]): T[][] => Array.from(
  {length: Math.ceil(values.length / IN_LIMIT)},
  (_, index) => values.slice(index * IN_LIMIT, (index + 1) * IN_LIMIT));

/** Each host's most recently updated deal, by host. */
async function latestDeals(db: FirebaseFirestore.Firestore, ids: string[]):
  Promise<Map<string, SalesOpportunity>> {
  const found = await Promise.all(chunks(ids).map((part) =>
    db.collection("salesOpportunities").where("organizerId", "in", part)
      .limit(DEALS_LIMIT).get()));
  const latest = new Map<string, SalesOpportunity>();
  for (const deal of found.flatMap((snap) =>
    readRecords(snap.docs, validateSalesOpportunityDocument).map(({data}) => data))) {
    const known = latest.get(deal.organizerId);
    if (!known || Date.parse(deal.updatedAt) > Date.parse(known.updatedAt)) {
      latest.set(deal.organizerId, deal);
    }
  }
  return latest;
}

export interface HostSearch {
  query?: string;
  ownerUid?: string;
  researchStatus?: string;
  city?: string;
  stage?: string;
  limit: number;
}

/**
 * One page of hosts by name, exact Instagram handle, city, research status
 * and deal stage. Firestore answers with one word and the simple fields; the
 * rest is checked here, so a page reads on until it is full or has looked at
 * SCAN_LIMIT accounts. `lastId` is the last account it looked at, when there
 * may be more.
 */
export async function searchHosts(db: FirebaseFirestore.Firestore,
  scope: string[] | null, input: HostSearch, after: string | null):
  Promise<{rows: Record<string, unknown>[]; lastId: string | null}> {
  const handle = input.query ? handleQuery(input.query) : null;
  const named = input.query && !handle ? searchWords(input.query) : null;
  const market = input.city ? marketForIdOrAlias(input.city.trim()) : null;
  const city = input.city ? plain(input.city) : null;
  const passes = (account: SalesAccount) =>
    (!named || named.matches(account.searchTokens)) &&
    (!city || (market !== null && account.market === market.marketId) ||
      plain(account.city ?? "") === city);
  let ids = scope;
  if (handle) {
    const found = await idsWithHandle(db, handle);
    ids = scope ? found.filter((id) => scope.includes(id)) : found;
    if (!ids.length) return {rows: [], lastId: null};
  }
  let base: FirebaseFirestore.Query = db.collection(ACCOUNTS);
  if (ids) base = base.where(FieldPath.documentId(), "in", ids);
  if (named) {
    base = base.where("searchTokens", "array-contains", named.indexed);
  }
  if (input.ownerUid) {
    base = base.where("assignedOwnerUid", "==", input.ownerUid);
  }
  if (input.researchStatus) {
    base = base.where("researchStatus", "==", input.researchStatus);
  }
  base = base.orderBy(FieldPath.documentId());
  const filtered = !!(city || input.stage);
  const found: Array<{account: SalesAccount;
    deal: SalesOpportunity | undefined}> = [];
  let last = after;
  let more = true;
  let scanned = 0;
  while (more && found.length < input.limit && scanned < SCAN_LIMIT) {
    const size = filtered ? SCAN_PAGE : input.limit;
    const snap = await (last ? base.startAfter(last) : base).limit(size + 1)
      .get();
    const page = snap.docs.slice(0, size);
    more = snap.size > size;
    scanned += page.length;
    const accounts = page.map((doc) =>
      readCopy(doc, validateOrganizerSalesAccountDocument));
    const deals = await latestDeals(db, accounts.flatMap((account) =>
      account && passes(account) ? [account.organizerId] : []));
    for (const [index, account] of accounts.entries()) {
      last = page[index].id;
      const deal = account ? deals.get(account.organizerId) : undefined;
      if (!account || !passes(account) || (input.stage && deal?.stage !== input.stage)) {
        continue;
      }
      found.push({account, deal});
      if (found.length === input.limit) {
        more ||= index < accounts.length - 1;
        break;
      }
    }
  }
  const facts = found.length ? await db.getAll(...found.map(({account}) =>
    db.collection("organizerGrowthFacts").doc(account.organizerId))) : [];
  return {lastId: more ? last : null,
    rows: found.map(({account, deal}, index) => ({
      organizerId: account.organizerId,
      name: account.name,
      city: account.city,
      market: account.market,
      marketLabel: account.marketLabel ?? null,
      eventTypes: account.eventTypes,
      researchStatus: account.researchStatus,
      suppressionStatus: account.suppressionStatus,
      duplicateReviewRequired: account.duplicateReviewRequired,
      fitLabel: null,
      stage: deal?.stage ?? null,
      lifecycle: salesLifecycle(facts[index]?.data()),
      assignedOwnerUid: account.assignedOwnerUid,
      nextAction: account.nextAction,
    }))};
}

export interface HostHold {
  code: string;
  reason: string;
  remedy: string;
}

export interface HostChannels {
  /** The organizer's own public account: where messages go. */
  instagramHandle: string | null;
  people: Array<{contactId: string; channels: string[]; reviewed: boolean}>;
}

/**
 * How the host can be reached: its public account, and which channels each
 * person has. Never a person's address.
 */
export async function hostChannels(db: FirebaseFirestore.Firestore,
  organizerId: string, organizer: Record<string, unknown>, now: string):
  Promise<HostChannels> {
  const people = await db.collection("salesContactRelationships")
    .where("organizerId", "==", organizerId).limit(25).get();
  return {
    instagramHandle: typeof organizer.instagramHandle === "string" &&
      organizer.instagramHandle ? organizer.instagramHandle : null,
    people: await Promise.all(people.docs.map(async (doc) => {
      const contactId = String(doc.data().contactId);
      return {contactId, channels: endpointKinds(doc.data().endpoints),
        reviewed: await hasCurrentDraftContact(db, organizerId, contactId,
          now)};
    }))};
}

/**
 * What stops a message to this host now, each with what clears it. A first
 * message brings its own evidence, person and handle (outreach.propose). A
 * host that already has one can't get another that way.
 */
export function hostHolds(account: SalesAccount, channels: HostChannels,
  contacted = false): HostHold[] {
  const holds: HostHold[] = [];
  const add = (code: string, reason: string, remedy: string) =>
    holds.push({code, reason, remedy});
  if (account.researchStatus === "archived") {
    if (account.mergedIntoOrganizerId) {
      add("archived", "This host was merged into " +
        `${account.mergedIntoOrganizerId}.`, "Work on that one instead.");
    } else {
      add("archived", "This host is archived.",
        "An employee can reopen it in Sales.");
    }
  }
  if (account.suppressionStatus === "suppressed") {
    add("do_not_contact", account.suppressionReason ??
      "This host is marked do not contact.",
    "Don't contact them. Only an employee can change this.");
  } else if (account.suppressionStatus === "held") {
    add("on_hold", account.suppressionReason ?? "This host is on hold.",
      "Only an employee can lift the hold, in Sales.");
  }
  if (account.duplicateReviewRequired) {
    add("identity_review", account.possibleDuplicateOf ?
      `This may be the same host as ${account.possibleDuplicateOf}.` :
      "This may be the same host as another one.",
    "An employee settles which host it is.");
  }
  if (account.researchStatus !== "qualified" &&
      account.researchStatus !== "archived") {
    add("not_qualified", "This host isn't qualified yet.", contacted ?
      "Send evidence with evidence.propose. An employee reviews it and " +
      "qualifies the host." :
      "Send evidence with the first message, in outreach.propose. Approving " +
      "it qualifies the host.");
  }
  if (!channels.people.some((person) => person.reviewed)) {
    add("no_reviewed_contact", channels.people.length ?
      "No person at this host has a current review." :
      "No person is on record for this host.",
    contacted ? channels.people.length ?
      "An employee reviews the person in Sales." :
      "Add one with contacts.upsert. An employee reviews them in Sales." :
      channels.people.length ?
        "Name the person in outreach.propose. Approving it reviews them." :
        "Name one in outreach.propose, or leave the person out to write to " +
        "the organizer's team.");
  }
  if (!channels.instagramHandle) {
    add("no_public_handle", "No Instagram handle is on record.", contacted ?
      "Ask an employee to add it to the organizer in Admin." :
      "Send the organizer's public handle in outreach.propose.");
  }
  return holds;
}
