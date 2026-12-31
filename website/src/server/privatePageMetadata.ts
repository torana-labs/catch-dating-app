import {brand} from "@catch/brand";
import type {Metadata} from "next";
import {pageMeta} from "../app/pageMeta";
import {customDomainPage, privatePageKey, type PrivatePageFamily} from "../app/privatePages";
import {previewCardFor, previewCardImage} from "./previewCards";

/** The page draws its own title (`PrivatePage`); another host gets only the bare name. */
export function privatePageTitle(family: PrivatePageFamily): string {
  return family === customDomainPage ? brand.name : pageMeta[privatePageKey(family)].title;
}

/** The preview card comes from the page's name alone: no event, guest or token detail. */
export function privatePageMetadata(family: PrivatePageFamily): Metadata {
  const kept: Metadata = {robots: "noindex, nofollow", referrer: "no-referrer"};
  if (family === customDomainPage) return kept;
  const meta = pageMeta[privatePageKey(family)];
  const image = previewCardImage(previewCardFor(meta.canonicalPath));
  return {
    ...kept,
    description: meta.description,
    alternates: {canonical: `${brand.web.origin}${meta.canonicalPath}`},
    openGraph: {type: "website", title: meta.title, description: meta.description, images: [image]},
    twitter: {card: "summary_large_image", title: meta.title, description: meta.twitterDescription, images: [image.url]},
  };
}
