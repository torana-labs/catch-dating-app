import {pageMeta} from "../app/pageMeta";
import {previewCardFor, previewCardImage} from "./previewCards";
import {brand} from "@catch/brand";

const families = {
  join: "event_runtime", booking: "event_booking", offer: "event_offer", account: "account",
  "event-update": "event_assistance", rehearse: "event_rehearsal", invite: "event_invite",
  rsvp: "household_rsvp", f: "public_form", demo: "sales_demo",
  itinerary: "programme_link", ids: "programme_link", hotel: "programme_link",
  trip: "programme_link", runsheet: "programme_link", hampers: "programme_link",
  family: "programme_link",
  // Under /host/, only the owner's billing (/host/billing/), the connected agents (/host/agents/) and
  // the event review (/host/events/review/);
  // every other /host/ path is a public page.
  host: "host_billing",
  "host-agents": "host_agents",
  "event-review": "event_review",
  // The agent consent page (/agents/connect/) only.
  agents: "agent_connect",
  // The walkthrough booking's manage page (/start/walkthrough/manage/) only.
  start: "walkthrough_manage",
} as const;

/** Only a public route-family enum enters the rewrite; never the credential URL. */
export function privateShellFamily(pathname: string): keyof typeof families | null {
  if (/^\/host\/agents\/?$/.test(pathname)) return "host-agents";
  if (/^\/host\/events\/review\/?$/.test(pathname)) return "event-review";
  const first = pathname.split("/")[1];
  if (first === "host-agents" || first === "event-review" || !Object.hasOwn(families, first) || (first === "offer" && !/^\/offer\/?$/.test(pathname)) ||
    (first === "account" && !/^\/account\/?$/.test(pathname)) ||
    (first === "host" && !/^\/host\/billing\/?$/.test(pathname)) ||
    (first === "agents" && !/^\/agents\/connect\/?$/.test(pathname)) ||
    (first === "start" && !/^\/start\/walkthrough\/manage\/?$/.test(pathname))) return null;
  return first as keyof typeof families;
}

/**
 * The family of the shell request. A rewrite that Next proxies back to itself
 * arrives as `/private-shell?surface=<family>`. An internal rewrite, which is
 * what Cloud Run gets, keeps the visitor's original URL in the handler and drops
 * the rewrite's query, so the family comes from that original path instead.
 */
export function privateShellSurface(url: URL): keyof typeof families | null {
  const surface = url.searchParams.get("surface");
  if (surface !== null) return Object.hasOwn(families, surface) ? surface as keyof typeof families : null;
  return privateShellFamily(url.pathname);
}

/** The shell is the terminal rewrite target and holds no credential. */
export function isPrivateShellPath(pathname: string): boolean {
  return pathname.replace(/\/+$/, "") === "/private-shell";
}

export function privateShellHead(family: string | null): string {
  if (!family || !Object.hasOwn(families, family)) return `<title>${brand.name}</title>`;
  const meta = pageMeta[families[family as keyof typeof families]];
  const escape = (value: string) => value.replace(/[&<>"']/g, character => ({
    "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
  })[character]!);
  // The preview card is chosen by family alone: no event, guest or token detail.
  const image = previewCardImage(previewCardFor(meta.canonicalPath));
  return `<title>${escape(meta.title)}</title><meta name="description" content="${escape(meta.description)}"><link rel="canonical" href="${brand.web.origin}${escape(meta.canonicalPath)}">` +
    `<meta property="og:type" content="website"><meta property="og:title" content="${escape(meta.title)}"><meta property="og:description" content="${escape(meta.description)}">` +
    `<meta property="og:image" content="${escape(image.url)}"><meta property="og:image:width" content="${image.width}"><meta property="og:image:height" content="${image.height}"><meta property="og:image:alt" content="${escape(image.alt)}">` +
    `<meta name="twitter:card" content="summary_large_image"><meta name="twitter:title" content="${escape(meta.title)}"><meta name="twitter:description" content="${escape(meta.twitterDescription)}"><meta name="twitter:image" content="${escape(image.url)}">`;
}
