const inviteSessionKey = "catch:event-invite-session:v1";

/** Reads the opaque invitation token without turning URL fields into identity. */
export function eventInviteTokenFromLocation(): string | null {
  if (typeof window === "undefined") return null;
  const token = new URLSearchParams(window.location.search).get("il")?.trim();
  return token && token.length <= 180 ? token : null;
}

/** Returns a browser-session signal used only to deduplicate likely-human opens. */
export function eventInviteSessionId(): string | null {
  if (typeof window === "undefined") return null;
  try {
    const stored = window.sessionStorage.getItem(inviteSessionKey);
    if (stored) return stored;
    // getRandomValues works where randomUUID is missing: older browsers and pages without HTTPS.
    const created = Array.from(crypto.getRandomValues(new Uint8Array(16)), (byte) => byte.toString(16).padStart(2, "0")).join("");
    window.sessionStorage.setItem(inviteSessionKey, created);
    return created;
  } catch {
    return null;
  }
}
