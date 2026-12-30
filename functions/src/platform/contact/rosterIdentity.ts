import {createHash} from "crypto";

// The two keys every roster source shares: a normalized guest phone and the
// attendee id derived from an event and a stable per-guest key.

function stringOrNull(value: unknown): string | null {
  if (typeof value !== "string") return null;
  const normalized = value.trim();
  return normalized.length === 0 ? null : normalized;
}

export function normalizeRosterPhone(
  value: string | null | undefined
): {value: string | null; issue: string | null} {
  const input = stringOrNull(value);
  if (input === null) return {value: null, issue: null};
  let normalized = input.replace(/[^\d+]/g, "");
  if (normalized.startsWith("00")) normalized = `+${normalized.slice(2)}`;
  if (!normalized.startsWith("+")) {
    const digits = normalized.replace(/^0+/, "");
    normalized = digits.length === 10 ? `+91${digits}` : `+${digits}`;
  }
  if (!/^\+[1-9][0-9]{7,14}$/.test(normalized)) {
    return {
      value: null,
      issue: "Use a complete phone number with country code.",
    };
  }
  return {value: normalized, issue: null};
}

export function eventAttendeeId(eventId: string, stableKey: string): string {
  return `att_${createHash("sha256")
    .update(`${eventId}|${stableKey}`).digest("hex").slice(0, 48)}`;
}
