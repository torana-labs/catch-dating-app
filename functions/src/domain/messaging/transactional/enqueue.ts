import type {Firestore, Transaction} from "firebase-admin/firestore";
import {operationContentHash as hash} from "../../../platform/operations/durableActions";
import {
  messages,
  messageId,
  newIntent,
  newMessage,
  parseMessage,
  type Context,
  type Lane,
  type Message,
} from "./model";

/**
 * The bridge's one way in. Stages one outbox record per lane inside the
 * caller's transaction, so the fact a message reports and the message commit
 * together. Every read happens in prepare, every write in the returned
 * commit, as Firestore transactions require. Enqueuing a lane again changes
 * nothing; a lane whose message is already sent is never sent again.
 * @param {Firestore} db Firestore.
 * @param {Transaction} tx The caller's transaction.
 * @param {object} input Message context, lanes and when the fact happened.
 * @return {Promise<object>} The message ids and the write to stage.
 */
export async function prepareTransactionalMessages(
  db: Firestore,
  tx: Transaction,
  input: {context: Context; lanes: readonly Lane[]; createdAt: number;
    now: number;
    /** Hold it until then, such as the morning. */
    notBefore?: number},
): Promise<{messageIds: string[]; commit: () => void}> {
  const proposed: Message[] = input.lanes.map((lane) =>
    newMessage(newIntent(input.context, lane, input.createdAt), input.now,
      input.notBefore));
  const snapshots = await Promise.all(proposed.map((message) =>
    tx.get(db.collection(messages).doc(message.messageId))));
  const fresh = proposed.filter((message, index) => {
    const old = snapshots[index];
    if (!old.exists) return true;
    if (hash(parseMessage(old.data()).intent) !== hash(message.intent)) {
      throw new Error("Transactional message identity has other content");
    }
    return false;
  });
  return {
    messageIds: proposed.map((message) => message.messageId),
    commit: () => fresh.forEach((message) =>
      tx.create(db.collection(messages).doc(message.messageId), message)),
  };
}

/**
 * The outbox ids a message's lanes have, without reading anything.
 * @param {Context} context Message context.
 * @param {Lane[]} lanes Lanes.
 * @param {number} createdAt When the fact happened.
 * @return {string[]} Message ids.
 */
export function transactionalMessageIds(context: Context,
  lanes: readonly Lane[], createdAt: number): string[] {
  return lanes.map((lane) => messageId(newIntent(context, lane, createdAt)));
}
