// @feature organizer-web-address
import type {CustomDomainRecord} from "./domainPolicy";

/**
 * The only code that talks to Cloudflare for SaaS (#1110). It adds, reads and
 * deletes one exact custom hostname in our own zone; it never decides whether
 * a hostname may be served. Its answers are evidence the registry checks
 * again. Errors never carry the token or the request.
 */
export interface ProviderHostname {
  id: string;
  hostname: string;
  hostnameStatus: string | null;
  sslStatus: string | null;
  errors: string[];
}

export interface CustomHostnameProvider {
  /** The hostname's entry, created if there is none. Safe to repeat. */
  ensure(hostname: string): Promise<ProviderHostname>;
  /** Null once the provider no longer has it. */
  read(id: string): Promise<ProviderHostname | null>;
  /** Deleting one that is already gone succeeds. */
  remove(id: string): Promise<void>;
}

/** "unavailable" is worth trying again; "refused" needs a person. */
export class CustomHostnameProviderError extends Error {
  constructor(readonly kind: "unavailable" | "refused", message: string) {
    super(message);
  }
}

const API = "https://api.cloudflare.com/client/v4";
const TIMEOUT_MS = 10_000;
const MAX_ERRORS = 10;
const MAX_ERROR_LENGTH = 500;
const HEX_ID = /^[a-f0-9]{32}$/u;
const HOSTNAME_ID = /^[A-Za-z0-9-]{8,64}$/u;
const STATUS_TOKEN = /^[a-z][a-z0-9_]{0,63}$/u;

type Json = Record<string, unknown>;

function object(value: unknown): Json {
  return value !== null && typeof value === "object" &&
    !Array.isArray(value) ? value as Json : {};
}

function statusToken(value: unknown): string | null {
  return typeof value === "string" && STATUS_TOKEN.test(value) ? value : null;
}

function errorTexts(result: Json): string[] {
  const hostnameErrors = Array.isArray(result.verification_errors) ?
    result.verification_errors : [];
  const certificate = object(result.ssl).validation_errors;
  const certificateErrors = Array.isArray(certificate) ?
    certificate.map((entry) => object(entry).message) : [];
  return [...hostnameErrors, ...certificateErrors]
    .filter((text): text is string =>
      typeof text === "string" && text.trim() !== "")
    .slice(0, MAX_ERRORS)
    .map((text) => text.trim().slice(0, MAX_ERROR_LENGTH));
}

function providerHostname(raw: unknown): ProviderHostname {
  const result = object(raw);
  if (typeof result.id !== "string" || !HOSTNAME_ID.test(result.id) ||
      typeof result.hostname !== "string") {
    throw new CustomHostnameProviderError("unavailable",
      "The provider answered with an entry we can't read.");
  }
  return {id: result.id, hostname: result.hostname.toLowerCase(),
    hostnameStatus: statusToken(result.status),
    sslStatus: statusToken(object(result.ssl).status),
    errors: errorTexts(result)};
}

/** What the record keeps of a provider answer. */
export function providerStatusOf(seen: ProviderHostname,
  observedAtMillis: number): NonNullable<CustomDomainRecord["providerStatus"]> {
  return {hostname: seen.hostnameStatus, ssl: seen.sslStatus,
    errors: seen.errors, observedAtMillis};
}

export function cloudflareSaasProvider(config: {
  zoneId: string; apiToken: () => Promise<string>; fetch?: typeof fetch;
}): CustomHostnameProvider {
  const {zoneId, apiToken} = config;
  const send = config.fetch ?? fetch;
  if (!HEX_ID.test(zoneId)) {
    throw new CustomHostnameProviderError("refused",
      "The web address provider isn't set up.");
  }
  const base = `${API}/zones/${zoneId}/custom_hostnames`;

  async function call(method: "GET" | "POST" | "DELETE", url: string,
    body?: Json): Promise<{status: number; result: unknown}> {
    const token = await apiToken();
    let response: Response;
    let answer: Json;
    try {
      response = await send(url, {method, redirect: "error",
        signal: AbortSignal.timeout(TIMEOUT_MS),
        headers: {"Authorization": `Bearer ${token}`,
          ...(body ? {"Content-Type": "application/json"} : {})},
        ...(body ? {body: JSON.stringify(body)} : {})});
      answer = object(await response.json().catch(() => null));
    } catch {
      throw new CustomHostnameProviderError("unavailable",
        "The web address provider didn't answer.");
    }
    if (response.status === 404) return {status: 404, result: null};
    if (response.ok && answer.success === true) {
      return {status: response.status, result: answer.result};
    }
    if (response.status === 409) return {status: 409, result: null};
    const codes = (Array.isArray(answer.errors) ? answer.errors : [])
      .map((entry) => object(entry).code)
      .filter((code) => typeof code === "number").slice(0, 5);
    throw new CustomHostnameProviderError(
      response.status === 429 || response.status >= 500 ?
        "unavailable" : "refused",
      `The web address provider refused (${response.status}` +
      `${codes.length ? `, ${codes.join(", ")}` : ""}).`);
  }

  async function find(hostname: string): Promise<ProviderHostname | null> {
    const {result} = await call("GET",
      `${base}?hostname=${encodeURIComponent(hostname)}&per_page=50`);
    // The filter also matches longer names, so compare each one exactly.
    return (Array.isArray(result) ? result : []).map(providerHostname)
      .find((entry) => entry.hostname === hostname) ?? null;
  }

  return {
    async ensure(hostname) {
      const existing = await find(hostname);
      if (existing) return existing;
      const {status, result} = await call("POST", base, {hostname,
        // The CNAME is proven before this runs, so the certificate can be
        // issued over HTTP and the organizer adds no further records.
        ssl: {method: "http", type: "dv",
          settings: {min_tls_version: "1.2"}}});
      if (status !== 409 && status !== 404) return providerHostname(result);
      const added = await find(hostname);
      if (added) return added;
      throw new CustomHostnameProviderError("refused",
        "The web address provider has this address elsewhere.");
    },
    async read(id) {
      if (!HOSTNAME_ID.test(id)) return null;
      const {status, result} = await call("GET", `${base}/${id}`);
      return status === 404 ? null : providerHostname(result);
    },
    async remove(id) {
      if (HOSTNAME_ID.test(id)) await call("DELETE", `${base}/${id}`);
    },
  };
}
