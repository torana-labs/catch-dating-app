import {brand} from "@catch/brand";
import type {SalesCsvMapping} from "../ui/salesCsv";

export type SalesImportColumnKey = keyof SalesCsvMapping;

/** The columns an import accepts, in the order the sheet and the template show them. */
export const salesImportColumns: ReadonlyArray<{key: SalesImportColumnKey; header: string; title: string; use: string;
  required?: true}> = [
  {key: "name", header: "name", title: "Name", use: "The host's name.", required: true},
  {key: "city", header: "city", title: "City", use: "Where the host runs events. A new host needs it."},
  {key: "instagram", header: "instagram", title: "Instagram", use: "A handle or profile link."},
  {key: "website", header: "website", title: "Website", use: "The host's site or booking page."},
  {key: "email", header: "email", title: "Email", use: "An email address the host uses."},
  {key: "phone", header: "phone", title: "Phone", use: "A phone or WhatsApp number."},
  {key: "contact", header: "contact", title: "Contact details", use: "Free text that holds any of the contact details above."},
  {key: "summary", header: "summary", title: "Summary", use: "A private note about the host."},
  {key: "researchStatus", header: "research_status", title: "Past research", use: "Kept as history. It doesn't qualify a host."},
  {key: "organizerId", header: "host_id", title: `${brand.name} host ID`, use: `Set only for a host already in ${brand.name}.`},
];

/** The headers of the downloadable template: one line, for a person to fill in below. */
export const salesImportTemplate = `${salesImportColumns.map((column) => column.header).join(",")}\r\n`;

export const noSalesColumns: SalesCsvMapping = {organizerId: -1, name: -1, researchStatus: -1, summary: -1,
  instagram: -1, website: -1, email: -1, phone: -1, city: -1, contact: -1};

const words = (list: string) => new Set(list.split(" "));

// Headers, joined into one word, that name a field.
const names: Record<SalesImportColumnKey, ReadonlySet<string>> = {
  organizerId: words(`id hostid catchhostid ${brand.name.toLowerCase().replace(/[^a-z0-9]/gu, "")}hostid organizerid`),
  name: words("name hostname organizername organizer organization"),
  researchStatus: words("researchstatus status"),
  summary: words("summary note description about overview"),
  instagram: words("instagram ig insta instagramhandle instagramurl instagramlink instagramprofile instagramusername " +
    "instagramaccount instagrampage instagramid ighandle igurl iglink igprofile instahandle instalink instaid instaurl " +
    "socialprofile socialhandle"),
  website: words("website websiteurl websitelink websiteaddress siteurl sitelink weburl webpage weblink webaddress homepage"),
  email: words("email emailaddress emailid mailid mailaddress"),
  phone: words("phone phonenumber phoneno phonewhatsapp mobile mobilenumber mobileno mobilephone whatsapp whatsappnumber " +
    "whatsappno whatsappphone telephone telephonenumber cellphone cell"),
  city: words("city cityname citymarket market town"),
  contact: words("contact contactroute contactdetail contactinfo contactinformation contactrouteaspublished " +
    "usablecontactroute bestpubliccontactroute"),
};
// Words that name a field only when nothing better does: "number" is a phone in
// a contact file, unless the file also has a phone column.
const weakNames: Partial<Record<SalesImportColumnKey, ReadonlySet<string>>> = {
  name: words("host club company brand"), instagram: words("handle username"),
  website: words("site url web link"), email: words("mail"), phone: words("number"), city: words("location"),
};
// Words that only say whose column it is, or which one. Past research and host
// IDs take none: "contact_id" is not a host ID.
const qualifiers = words("contact host organizer organization public primary main business official best company brand club lead");
const qualified: readonly SalesImportColumnKey[] = ["name", "summary", "instagram", "website", "email", "phone", "city"];
// "contact_name" is a person, not the host.
const nameQualifiers = words("host organizer organization business official company brand club lead");
const spelling: Record<string, string> = {organiser: "organizer", organisation: "organization", emails: "email",
  phones: "phone", websites: "website", sites: "site", links: "link", urls: "url", handles: "handle", numbers: "number",
  notes: "note", contacts: "contact", details: "detail", cities: "city"};

