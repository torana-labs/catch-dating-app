import {describe, expect, it} from "vitest";
import {parseSalesCsv, type SalesCsvMapping} from "../ui/salesCsv";
import {
  matchSalesImportColumns, salesImportColumns, salesImportTemplate, unusedSalesColumns, type SalesImportColumnKey,
} from "./salesImportColumns";

/** The matched fields, as field → header. */
function matched(...headers: string[]): Partial<Record<SalesImportColumnKey, string>> {
  const {mapping} = matchSalesImportColumns(headers);
  return Object.fromEntries((Object.entries(mapping) as Array<[keyof SalesCsvMapping, number]>)
    .filter(([, index]) => index >= 0).map(([key, index]) => [key, headers[index]]));
}

describe("Sales import column matching", () => {
  it("matches the columns that used to stay unmapped", () => {
    const headers = ["name", "city", "summary", "contact_instagram", "contact_email", "contact_phone", "contact_website", "fit_score"];
    expect(matched(...headers)).toEqual({name: "name", city: "city", summary: "summary", instagram: "contact_instagram",
      email: "contact_email", phone: "contact_phone", website: "contact_website"});
    expect(unusedSalesColumns(headers, matchSalesImportColumns(headers).mapping)).toEqual([7]);
  });

  it.each([
    ["instagram", ["Instagram", "IG", "insta", "Handle", "host_ig", "Organiser Instagram handle", "InstagramURL", "contactInstagram", "Social profile"]],
    ["email", ["Email", "E-mail", "e mail", "mail", "Host E-Mail Address", "contactemail", "organizer_emails"]],
    ["phone", ["Phone", "mobile", "WhatsApp", "Whats App number", "number", "contact number", "Phone / WhatsApp", "host_phone_number"]],
    ["website", ["Website", "Web site", "site", "URL", "web", "official url", "organiser_website", "Company site"]],
    ["city", ["City", "location", "host city", "City / market", "contact_location"]],
    ["name", ["Name", "Host name", "hostname", "Organiser", "organisation", "organizer_name", "Club name", "company"]],
    ["summary", ["Summary", "Notes", "host_notes", "Description"]],
    ["contact", ["Contact", "Contact route", "contact details", "Best public contact route"]],
    ["researchStatus", ["Research status", "status"]],
    ["organizerId", ["id", "host_id", "Organiser ID"]],
  ] as Array<[SalesImportColumnKey, string[]]>)("reads the usual names for %s", (key, headers) => {
    for (const header of headers) expect(matched(header), header).toEqual({[key]: header});
  });

  it.each(["instagram_followers", "source_url", "number_of_events", "email or phone", "contact_name", "contact_id", "email_sent",
    "website_status", "city_population", "phone_type", "last contacted", "event name", "twitter handle", "", "  "])(
    "doesn't guess at %j", (header) => expect(matched(header)).toEqual({}));

  it("prefers the exact name over a looser one", () => {
    expect(matched("contact_email", "Email")).toEqual({email: "Email"});
    expect(matched("WhatsApp", "number", "Phone")).toEqual({phone: "Phone"});
    expect(matched("host", "Host name")).toEqual({name: "Host name"});
    expect(matched("link", "contact_website")).toEqual({website: "contact_website"});
  });

  it("leaves equally good columns for a person to choose", () => {
    const {mapping, unclear} = matchSalesImportColumns(["name", "host_email", "contact_email", "Mobile", "WhatsApp"]);
    expect(mapping).toMatchObject({name: 0, email: -1, phone: -1});
    expect(unclear).toEqual([{key: "email", columns: [1, 2]}, {key: "phone", columns: [3, 4]}]);
  });

  it("never uses one column for two fields", () => {
    const headers = ["name", "host", "contact", "contact_number", "url", "handle", "mail", "location", "id", "status", "notes", "site"];
    const used = Object.values(matchSalesImportColumns(headers).mapping).filter((index) => index >= 0);
    expect(new Set(used).size).toBe(used.length);
  });

  it("offers a template whose every column is matched", () => {
    const [headers] = parseSalesCsv(`${salesImportTemplate}Harbor Supper Club${",".repeat(salesImportColumns.length - 1)}\n`);
    const {mapping, unclear} = matchSalesImportColumns(headers!);
    expect(unclear).toEqual([]);
    expect(salesImportColumns.map((column) => mapping[column.key])).toEqual(headers!.map((_, index) => index));
    expect(salesImportColumns.filter((column) => column.required).map((column) => column.key)).toEqual(["name"]);
  });
});
