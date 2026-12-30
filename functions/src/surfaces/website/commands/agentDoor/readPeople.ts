import {randomUUID} from "node:crypto";
import * as admin from "firebase-admin";
import type {ListOrganizerContactsCallableResponse} from
  "../../../../platform/generated/listOrganizerContactsCallableResponse";
import type {GetOrganizerContactDetailCallableResponse} from
  "../../../../platform/generated/getOrganizerContactDetailCallableResponse";
import {encodeContactCursor, exportOrganizerContactsHandler,
  getOrganizerContactDetailHandler, listOrganizerContactsHandler} from
  "../../../../domain/audience/organizerContacts";
import {agentRateLimit, CONTACT_DETAILS_SCOPE, idInput, isoMillis,
  memberRequest, only, pageLimit, text, type AgentReadContext,
  type AgentReadHandler, type Data} from
  "./readKit";
import {AgentDoorRefusal} from "./refusal";
import {fromOutside} from "../../../../platform/callables/outsideService";
import {privateFileLink} from "../../../../platform/links/privateFileLink";
import {readRecordIfAny} from
  "../../../../platform/records/checkedReads";
import {validateOrganizerContactDocument} from
  "../../../../platform/generated/validators/organizerContactDocument";
import {validateOrganizerContactTraitDocument} from
  "../../../../platform/generated/validators/organizerContactTraitDocument";

// The people an agent may look up: the Host app's own contact list, contact
// page and contact export, run as the connected member. Phone numbers and
// emails need their own scope. Without it they are null, and are also taken
// out of the names and notes people typed them into.

const DEFAULT_LIMIT = 25;
const MAX_LIMIT = 100;
const EXPORT_LINK_MS = 10 * 60 * 1000;
const SORTS = {last_seen: "lastSeen", most_attended: "mostAttended",
  name: "name"} as const;
type Sort = keyof typeof SORTS;
type ContactRow = ListOrganizerContactsCallableResponse["contacts"][number];
type PersonEvent = GetOrganizerContactDetailCallableResponse["events"][number];

/** App pages one name search reads to fill the agent's page. */
const SEARCH_PAGES = 3;

const HIDDEN = "[hidden]";
const EMAIL =
  /[^\s@<>()[\],;:"]{1,64}@[^\s@<>()[\],;:"]{1,190}\.[^\s@<>()[\],;:".]+/gu;
/** What people put between the digits of one number; a price starts anew. */
const GAP = "[^\\p{L}\\p{N}\\p{Sc}]{0,5}";
/**
 * Nine digits or more, seven after a plus, or eight written as one number or
 * as two halves. A date has eight too, but isn't written that way, and a pair
 * of years isn't a number.
 */
const PHONE = new RegExp(
  `\\+\\p{Nd}(?:${GAP}\\p{Nd}){6,}|\\p{Nd}(?:${GAP}\\p{Nd}){8,}|` +
  "(?<!\\p{Nd})(?!(?:19|20)\\p{Nd}{2}[^\\p{Nd}]+(?:19|20)\\p{Nd}{2})" +
  `\\p{Nd}{4}${GAP}\\p{Nd}{4}(?!\\p{Nd})`, "gu");
const ONLY_A_PHONE = /^[\s+().\p{Pd}\p{Nd}]{7,}$/u;

export const contactsGranted = (context: AgentReadContext): boolean =>
  context.scopes.has(CONTACT_DETAILS_SCOPE);

/** Text with look-alike characters made plain and invisible ones dropped. */
const plainText = (value: string): string =>
  value.normalize("NFKC").replace(/\p{Cf}/gu, "");

/** Text a person typed, without any phone number or email in it. */
export function hideContacts(value: string): string {
  const plain = plainText(value);
  const shown = plain.replace(EMAIL, HIDDEN).replace(PHONE, HIDDEN);
  return shown === plain ? value : shown;
}

/**
 * A person's name. A guest who gave none is stored under their phone number
 * or email, so without the contact scope such a name is null.
 */
export function personName(value: unknown, granted: boolean): string | null {
  const name = text(value);
  if (!name || granted) return name;
  if (ONLY_A_PHONE.test(plainText(name))) return null;
  const shown = hideContacts(name);
  if (shown === name) return name;
  const rest = shown.replaceAll(HIDDEN, " ").replace(/\s+/gu, " ")
    .replace(/^[^\p{L}]+|[^\p{L}\p{N}.)]+$/gu, "");
  return /\p{L}/u.test(rest) ? rest : null;
}

/**
 * The contact's tags. A label is typed text, so without the contact scope a
 * tag whose label holds a phone number or email is left out whole: its id is
 * made from the label.
 */
const tagRows = (tags: ReadonlyArray<{tagId: string; label: string}> |
  undefined, granted: boolean) => (tags ?? [])
  .filter(({label}) => granted || hideContacts(label) === label)
  .map(({tagId, label}) => ({tagId, label}));

const handlerDeps = (context: AgentReadContext) => ({
  firestore: () => context.db,
  checkRateLimit: agentRateLimit,
  // Only the handlers that save a contact hash its phone number.
  identitySecret: (): string => {
    throw new Error("Agent reads never use the contact identity secret.");
  },
});

