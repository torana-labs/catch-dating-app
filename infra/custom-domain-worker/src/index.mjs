// The edge in front of organizers' own web addresses (#1110). An organizer's
// address points at our Cloudflare for SaaS zone, and this Worker serves their
// one page there from the website's `/site/<hostname>` route. Everything else
// sends the visitor to the main site. It keeps no data and holds no secret:
// the hostname only looks up a public page, and the website decides whether
// one is live. Setup, limits and rollback: README.md in this directory.

/** The only request headers the website sees. Never cookies or a sign-in. */
export const FORWARDED_HEADERS = Object.freeze([
  "accept", "accept-language", "accept-encoding", "user-agent", "if-none-match", "if-modified-since",
]);

/** What the page needs from the website to draw itself. */
const PAGE_FILE = /^\/(?:_next|assets|fonts)\/|^\/favicon\.ico$/u;

/**
 * For every HTML answer. The page posts nothing and nobody else frames it. No
 * Strict-Transport-Security: the address is the organizer's, and it must keep
 * working however they serve it after they leave.
 */
export const HTML_HEADERS = Object.freeze({
  "content-security-policy": "base-uri 'none'; form-action 'none'; frame-ancestors 'none'; object-src 'none'",
  "permissions-policy": "camera=(), geolocation=(), microphone=(), payment=()",
  "referrer-policy": "strict-origin-when-cross-origin",
  "x-content-type-options": "nosniff",
  "x-frame-options": "DENY",
});

/**
 * A setting as a bare https origin, so a bad value stops here and not at a
 * visitor's link. SITE_ORIGIN is the main site, where visitors are sent.
 * PAGE_ORIGIN is the same website on Firebase Hosting, where this Worker reads:
 * the main site's bot protection would take it for a bot.
 */
export function originSetting(env, name) {
  const value = env[name];
  const origin = URL.canParse(value ?? "") ? new URL(value).origin : null;
  if (!origin?.startsWith("https://") || origin !== value) {
    throw new Error(`${name} must be an https origin, with no path (infra/custom-domain-worker/README.md)`);
  }
  return origin;
}

function plain(status, body, headers = {}) {
  return new Response(body, {status, headers: {"content-type": "text/plain; charset=utf-8", "cache-control": "no-store", ...headers}});
}

function redirect(status, location) {
  return new Response(null, {status, headers: {location, "cache-control": "no-store"}});
}

const unavailable = () => plain(503, "This page is not available right now. Please try again in a minute.\n", {"retry-after": "30"});

/** One request to the website, passed back as it came, without its cookies. */
async function fromSite(path, request, {site, pages}, fetchImpl) {
  const url = `${pages}${path}`;
  const headers = new Headers();
  for (const name of FORWARDED_HEADERS) {
    const value = request.headers.get(name);
    if (value !== null) headers.set(name, value);
  }
  let upstream;
  try {
    // A redirect is the visitor's to follow, never the Worker's.
    upstream = await fetchImpl(url, {method: request.method, headers, redirect: "manual"});
  } catch (error) {
    console.error(`The website did not answer: ${error?.message ?? error}`);
    return unavailable();
  }
  // PAGE_ORIGIN points behind bot protection after all (README, "Bot protection").
  if (upstream.headers.has("cf-mitigated")) {
    console.error(`The website's protection stopped this Worker: ${upstream.headers.get("cf-mitigated")}`);
    return unavailable();
  }
  const answer = new Response(upstream.body, upstream);
  answer.headers.delete("set-cookie");
  const location = answer.headers.get("location");
  // A redirect within the website means the main site, never the organizer's address or where we read.
  if (location !== null && URL.canParse(location, url)) {
    const target = new URL(location, url);
    answer.headers.set("location", target.origin === pages ? `${site}${target.pathname}${target.search}` : target.href);
  }
  if (answer.headers.get("content-type")?.startsWith("text/html")) {
    for (const [name, value] of Object.entries(HTML_HEADERS)) answer.headers.set(name, value);
  }
  return answer;
}

/**
 * Answers one request. The hostname comes from the address Cloudflare routed,
 * never from a header the visitor can write.
 */
export async function handle(request, env, fetchImpl = fetch) {
  const site = originSetting(env, "SITE_ORIGIN");
  const origins = {site, pages: originSetting(env, "PAGE_ORIGIN")};
  const url = new URL(request.url);
  const {hostname, pathname, search} = url;
  if (request.method !== "GET" && request.method !== "HEAD") return plain(405, "Method not allowed\n", {allow: "GET, HEAD"});
  if (url.protocol === "http:") return redirect(301, `https://${hostname}${pathname}${search}`);
  if (pathname === "/") return fromSite(`/site/${encodeURIComponent(hostname)}`, request, origins, fetchImpl);
  if (PAGE_FILE.test(pathname)) return fromSite(`${pathname}${search}`, request, origins, fetchImpl);
  if (pathname === "/robots.txt") {
    return plain(200, request.method === "HEAD" ? null : "User-agent: *\nAllow: /\n", {"cache-control": "public, max-age=3600"});
  }
  return redirect(302, `${site}${pathname}${search}`);
}

export default {
  async fetch(request, env) {
    return handle(request, env);
  },
};
