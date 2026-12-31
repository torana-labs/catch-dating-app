import type {AdminGetHostSourcesCallableResponse as HostSources} from
  "../../../platform/generated/adminGetHostSourcesCallableResponse";
import type {
  SalesInboundIntentsDocument,
  TryItWorkspaceDocument,
  WalkthroughBookingDocument,
} from "../../../platform/generated/firestoreAdminTypes";
import type {LeadAttribution} from
  "../../../domain/sales/waitlist/leadAttribution";

/**
 * Where hosts come from: one person per first contact, by the page their
 * form was on and by campaign, with who signed up and who pays.
 */
export type HostSourcesRange = HostSources["range"];
type Counts = HostSources["totals"];
type PageKind = HostSources["pages"][number]["kind"];

/** One contact from a prospective host, whichever form it came through. */
export interface HostLead {
  /** Names the person: a phone, an email or an account. */
  personKeys: string[];
  at: number;
  kind: PageKind;
  path: string | null;
  attribution: LeadAttribution | null;
  /** The organizer staff linked, when they did. */
  organizerId: string | null;
  uid: string | null;
  phone: string | null;
}

/** Website lead kinds that come from a host, not a guest or a referrer. */
const hostLeadKinds: ReadonlySet<string> = new Set(["guide", "walkthrough",
  "demo", "venue", "story", "org_contact", "app_link"]);

