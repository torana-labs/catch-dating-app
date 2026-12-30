/** Time limits for link work, and what a log may say when it fails. */

const FAILURE_CODES = new Set(["aborted", "deadline-exceeded", "unavailable",
  "resource-exhausted", "permission-denied", "internal", "not-found",
  "failed-precondition", "already-exists"]);
// The Admin SDK reports Firestore failures with numeric gRPC codes.
const GRPC_CODES: Record<number, string> = {4: "deadline-exceeded",
  5: "not-found", 6: "already-exists", 7: "permission-denied",
  8: "resource-exhausted", 9: "failed-precondition", 10: "aborted",
  13: "internal", 14: "unavailable"};

/** A code from a closed list: never a token, path or the error's own text. */
export function failureCode(error: unknown): string {
  const raw = (error as {code?: unknown} | null)?.code;
  const code = typeof raw === "number" ? GRPC_CODES[raw] ?? "" :
    typeof raw === "string" ? raw.toLowerCase().replace(/_/gu, "-") : "";
  return FAILURE_CODES.has(code) ? code : "unknown";
}

/** Settles with the work, or fails once the time is up. */
export async function within<T>(work: Promise<T>, limitMs: number): Promise<T> {
  let timer: NodeJS.Timeout | undefined;
  const late = new Promise<never>((_resolve, reject) => {
    timer = setTimeout(() => reject(Object.assign(new Error("Out of time"),
      {code: "deadline-exceeded"})), limitMs);
  });
  try {
    return await Promise.race([work, late]);
  } finally {
    clearTimeout(timer);
  }
}
