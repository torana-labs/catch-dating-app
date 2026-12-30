import {publicReader, readOrganizerDirectory} from "../../src/server/publicCatalog";
import {readIndexedDiscoveryPaths, readIndexedOrganizerPaths} from "../../src/server/discoverySitemap";
import {searchablePagePaths} from "../../src/server/searchablePages";
import {brand} from "@catch/brand";
import {approvedPlaybookPaths} from "../../src/features/playbook/model/playbookPages";

export const dynamic = "force-dynamic";
const xml = (text: string) => text.replace(/[<>&"']/g, ch => ({"<": "&lt;", ">": "&gt;", "&": "&amp;", '"': "&quot;", "'": "&apos;"})[ch]!);
export async function GET() {
  const headers = {"Cache-Control": "private, no-store", "Content-Type": "application/xml; charset=utf-8"};
  try {
    const paths = [...searchablePagePaths,
      // Without the organizer pages that are live on an address of their own.
      ...await readIndexedOrganizerPaths(await publicReader(), await readOrganizerDirectory()),
      // Redesign pages enter the sitemap only once the owner approves them (their meta.noindex is false).
      ...await approvedPlaybookPaths(),
      // Every city's new-to-the-city page, and the city-by-format pages the backend indexes (formatPages[format].indexing).
      ...await readIndexedDiscoveryPaths(await publicReader())];
    return new Response(`<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${
      [...new Set(paths)].map(path => `<url><loc>${xml(`${brand.web.origin}${path}`)}</loc></url>`).join("")}</urlset>`, {headers});
  } catch {return new Response(null, {status: 503, headers});}
}