/** A stored page as the report names it, or null when it is not a path. */
function page(path: string | null | undefined): string | null {
  if (!path || path.length > 511 || !/^\/[^\s?#]*$/u.test(path)) return null;
  return path.endsWith("/") ? path : `${path}/`;
}

/**
 * The lead an enquiry is, or null when it is not from a host.
 * @param {SalesInboundIntentsDocument} intent The stored enquiry.
 * @param {number} at When it arrived.
 * @return {HostLead|null} The lead.
 */
export function leadFromIntent(intent: SalesInboundIntentsDocument,
  at: number): HostLead | null {
  // A partner nomination or a guest's request is not a host getting in touch.
  if (intent.source === "partner" ||
      intent.leadKind && !hostLeadKinds.has(intent.leadKind)) return null;
  const phone = intent.phone ?? null;
  const route = intent.entryRoute;
  // Host applications were stored as "/" whatever page they came from until
  // the page was kept, and no application form is on the homepage.
  const path = intent.source === "meta_lead_ad" ||
    route === "/" && !intent.leadKind ? null : page(route);
  return {
    personKeys: [phone, intent.email?.toLowerCase()]
      .filter((key): key is string => Boolean(key)),
    at,
    kind: intent.source === "meta_lead_ad" ? "metaForm" :
      path ? "page" : "unknown",
    path,
    attribution: intent.acquisitionAttribution ?? null,
    organizerId: intent.organizerId ?? null, uid: null, phone,
  };
}

export function leadFromBooking(booking: WalkthroughBookingDocument):
  HostLead {
  const path = page(booking.sourcePage);
  return {personKeys: [booking.phone, booking.verifiedByUid],
    at: Date.parse(booking.createdAt), kind: path ? "page" : "unknown", path,
    attribution: booking.acquisitionAttribution ?? null, organizerId: null,
    uid: booking.verifiedByUid, phone: booking.phone};
}

/**
 * A try-it draft is a lead: someone confirmed a phone number and started. An
 * organizer who was already here and used a tool is not a new one.
 * @param {TryItWorkspaceDocument} draft The workspace record.
 * @return {HostLead|null} The lead.
 */
export function leadFromDraft(draft: TryItWorkspaceDocument):
  HostLead | null {
  if (draft.keptReason === "existing_organizer") return null;
  const path = page(draft.source?.page);
  return {personKeys: [draft.uid], at: Date.parse(draft.createdAt),
    kind: path ? "page" : "unknown", path,
    attribution: draft.source?.attribution ?? null,
    organizerId: draft.organizerId, uid: draft.uid, phone: null};
}

/** When a range starts. */
export function hostSourcesStart(range: HostSourcesRange,
  nowMillis: number): number {
  const day = 24 * 60 * 60 * 1000;
  return range === "all" ? 0 : nowMillis - (range === "30d" ? 30 : 90) * day;
}

interface Person {
  first: HostLead;
  attribution: LeadAttribution | null;
  organizerIds: Set<string>;
  uids: Set<string>;
}

/**
 * One entry per person: contacts that share a phone, email or account are
 * the same person, counted where they first got in touch. The first known
 * campaign is theirs even when a later contact is the one that carried it.
 * @param {HostLead[]} leads Every contact.
 * @param {Map<string, string>} uidByPhone Accounts phones sign in to.
 * @return {Person[]} People, earliest first.
 */
function people(leads: HostLead[], uidByPhone: ReadonlyMap<string, string>):
  Person[] {
  const byKey = new Map<string, Person>();
  const all = new Set<Person>();
  for (const lead of [...leads].sort((a, b) => a.at - b.at)) {
    const uid = lead.uid ?? (lead.phone ?
      uidByPhone.get(lead.phone) ?? null : null);
    const keys = uid ? [...lead.personKeys, uid] : lead.personKeys;
    const known = [...new Set(keys.map((key) => byKey.get(key))
      .filter((found): found is Person => Boolean(found)))];
    const person = known[0] ?? {first: lead, attribution: null,
      organizerIds: new Set<string>(), uids: new Set<string>()};
    all.add(person);
    // This contact shows that two people seen earlier are one.
    for (const other of known.slice(1)) {
      if (other.first.at < person.first.at) person.first = other.first;
      person.attribution ??= other.attribution;
      other.organizerIds.forEach((id) => person.organizerIds.add(id));
      other.uids.forEach((id) => person.uids.add(id));
      for (const [key, value] of byKey) {
        if (value === other) byKey.set(key, person);
      }
      all.delete(other);
    }
    person.attribution ??= lead.attribution;
    if (lead.organizerId) person.organizerIds.add(lead.organizerId);
    if (uid) person.uids.add(uid);
    for (const key of keys) byKey.set(key, person);
  }
  return [...all];
}

export interface HostSourcesInput {
  range: HostSourcesRange;
  nowMillis: number;
  leads: HostLead[];
  testLeads: number;
  complete: boolean;
  uidByPhone: ReadonlyMap<string, string>;
  /** Organizers with an owner, unfinished try-it drafts left out. */
  ownedOrganizerIds: ReadonlySet<string>;
  organizerIdsByOwner: ReadonlyMap<string, readonly string[]>;
  payingOrganizerIds: ReadonlySet<string>;
}

const none = (): Counts => ({leads: 0, signedUp: 0, paying: 0});

/**
 * Builds the report.
 * @param {HostSourcesInput} input Leads and what became of them.
 * @return {HostSources} The report.
 */
export function buildHostSources(input: HostSourcesInput): HostSources {
  const totals = none();
  const pages = new Map<string, HostSources["pages"][number]>();
  const campaigns = new Map<string, HostSources["campaigns"][number]>();
  let campaignKnown = 0;
  for (const person of people(input.leads, input.uidByPhone)) {
    const organizers = [...person.organizerIds,
      ...[...person.uids].flatMap((uid) =>
        input.organizerIdsByOwner.get(uid) ?? [])]
      .filter((id) => input.ownedOrganizerIds.has(id));
    const add = (counts: Counts) => {
      counts.leads += 1;
      if (organizers.length) counts.signedUp += 1;
      if (organizers.some((id) => input.payingOrganizerIds.has(id))) {
        counts.paying += 1;
      }
    };
    add(totals);
    const {kind, path} = person.first;
    const pageKey = `${kind}:${path}`;
    const pageRow = pages.get(pageKey) ?? {kind, path, counts: none()};
    add(pageRow.counts);
    pages.set(pageKey, pageRow);
    if (!person.attribution) continue;
    campaignKnown += 1;
    // The visit that brought them back is the campaign that worked last.
    const touch = [person.attribution.lastTouch, person.attribution.firstTouch]
      .find((candidate) => Object.keys(candidate.values).length > 0);
    if (!touch) continue;
    const source = touch.values.utm_source ?? null;
    const medium = touch.values.utm_medium ?? null;
    const campaign = touch.values.utm_campaign ?? null;
    const campaignKey = JSON.stringify([source, medium, campaign]);
    const campaignRow = campaigns.get(campaignKey) ??
      {source, medium, campaign, counts: none()};
    add(campaignRow.counts);
    campaigns.set(campaignKey, campaignRow);
  }
  const busiest = (left: {counts: Counts}, right: {counts: Counts}) =>
    right.counts.leads - left.counts.leads ||
    right.counts.signedUp - left.counts.signedUp ||
    right.counts.paying - left.counts.paying;
  return {range: input.range, generatedAtMillis: input.nowMillis,
    complete: input.complete, totals, campaignKnown,
    testLeads: input.testLeads,
    pages: [...pages.values()].sort((left, right) =>
      busiest(left, right) ||
      (left.path ?? "~").localeCompare(right.path ?? "~")).slice(0, 500),
    campaigns: [...campaigns.values()].sort(busiest).slice(0, 500)};
}
