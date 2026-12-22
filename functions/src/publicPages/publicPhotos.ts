import {publicHttpsUrl} from "./publicReadPolicy";

/** A host's uploaded photo as public pages carry it, without its storage. */
export interface PublicPhoto {
  url: string;
  thumbnailUrl: string | null;
}

/** The page contract's bound on a picture's address. */
const maxUrlLength = 2048;

function pictureUrl(value: unknown): string | null {
  const url = publicHttpsUrl(value);
  return url && url.length <= maxUrlLength ? url : null;
}

/**
 * An uploaded photo fit for a public page: an https picture whose moderation,
 * once it has any, approved it. The same rule event photos follow.
 */
function publicPhoto(value: unknown): PublicPhoto | null {
  if (!value || typeof value !== "object" || Array.isArray(value)) return null;
  const photo = value as {
    url?: unknown; thumbnailUrl?: unknown; moderation?: unknown;
  };
  if (photo.moderation &&
      (photo.moderation as {status?: unknown}).status !== "approved") {
    return null;
  }
  const url = pictureUrl(photo.url);
  return url ? {url, thumbnailUrl: pictureUrl(photo.thumbnailUrl)} : null;
}

/** The photos a page may show, in the host's order, up to `limit`. */
export function publicPhotos(value: unknown, limit: number): PublicPhoto[] {
  if (!Array.isArray(value)) return [];
  const position = (photo: unknown) => {
    const at = (photo as {position?: unknown} | null)?.position;
    return typeof at === "number" ? at : Number.MAX_SAFE_INTEGER;
  };
  return [...value].sort((a, b) => position(a) - position(b))
    .flatMap((photo) => publicPhoto(photo) ?? []).slice(0, limit);
}

/** The logo's smaller picture when it has one, as the app shows it. */
export function publicLogoUrl(value: unknown): string | null {
  const logo = publicPhoto(value);
  return logo ? logo.thumbnailUrl ?? logo.url : null;
}
