import {brand} from "@catch/brand";

/**
 * Hosts of the retired Catch domain. They stay connected to the website so
 * old links, emails and store listings keep working, and a production runtime
 * sends every page on them to the same path on the current brand domain.
 */
export const RETIRED_WEBSITE_HOSTS: readonly string[] = [
  "catchdates.com", // brand-literal-ok: retired domain kept only to redirect
  "www.catchdates.com", // brand-literal-ok: retired domain kept only to redirect
];

export function isRetiredWebsiteHost(hostname: string | null): boolean {
  return hostname !== null && RETIRED_WEBSITE_HOSTS.includes(hostname);
}

export function isCatchWebsiteHost(hostname: string): boolean {
  const firebaseSite = hostname.match(
    /^([a-z0-9-]+)\.(?:web\.app|firebaseapp\.com)$/u)?.[1];
  const knownSite = firebaseSite === "catchdates-dev" ||
    firebaseSite === "catch-dating-app-64e51" ||
    /^(?:catchdates-dev|catch-dating-app-64e51)--[a-z0-9-]+$/u
      .test(firebaseSite ?? "");
  return hostname === brand.web.domain || hostname === new URL(brand.web.wwwOrigin).hostname ||
    isRetiredWebsiteHost(hostname) || hostname === "localhost" || hostname === "127.0.0.1" ||
    hostname === "[::1]" || knownSite;
}

/** Parse only a Host authority. Never trust Next's listen-host URL or forwarded input. */
export function requestHostname(authority: string | null): string | null {
  if (!authority || /[\s,/@?#\\]/.test(authority)) return null;
  try {
    const url = new URL(`http://${authority}`);
    return url.hostname.toLowerCase();
  } catch {return null;}
}

const PRODUCTION_FIREBASE_HOSTS: readonly string[] =
  ["catch-dating-app-64e51.web.app", "catch-dating-app-64e51.firebaseapp.com"];

/** What the Worker in front of organizers' own addresses reads: their page, and the files a page draws itself with. */
const ownAddressPath = /^\/(?:site|_next|assets|fonts)\/|^\/favicon\.ico$/u;

/**
 * Whether this is infra/custom-domain-worker reading for an organizer's own
 * address. It reads the Firebase Hosting domain, because the primary domain's
 * bot protection would take it for a bot and cannot be told otherwise. Anyone
 * may make the same request: these answers are public and hold no session.
 */
export function isOwnAddressRead(hostname: string | null, pathname: string): boolean {
  return hostname !== null && PRODUCTION_FIREBASE_HOSTS.includes(hostname) && ownAddressPath.test(pathname);
}

/**
 * The production site is also reachable on its Firebase Hosting domains, which
 * bypass the Cloudflare protection in front of the primary domain. A production
 * runtime answers those hosts with a permanent redirect to the canonical
 * domain, except for organizers' own addresses (isOwnAddressRead). Firebase's reserved `/__/` paths (Auth handlers) and API calls are
 * left alone; preview channels (`site--channel.web.app`) never redirect.
 */
export function canonicalProductionRedirect(hostname: string | null, pathname: string, search: string,
  production: boolean): string | null {
  if (!production || !hostname) return null;
  if (!PRODUCTION_FIREBASE_HOSTS.includes(hostname) && !isRetiredWebsiteHost(hostname)) return null;
  if (isOwnAddressRead(hostname, pathname)) return null;
  if (pathname.startsWith("/__/") || pathname.startsWith("/api/")) return null;
  // App link files must keep answering 200 on the retired domain, or links
  // already sent out stop opening the installed apps.
  if (pathname.startsWith("/.well-known/")) return null;
  return `${brand.web.origin}${pathname}${search}`;
}

/** Only canonical production domains may be indexed, even on a production image. */
export function isCatchIndexingHost(hostname: string | null): boolean {
  return hostname === brand.web.domain || hostname === new URL(brand.web.wwwOrigin).hostname;
}

/**
 * Hosting replaces Host with its Cloud Run target and supplies the original
 * authority in X-Forwarded-Host. This is a public routing hint, never an Auth,
 * tenant-ownership or publication grant. Private routes retain their shell and
 * every public document still passes the independent publication projection.
 * Ignore forwarding on local servers, custom hosts and unrelated runtimes.
 */
export function websiteRequestHostname(headers: Pick<Headers, "get">, service?: string): string | null {
  const host = requestHostname(headers.get("host"));
  if (!host || !["catch-website-next", "catch-website-next-preview"].includes(service ?? "")) return host;
  const backend = new RegExp(`^(?:[a-z0-9-]+---)?${service}-[a-z0-9-]+(?:\\.[a-z0-9-]+)*\\.run\\.app$`, "u");
  if (!backend.test(host)) return host;
  const forwarded = requestHostname(headers.get("x-forwarded-host"));
  // Only deployed public site hosts qualify; never forward localhost or a
  // customer domain into the public server surface.
  return forwarded && isCatchWebsiteHost(forwarded) &&
    (forwarded.endsWith(".web.app") || forwarded.endsWith(".firebaseapp.com") || isCatchIndexingHost(forwarded) ||
      isRetiredWebsiteHost(forwarded))
    ? forwarded : host;
}
