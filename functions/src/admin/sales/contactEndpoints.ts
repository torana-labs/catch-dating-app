import {instagramProfileUrl, normalizeEmail, normalizePhone} from
  "../../organizers/phoneLeads/identityKeys";
import {salesError} from "./errors";

// The ways to reach one person, each stored the way the identity keys write
// it, so the same address typed two ways is one address.

export const ENDPOINT_KINDS =
  ["email", "phone", "instagram", "website"] as const;
export type EndpointKind = typeof ENDPOINT_KINDS[number];

export interface ContactEndpoint {
  kind: EndpointKind;
  value: string;
  verificationStatus: "unverified" | "verified";
  evidenceId?: string | null;
}

const LABELS: Record<EndpointKind, string> = {email: "email address",
  phone: "phone number", instagram: "Instagram handle", website: "website"};

function url(value: string): URL | null {
  const text = value.trim();
  if (!text || /\s/u.test(text)) return null;
  try {
    const parsed = new URL(/^[a-z][a-z0-9+.-]*:\/\//iu.test(text) ? text :
      `https://${text}`);
    return ["http:", "https:"].includes(parsed.protocol) &&
      !parsed.username && !parsed.password &&
      /\.[a-z]{2,}$/iu.test(parsed.hostname) ? parsed : null;
  } catch {
    return null;
  }
}

const isInstagram = (host: string) => /(^|\.)instagram\.com$/iu.test(host);

/** A bare lower-case handle from "@name", "name" or a profile link. */
export function normalizeInstagram(value: string): string | null {
  const link = /[/:]/u.test(value) ? url(value) : null;
  if (link && !isInstagram(link.hostname)) return null;
  const handle = link ? link.pathname.split("/").filter(Boolean)[0] ?? "" :
    value;
  const profile = instagramProfileUrl(handle);
  return profile ? new URL(profile).pathname.slice(1, -1) : null;
}

/** An https address without its fragment or trailing slash. */
export function normalizeWebsite(value: string): string | null {
  const link = url(value);
  if (!link || isInstagram(link.hostname)) return null;
  link.protocol = "https:";
  link.hash = "";
  const plain = link.toString();
  return link.search ? plain : plain.replace(/\/+$/u, "");
}

function normalize(kind: EndpointKind, value: string): string | null {
  if (kind === "email") return normalizeEmail(value);
  if (kind === "instagram") return normalizeInstagram(value);
  if (kind === "website") return normalizeWebsite(value);
  // A number without its country code can't be completed safely, so it is
  // kept as typed.
  return normalizePhone(value) ??
    (/\d.*\d.*\d/u.test(value) ? value.trim() : null);
}

/** The endpoints to store: normalized, each address once. */
export function normalizeEndpoints(endpoints: readonly ContactEndpoint[]):
  ContactEndpoint[] {
  const seen = new Map<string, ContactEndpoint>();
  for (const endpoint of endpoints) {
    const value = normalize(endpoint.kind, endpoint.value);
    if (!value || value.length > 160) {
      throw salesError("invalid-argument", "endpoint_not_recognized",
        `That isn't a ${LABELS[endpoint.kind]} we can use.`,
        endpoint.kind === "website" ? "Give the full address of their own " +
          "site. An Instagram profile goes in the Instagram field." :
          `Check the ${LABELS[endpoint.kind]} and save again.`);
    }
    const key = `${endpoint.kind}\u0000${value}`;
    if (!seen.has(key)) seen.set(key, {...endpoint, value});
  }
  return [...seen.values()];
}

/** Which channels exist, without any address. */
export function endpointKinds(endpoints: unknown): EndpointKind[] {
  const kinds = (Array.isArray(endpoints) ? endpoints : [])
    .map((endpoint: {kind?: unknown}) => endpoint?.kind);
  return ENDPOINT_KINDS.filter((kind) => kinds.includes(kind));
}

/**
 * What identifies a person wherever they appear: their shared record and the
 * addresses that are theirs. A website is a business's, not a person's.
 * Kept only on a relationship where they said no (doNotContactKeys).
 */
export function personKeys(contactId: string | null, endpoints: unknown,
  handle: string | null = null): string[] {
  const own = (Array.isArray(endpoints) ? endpoints : []) as
    Array<{kind?: unknown; value?: unknown}>;
  return [...new Set([...(contactId ? [`contact:${contactId}`] : []),
    ...own.flatMap(({kind, value}) => ["email", "phone", "instagram"]
      .includes(String(kind)) && typeof value === "string" ?
      [`${String(kind)}:${value.toLowerCase()}`] : []),
    ...(handle ? [`instagram:${handle.replace(/^@/u, "").toLowerCase()}`] :
      [])])].slice(0, 30);
}
