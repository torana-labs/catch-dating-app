import {
  organizerPublicationPatch,
  organizerPublicationRoute,
} from "../../../domain/organizers/mutateOrganizer";
import type {OrganizerDocument} from "../../../platform/generated/firestoreAdminTypes";
import type {SourceDocument} from "./pageModel";
import {object, type PublicDocument} from "./publicReadPolicy";

/**
 * A draft page as its owner will see it once it is published. The preview
 * changes the sources, not the rules: it hands the page builder the document
 * that publishing would leave behind, so a preview and the published page can
 * only differ where the documents do. Nothing here is stored.
 */

/** The markers that keep a demo world off the public pages. */
const demoMarkers = ["synthetic", "seedPrefix", "scenario", "demoOps",
  "demoOpsId", "demoOpsCommand"] as const;

function withoutDemoMarkers(data: PublicDocument): PublicDocument {
  const copy = {...data};
  for (const marker of demoMarkers) delete copy[marker];
  if (copy.dataOrigin === "catchDemo") delete copy.dataOrigin;
  return copy;
}

export function organizerIsPublished(data: unknown): boolean {
  return object(object(data)?.publicPage)?.publishStatus === "published";
}

/**
 * The organizer as Publish would leave it, or null when it has no city its
 * page could belong to. An organizer kept private by sales has no page route
 * yet and gets the one publishing would reserve. Whatever else would keep the
 * page from being built, such as a missing ownership record, is left as it is:
 * a preview never shows a page that publishing would not produce.
 */
export function organizerAsPublished(
  id: string, raw: unknown
): PublicDocument | null {
  const source = object(raw);
  if (!source) return null;
  const data = withoutDemoMarkers(source);
  let route;
  try {
    route = organizerPublicationRoute(id, data as unknown as OrganizerDocument);
  } catch {
    return null;
  }
  const published = organizerPublicationPatch(true);
  const name = String(data.name ?? "").trim();
  const description = String(data.description ?? "").trim();
  const city = String(data.cityName ?? "").trim();
  return {
    ...data,
    // A page needs a line about the organizer; until they write one it says
    // what the headline says.
    description: description || [name, city].filter(Boolean).join(" in "),
    appVisibility: published.appVisibility,
    publicPage: {
      seoTitle: null,
      seoDescription: null,
      lastRenderedAt: null,
      ...object(data.publicPage),
      slug: route.slug,
      citySlug: route.citySlug,
      canonicalPath: route.canonicalPath,
      publishStatus: published["publicPage.publishStatus"],
      indexStatus: published["publicPage.indexStatus"],
      robots: published["publicPage.robots"],
    },
  };
}

/**
 * An event as publishing would leave it. A private event joins the lists of a
 * page that is itself a draft. A published page keeps the lists guests see
 * today, and a private event only gets its own page, as a link-only event has.
 */
export function eventAsPublished(
  doc: SourceDocument, organizerPublished: boolean
): SourceDocument {
  const source = object(doc.data);
  if (!source) return doc;
  const data = withoutDemoMarkers(source);
  if (data.publicationState === "published") return {...doc, data};
  return {...doc, data: {...data, publicationState: "published",
    ...(organizerPublished ? {listing: "link"} : {})}};
}
