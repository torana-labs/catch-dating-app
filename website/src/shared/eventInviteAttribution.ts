import {eventInviteStorageKey} from "./eventInviteCapture.ts";

const inviteSessionKey = "catch:event-invite-session:v1";

declare global {
  interface Window {
    /** The invitation this page was opened with, set by `eventInviteCaptureScript`. */
    catchEventInvite?: {path: string; token: string};
  }
}

function stored(key: string): string | null {
  try {
    return window.sessionStorage.getItem(key);
  } catch {
    return null;
  }
}

/**
 * The invitation this page was opened with, or null. The first script on the
 * page took it out of the address (`eventInviteCapture.ts`). It says which
 * link was opened, never who opened it.
 */
export function eventInviteToken(): string | null {
  if (typeof window === "undefined") return null;
  const path = window.location.pathname.replace(/\/+$/u, "");
  const captured = window.catchEventInvite;
  return captured?.path === path ? captured.token : stored(`${eventInviteStorageKey}:${path}`);
}

/** Whether this tab has opened any invitation: organizers' own ad tags stay off for it. */
export function openedEventInvite(): boolean {
  if (typeof window === "undefined") return false;
  return window.catchEventInvite !== undefined || stored(eventInviteStorageKey) !== null;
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
