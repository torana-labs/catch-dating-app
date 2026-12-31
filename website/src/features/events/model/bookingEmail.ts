/** What the server takes as an address; the box may also stay empty. */
const address = /^[^\s@]+@[^\s@.]+(?:\.[^\s@.]+)+$/u;

/** The address to send with a booking: undefined when the box is empty, null when it is not an address. */
export function bookingEmail(typed: string): string | undefined | null {
  const email = typed.trim().toLowerCase();
  if (!email) return undefined;
  return email.length <= 320 && address.test(email) ? email : null;
}
