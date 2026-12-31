import type {SalesInboundIntentsDocument} from
  "../../../platform/generated/firestoreAdminTypes";

/** The campaign a host lead came from (lead_attribution.schema.json). */
export type LeadAttribution =
  NonNullable<SalesInboundIntentsDocument["acquisitionAttribution"]>;
type Touch = LeadAttribution["firstTouch"];
type CampaignValues = Touch["values"];

const campaignKeys = ["utm_source", "utm_medium", "utm_campaign",
  "utm_content"] as const satisfies ReadonlyArray<keyof CampaignValues>;
const campaignLabel = /^[a-z0-9_]{1,64}$/u;
const isoInstant =
  /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/u;
const pagePath = /^\/[^\s?#]*$/u;

function record(value: unknown): Record<string, unknown> | null {
  return value !== null && typeof value === "object" &&
    !Array.isArray(value) ? value as Record<string, unknown> : null;
}

function instant(value: unknown): string | null {
  if (typeof value !== "string" || value.length > 40 ||
      !isoInstant.test(value)) return null;
  const at = Date.parse(value);
  return Number.isFinite(at) ? new Date(at).toISOString() : null;
}

function touchOf(value: unknown): Touch | null {
  const touch = record(value);
  const capturedAt = instant(touch?.capturedAt);
  const landingPath = touch?.landingPath;
  if (!capturedAt || typeof landingPath !== "string" ||
      landingPath.length > 512 || !pagePath.test(landingPath)) return null;
  const labels = record(touch?.values) ?? {};
  const values: CampaignValues = {};
  for (const key of campaignKeys) {
    const label = labels[key];
    if (typeof label === "string" && campaignLabel.test(label)) {
      values[key] = label;
    }
  }
  return {capturedAt, landingPath, values};
}

/**
 * The campaign a Host application or wedding enquiry came from, rebuilt from
 * the form's attribution. Kept only when the same submission says the visitor
 * allowed analytics. Referrers, full addresses, search words and click
 * identifiers are dropped.
 * @param {unknown} attribution The submission's attribution.
 * @param {unknown} consent The submission's analytics.consent.
 * @return {LeadAttribution|null} What to store, or null.
 */
export function hostLeadAttribution(attribution: unknown,
  consent: unknown): LeadAttribution | null {
  const choice = record(consent);
  const consentedAt = instant(choice?.updatedAt);
  const raw = record(attribution);
  if (choice?.analytics !== true || !consentedAt || !raw) return null;
  const lastTouch = touchOf(raw.lastTouch);
  const firstTouch = touchOf(raw.firstTouch) ?? lastTouch;
  return firstTouch && lastTouch ? {consentedAt, firstTouch, lastTouch} : null;
}

function onlyKeys(value: unknown, keys: readonly string[]): boolean {
  const found = record(value);
  return found !== null && Object.keys(found).every((key) =>
    keys.includes(key));
}

function exactTouch(value: unknown): boolean {
  const touch = record(value);
  const parsed = touchOf(value);
  const labels = record(touch?.values);
  return parsed !== null && labels !== null &&
    onlyKeys(touch, ["capturedAt", "landingPath", "values"]) &&
    onlyKeys(labels, campaignKeys) &&
    Object.keys(labels).length === Object.keys(parsed.values).length;
}

/**
 * Whether a value is the attribution contract exactly
 * (contracts/shared/lead_attribution.schema.json), for a payload checked by
 * hand.
 * @param {unknown} value The value sent.
 * @return {boolean} True when nothing is missing, extra or malformed.
 */
export function isLeadAttribution(value: unknown): value is LeadAttribution {
  const sent = record(value);
  return sent !== null && instant(sent.consentedAt) !== null &&
    onlyKeys(sent, ["consentedAt", "firstTouch", "lastTouch"]) &&
    exactTouch(sent.firstTouch) && exactTouch(sent.lastTouch);
}
