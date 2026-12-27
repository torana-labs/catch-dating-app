/** Broken, not refused: the answer carries no words for the person. */
const broken = /^(?:auth\/|functions\/(?:internal|unknown|data-loss|cancelled)$)/u;

/**
 * What went wrong, in words for the person at the screen: the server's own
 * sentence when it wrote one, otherwise [fallback]. A crash, a sign-in
 * service's code or a bare status word ("internal") never reaches the page.
 * Staff may read record words such as "revision", which the website hides.
 */
export function errorText(error: unknown, fallback: string): string {
  if (typeof error !== "object" || error === null) return fallback;
  const {code, message, name} = error as {code?: unknown; message?: unknown; name?: unknown};
  if (typeof code === "string" && broken.test(code)) return fallback;
  if (typeof name === "string" && /^(?:Type|Reference|Range|Syntax)Error$/u.test(name)) return fallback;
  const words = typeof message === "string" ? message.trim() : "";
  return /\s/u.test(words) ? words : fallback;
}
