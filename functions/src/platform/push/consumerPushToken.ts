/**
 * A user's push address in one app. Installations under
 * users/{uid}/pushInstallations are the only token store: each signed-in
 * device writes one row carrying its token and app role. Single-recipient
 * senders target the most recently refreshed device of that app; for the
 * Guest app that is the device the retired users.fcmToken field tracked.
 */

export type PushAppRole = "consumer" | "host";

/** Installations scanned per user; devices beyond this are ignored. */
export const PUSH_INSTALLATION_SCAN_LIMIT = 100;

type InstallationRow = Readonly<Record<string, unknown>>;

function updatedAtMillis(value: unknown): number {
  if (value && typeof value === "object" &&
      typeof (value as {toMillis?: unknown}).toMillis === "function") {
    return (value as {toMillis: () => number}).toMillis();
  }
  if (value instanceof Date) return value.getTime();
  return 0;
}

/**
 * One app's device addresses, the most recently refreshed first.
 * @param {ReadonlyArray<InstallationRow>} installations Stored rows.
 * @param {PushAppRole} role App whose devices count.
 * @return {string[]} Distinct tokens.
 */
export function pushTokensNewestFirst(
  installations: ReadonlyArray<InstallationRow>,
  role: PushAppRole = "consumer"
): string[] {
  const devices = installations.flatMap((row) => {
    const token = typeof row.token === "string" ? row.token.trim() : "";
    return row.appRole === role && token ?
      [{token, at: updatedAtMillis(row.updatedAt)}] : [];
  });
  devices.sort((a, b) => b.at - a.at);
  return [...new Set(devices.map((device) => device.token))];
}

/**
 * Installation rows query for one user.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} uid User id.
 * @return {FirebaseFirestore.Query} Bounded installations query.
 */
export function pushInstallationsQuery(
  db: FirebaseFirestore.Firestore,
  uid: string
): FirebaseFirestore.Query {
  return db.collection(`users/${uid}/pushInstallations`)
    .limit(PUSH_INSTALLATION_SCAN_LIMIT);
}

/**
 * Reads the newest token for one app.
 * @param {FirebaseFirestore.Firestore} db Firestore.
 * @param {string} uid User id.
 * @param {PushAppRole} role App whose devices count.
 * @return {Promise<string | null>} Token, or null.
 */
export async function readPushToken(
  db: FirebaseFirestore.Firestore,
  uid: string,
  role: PushAppRole
): Promise<string | null> {
  const snapshot = await pushInstallationsQuery(db, uid).get();
  return pushTokensNewestFirst(
    snapshot.docs.map((row) => row.data()), role)[0] ?? null;
}