/** "contact_eMail" → ["contact", "email"]. */
function headerWords(header: string): string[] {
  const text = header.normalize("NFKD").replace(/\p{M}/gu, "").replace(/([a-z0-9])([A-Z])/gu, "$1 $2").toLowerCase()
    .replace(/(?<![a-z])e[\s_-]mail/gu, "email")
    .replace(/whats[\s_-]app/gu, "whatsapp").replace(/web[\s_-]site/gu, "website");
  const parts = text.split(/[^a-z0-9]+/u).filter(Boolean);
  if (parts.length === 1) {
    // "contactemail": one word that starts with a qualifier.
    const lead = [...qualifiers, "organiser", "organisation"].find((word) => parts[0].startsWith(word) && parts[0].length > word.length);
    const rest = lead ? parts[0].slice(lead.length) : "";
    if (lead && Object.keys(names).some((key) => isName(key as SalesImportColumnKey, rest))) {
      return [spelling[lead] ?? lead, spelling[rest] ?? rest];
    }
  }
  return parts.map((part) => spelling[part] ?? part);
}

function isName(key: SalesImportColumnKey, word: string): boolean {
  const spelled = spelling[word] ?? word;
  return names[key].has(spelled) || !!weakNames[key]?.has(spelled);
}

/** How loosely a header names a field: 0 is its own name, null is not at all. */
function looseness(key: SalesImportColumnKey, header: string[]): number | null {
  const whole = header.join("");
  if (whole === key.toLowerCase()) return 0;
  if (names[key].has(whole)) return 1;
  const allowed = key === "name" ? nameQualifiers : qualifiers;
  const core = qualified.includes(key) ? header.filter((word) => !allowed.has(word)) : header;
  const extra = header.length - core.length;
  if (extra && names[key].has(core.join(""))) return 1 + extra;
  if (weakNames[key]?.has(whole)) return 10;
  return extra && weakNames[key]?.has(core.join("")) ? 10 + extra : null;
}

export interface SalesImportColumnMatch {
  mapping: SalesCsvMapping;
  /** Fields two or more columns fit equally well, left for a person to choose. */
  unclear: Array<{key: SalesImportColumnKey; columns: number[]}>;
}

/** Matches a file's headers to import fields. The closest name wins; a tie is left unmatched. */
export function matchSalesImportColumns(headers: readonly string[]): SalesImportColumnMatch {
  const parsed = headers.map(headerWords);
  const mapping: SalesCsvMapping = {...noSalesColumns};
  const unclear: SalesImportColumnMatch["unclear"] = [];
  const fits = salesImportColumns.map(({key}) => {
    const scores = parsed.map((header) => header.length ? looseness(key, header) : null);
    const best = Math.min(...scores.map((score) => score ?? Infinity));
    return {key, best, columns: best === Infinity ? [] : scores.flatMap((score, index) => score === best ? [index] : [])};
  });
  const used = new Set<number>();
  // The surest matches choose first, so a header is never used twice.
  for (const {key, columns} of [...fits].sort((left, right) => left.best - right.best)) {
    const free = columns.filter((column) => !used.has(column));
    if (free.length === 1) {
      mapping[key] = free[0];
      used.add(free[0]);
    } else if (free.length > 1) {
      unclear.push({key, columns: free});
    }
  }
  const shown = salesImportColumns.map((column) => column.key);
  return {mapping, unclear: unclear.sort((left, right) => shown.indexOf(left.key) - shown.indexOf(right.key))};
}

/** The file's columns no field uses. They are still kept privately with each row. */
export function unusedSalesColumns(headers: readonly string[], mapping: SalesCsvMapping): number[] {
  const used = new Set(Object.values(mapping));
  return headers.flatMap((_, index) => used.has(index) ? [] : [index]);
}

export const salesColumnLabel = (headers: readonly string[], index: number) =>
  headers[index]?.trim() || `Column ${index + 1}`;
