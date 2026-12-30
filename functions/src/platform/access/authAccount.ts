import * as admin from "firebase-admin";

/**
 * One Firebase Auth account, or null when there is none. Any other failure is
 * thrown: "Auth didn't answer" must never be read as "no such person", or a
 * bill is recorded as having no address and a lead as having no match.
 * @param {string} uid Account.
 * @return {Promise<admin.auth.UserRecord|null>} The account, or null.
 */
export async function authAccountOrNull(uid: string):
  Promise<admin.auth.UserRecord | null> {
  try {
    return await admin.auth().getUser(uid);
  } catch (error) {
    if ((error as {code?: unknown}).code === "auth/user-not-found") return null;
    throw error;
  }
}
