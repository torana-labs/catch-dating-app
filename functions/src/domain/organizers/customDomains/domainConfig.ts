// @feature organizer-web-address
import {SecretManagerServiceClient} from "@google-cloud/secret-manager";
import {defineBoolean, defineString} from "firebase-functions/params";
import {cloudflareSaasProvider, CustomHostnameProviderError,
  type CustomHostnameProvider} from "./cloudflareSaas";
import {normalizeHostingTarget} from "./domainPolicy";

/** Off until our zone, its token and the Worker in front of it are ready. */
const enabled = defineBoolean("CUSTOM_DOMAINS_ENABLED", {default: false});
/** The host an organizer's CNAME points at, in our own neutral zone. */
const cnameTarget = defineString("CUSTOM_DOMAINS_CNAME_TARGET",
  {default: ""});
const zoneId = defineString("CUSTOM_DOMAINS_ZONE_ID", {default: ""});
/**
 * Pinned version of CATCH_CUSTOM_DOMAINS_TOKEN, which may edit custom
 * hostnames in that one zone and nothing else. Read when it is first needed,
 * so the Functions deploy before the secret exists.
 */
const tokenVersion = defineString("CUSTOM_DOMAINS_TOKEN_VERSION",
  {default: ""});

export interface CustomDomainSetup {
  cnameTarget: string;
  provider: CustomHostnameProvider;
}

let cached: {version: string; token: Promise<string>} | null = null;

function apiToken(version: string): Promise<string> {
  if (cached?.version === version) return cached.token;
  const token = new SecretManagerServiceClient()
    .accessSecretVersion({name: version}).then(([result]) => {
      const data = result.payload?.data;
      const value = typeof data === "string" ? data :
        data ? Buffer.from(data).toString("utf8") : "";
      if (!value.trim()) throw new Error("The token is empty.");
      return value.trim();
    }).catch(() => {
      cached = null;
      throw new CustomHostnameProviderError("unavailable",
        "The web address token can't be read.");
    });
  cached = {version, token};
  return token;
}

/** Null while the feature is off or half set up, so nothing can start. */
export function customDomainSetup(): CustomDomainSetup | null {
  if (!enabled.value()) return null;
  const target = normalizeHostingTarget(cnameTarget.value().trim());
  const zone = zoneId.value().trim();
  const version = tokenVersion.value().trim();
  if (!target || !zone || !version) return null;
  return {cnameTarget: target, provider: cloudflareSaasProvider({zoneId: zone,
    apiToken: () => apiToken(version)})};
}
