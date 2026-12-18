export type SalesEndpointKind =
  "email" | "phone" | "instagram" | "website";

export interface SalesEndpoint {
  kind: SalesEndpointKind;
  value: string;
  verificationStatus: "unverified" | "verified";
  evidenceId?: string | null;
}

/**
 * Normalised identity key for exact-match dedupe,
 * e.g. `instagram:example.club`.
 * @param {SalesEndpointKind} kind Endpoint kind.
 * @param {string} value Raw endpoint value.
 * @return {string|null} Normalised key, or null if invalid.
 */
export function identityKey(
  kind: SalesEndpointKind, value: string): string | null {
  const raw = value.trim();
  if (!raw) return null;
  switch (kind) {
  case "email": {
    const v = raw.toLowerCase();
    return /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(v) ?
      `email:${v}` : null;
  }
  case "phone": {
    const digits = raw.replace(/[^\d+]/g, "");
    const national = digits.replace(/^0+/, "");
    const v = digits.startsWith("+") ? digits : `+91${national}`;
    return /^\+\d{10,15}$/.test(v) ? `phone:${v}` : null;
  }
  case "instagram": {
    const v = raw.replace(/^@/, "").toLowerCase();
    return /^[a-z0-9._]{1,30}$/.test(v) ?
      `instagram:${v}` : null;
  }
  case "website": {
    try {
      const url = raw.startsWith("http") ? raw : `https://${raw}`;
      const host = new URL(url).hostname
        .toLowerCase().replace(/^www\./, "");
      return host.includes(".") ? `website:${host}` : null;
    } catch {
      return null;
    }
  }
  }
}

/**
 * Deduplicated, sorted identity keys for a set of endpoints.
 * @param {SalesEndpoint[]} endpoints Endpoints to normalise.
 * @return {string[]} Sorted unique identity keys.
 */
export function identityKeys(
  endpoints: SalesEndpoint[] = []): string[] {
  const keys = endpoints
    .map((e) => identityKey(e.kind, e.value))
    .filter((k): k is string => k !== null);
  return [...new Set(keys)].sort();
}
