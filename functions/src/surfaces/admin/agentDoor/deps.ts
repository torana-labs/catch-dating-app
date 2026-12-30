import * as admin from "firebase-admin";
import type {ConnectionDecisionDeps} from "../../../domain/sales/salesAssistant/oauth";

/** The assistant's Firebase account: nobody can sign in to it. */
async function ensureAccount(uid: string, displayName: string):
  Promise<void> {
  try {
    await admin.auth().createUser({uid, displayName});
  } catch (error) {
    if ((error as {code?: string}).code !== "auth/uid-already-exists") {
      throw error;
    }
  }
}

/** What the staff side of the door runs on in production. */
export const staffDoorDeps = (): ConnectionDecisionDeps => ({
  db: admin.firestore(), now: () => new Date(), ensureAccount,
  getUser: (uid: string) => admin.auth().getUser(uid)});