/** The name and tag a search or an export is limited to. */
function filters(input: Data): {query: string | null; tagId: string | null} {
  const {query, tagId} = input;
  if (query !== undefined && (typeof query !== "string" ||
      query.trim() === "" || query.length > 120)) {
    throw new AgentDoorRefusal("query is the start of a name.");
  }
  if (tagId !== undefined && (typeof tagId !== "string" ||
      !/^[a-f0-9]{32}$/u.test(tagId))) {
    throw new AgentDoorRefusal(
      "tagId comes from the tags people_search returns.");
  }
  return {query: typeof query === "string" ? query.trim() : null,
    tagId: typeof tagId === "string" ? tagId : null};
}

interface Search {
  sort: Sort;
  query: string | null;
  tagId: string | null;
}

/**
 * The app's cursor holds the last person's sort value, which for a guest
 * without a name is their phone number. Without the contact scope the agent
 * gets this one instead: it names the person, and the value is read again.
 */
function encodeCursor(search: Search, personId: string): string {
  return Buffer.from(JSON.stringify({read: "people.search", personId,
    ...search})).toString("base64url");
}

async function appCursor(context: AgentReadContext, value: unknown,
  search: Search): Promise<string | null> {
  if (value === undefined) return null;
  const refusal = new AgentDoorRefusal("Send nextCursor from the previous " +
    "page, with the same other inputs, or start again without it.");
  let cursor: Data;
  try {
    cursor = JSON.parse(Buffer.from(String(value), "base64url")
      .toString("utf8")) as Data;
  } catch {
    throw refusal;
  }
  const personId = cursor?.personId;
  if (cursor?.read !== "people.search" || cursor.sort !== search.sort ||
      cursor.query !== search.query || cursor.tagId !== search.tagId ||
      typeof personId !== "string" || !/^[^/]{1,180}$/u.test(personId)) {
    throw refusal;
  }
  const {db, organizerId} = context;
  const contactId = context.personIds.open(personId);
  if (!contactId) throw refusal;
  const [contactSnap, traitSnap] = await db.getAll(
    db.collection("organizerContacts").doc(contactId),
    db.collection("organizerContactTraits").doc(contactId));
  const contact = readRecordIfAny(contactSnap,
    validateOrganizerContactDocument);
  const traits = readRecordIfAny(traitSnap,
    validateOrganizerContactTraitDocument);
  if (!contact || contact.organizerId !== organizerId) throw refusal;
  const last = {last_seen: () => contact.lastSeenAt.toMillis(),
    most_attended: () => traits?.attendedEventCount ?? 0,
    name: () => contact.searchName};
  return encodeContactCursor({version: 2, organizerId,
    plan: search.tagId ? "manualTag" : search.query ? "search" : "people",
    sort: SORTS[search.sort],
    search: search.query?.toLocaleLowerCase("en") ?? null,
    value: String(last[search.sort]()), contactId,
    segmentId: null, manualTagId: search.tagId});
}

function personRow(context: AgentReadContext, row: ContactRow): Data {
  const granted = contactsGranted(context);
  // The app's own rule (organizerAudienceModel.ts): a yes and a number.
  const reachable = (status: string) =>
    status === "optedIn" && row.phoneE164 !== null;
  return {
    personId: context.personIds.seal(row.contactId),
    name: personName(row.displayName, granted),
    phone: granted ? row.phoneE164 : null,
    email: granted ? row.email : null,
    eventsAttended: row.attendedEventCount,
    eventsBooked: row.expectedEventCount,
    lastAttendedAt: isoMillis(row.lastAttendedAtMillis),
    tags: tagRows(row.manualTags, granted),
    groups: row.segmentIds,
    reachableOn: [
      ...(reachable(row.whatsappStatus) && !row.whatsappAdminSuppressed ?
        ["whatsapp"] : []),
      ...(reachable(row.smsStatus) ? ["sms"] : []),
    ],
  };
}

export const searchPeople: AgentReadHandler = async (context, input) => {
  only(input, ["query", "tagId", "sort", "limit", "cursor"]);
  const sort = (input.sort ?? "last_seen") as Sort;
  if (!Object.hasOwn(SORTS, sort)) {
    throw new AgentDoorRefusal(
      `sort is one of: ${Object.keys(SORTS).join(", ")}.`);
  }
  const limit = pageLimit(input, DEFAULT_LIMIT, MAX_LIMIT);
  const search: Search = {sort, ...filters(input)};
  const granted = contactsGranted(context);
  // A guest without a name is searchable by their phone number or email.
  // Without the scope, a match the agent can't see is dropped, or it could
  // spell a number out one digit at a time. So more pages may be needed.
  const checkNames = !granted && search.query !== null;
  const prefix = search.query?.toLocaleLowerCase("en") ?? "";
  const found: Data[] = [];
  let cursor = granted ? input.cursor ?? null :
    await appCursor(context, input.cursor, search);
  let lastRead: Data | undefined;
  let result: ListOrganizerContactsCallableResponse;
  let pages = 0;
  do {
    result = await listOrganizerContactsHandler(memberRequest(context, {
      organizerId: context.organizerId, limit: checkNames ? MAX_LIMIT : limit,
      cursor, query: search.query, manualTagId: search.tagId,
      sort: SORTS[sort]}), handlerDeps(context));
    const rows = result.contacts.map((row) => personRow(context, row));
    lastRead = rows.at(-1) ?? lastRead;
    found.push(...rows.filter((person) => !checkNames ||
      String(person.name ?? "").toLocaleLowerCase("en").startsWith(prefix)));
    cursor = result.nextCursor;
    pages += 1;
  } while (checkNames && cursor !== null && found.length < limit &&
    pages < SEARCH_PAGES);
  const people = found.slice(0, limit);
  // The next page starts after the last person read, shown or not.
  const last = found.length > limit ? people.at(-1) : lastRead;
  const more = result.nextCursor !== null || found.length > limit;
  await context.meter.people(people.length);
  return {
    people,
    nextCursor: granted ? result.nextCursor :
      more && last ? encodeCursor(search, String(last.personId)) : null,
    matchCount: result.matchCountCoverage === "exact" && !checkNames ?
      result.matchCount : null,
    tags: tagRows(result.manualTagVocabulary, granted),
    contactDetails: granted,
  };
};

const EVENT_STATES: Record<string, string> = {invited: "invited",
  registered: "booked", waitlisted: "waitlisted", checkedIn: "attended",
  cancelled: "cancelled"};

function personEvent(event: PersonEvent): Data {
  return {
    name: event.displayName,
    startsAt: isoMillis(event.eventStartAtMillis),
    state: event.checkedIn ? "attended" :
      event.cancelled ? "cancelled" : EVENT_STATES[event.status],
  };
}

export const getPerson: AgentReadHandler = async (context, input) => {
  only(input, ["personId"]);
  const refusal = "Name the person, from people_search.";
  const contactId = context.personIds.open(
    idInput(input, "personId", refusal));
  if (!contactId) throw new AgentDoorRefusal(refusal);
  const person = await getOrganizerContactDetailHandler(memberRequest(context,
    {organizerId: context.organizerId, contactId, includeHistory: false}),
  handlerDeps(context));
  const granted = contactsGranted(context);
  const {traits} = person;
  await context.meter.people(1);
  return {
    person: {
      personId: context.personIds.seal(person.contactId),
      name: personName(person.displayName, granted),
      phone: granted ? person.phoneE164 : null,
      email: granted ? person.email : null,
      tags: tagRows(person.manualTags, granted),
      // Null when the notes couldn't be read, so it never looks like none.
      notes: person.notesCoverage === "unavailable" ? null :
        (person.notes ?? []).map((note) => ({
          text: granted ? note.body : hideContacts(note.body),
          writtenAt: isoMillis(note.createdAtMillis)})),
      moreNotes: person.notesTruncated === true,
      events: person.events.map(personEvent),
      moreEvents: person.eventsTruncated,
      attendance: {
        booked: traits.expectedEventCount,
        attended: traits.attendedEventCount,
        cancelled: traits.cancelledEventCount,
        // The app counts any ended event without a check-in here.
        notCheckedIn: traits.noShowCount,
      },
    },
    contactDetails: granted,
  };
};

export interface PeopleExportDeps {
  storageBucket: () => ReturnType<ReturnType<typeof admin.storage>["bucket"]>;
}

const defaultExportDeps: PeopleExportDeps = {
  storageBucket: () => admin.storage().bucket(),
};

/** The app's own contacts file, saved for a link that ends in ten minutes. */
export async function exportPeople(context: AgentReadContext, input: Data,
  deps: PeopleExportDeps = defaultExportDeps): Promise<Data> {
  only(input, ["query", "tagId"]);
  const {query, tagId} = filters(input);
  requireContacts(context);
  const {organizerId} = context;
  await context.meter.exportFile();
  const result = await exportOrganizerContactsHandler(memberRequest(context,
    {organizerId, query, manualTagId: tagId}), handlerDeps(context));
  const file = deps.storageBucket()
    .file(`agent-exports/${organizerId}/${randomUUID()}.csv`);
  await fromOutside("File storage", () =>
    file.save(Buffer.from(result.csv, "utf8"), {
      resumable: false,
      contentType: "text/csv; charset=utf-8",
      metadata: {cacheControl: "private, no-store", metadata: {organizerId}},
    }));
  const expires = context.now.getTime() + EXPORT_LINK_MS;
  const downloadUrl = await privateFileLink(file, expires);
  return {downloadUrl, expiresAt: isoMillis(expires),
    rowCount: result.rowCount, truncated: result.truncated};
}

/** Every export file holds phone numbers and emails. */
export function requireContacts(context: AgentReadContext): void {
  if (contactsGranted(context)) return;
  throw new AgentDoorRefusal("Export files hold phone numbers and emails, " +
    "which this agent wasn't given.");
}
