import assert from "node:assert/strict";
import {randomUUID} from "node:crypto";
import test from "node:test";
import {deleteApp, initializeApp} from "firebase-admin/app";
import {Timestamp} from "firebase-admin/firestore";
import {getEmulatorFirestore} from "../../platform/testing/emulatorFirestore";
import {followerReachedWhatsappLimit} from
  "./organizerFollowerWhatsappAllowance";

const day = 24 * 60 * 60 * 1000;

test("a follower gets at most 4 WhatsApp messages in 30 days, two at once " +
  "included", {skip: !process.env.FIRESTORE_EMULATOR_HOST}, async () => {
  const organizerId = `org-${randomUUID()}`;
  const app = initializeApp({projectId: "demo-catch-follower-limit"},
    organizerId);
  const db = getEmulatorFirestore(app);
  const now = Timestamp.now();
  const ago = (days: number) =>
    Timestamp.fromMillis(now.toMillis() - days * day);
  const rows = db.collection("organizerCampaignRecipients");
  const put = (id: string, status: string, sent: Timestamp | null,
    {uid = "fan", written = sent ?? now} = {}) =>
    rows.doc(`${organizerId}-${id}`).set({organizerId, status,
      followerRecipient: {uid, postId: id}, acceptedAt: sent,
      createdAt: written, updatedAt: written});
  /** What the send's claim does: count, then mark the row as being sent. */
  const claim = (id: string) => db.runTransaction(async (tx) => {
    const recipientId = `${organizerId}-${id}`;
    if (await followerReachedWhatsappLimit({db, tx, organizerId, recipientId,
      followerUid: "fan", now, timestampFromMillis: Timestamp.fromMillis})) {
      return "withheld";
    }
    tx.update(rows.doc(recipientId), {status: "sending", updatedAt: now});
    return "sending";
  });
  try {
    await Promise.all([
      put("read", "read", ago(2)),
      // Written 31 days ago, sent a day later: still inside the window.
      put("waited", "delivered", ago(29.5), {written: ago(31)}),
      // The answer was lost, so it may have arrived.
      put("lost", "sending", null, {written: ago(5)}),
      // None of these count.
      put("old", "read", ago(30.1)), put("failed", "failed", ago(3)),
      put("unsent", "pending", null), put("held", "suppressed", null),
      put("other", "read", ago(1), {uid: "somebody-else"}),
      put("one", "pending", null), put("two", "pending", null),
    ]);
    const both = await Promise.all([claim("one"), claim("two")]);
    assert.deepEqual(both.sort(), ["sending", "withheld"]);
    // The one that went out may be claimed again after a lost answer.
    const sent = (await rows.where("organizerId", "==", organizerId).get())
      .docs.find((doc) => doc.data().status === "sending" &&
        !doc.id.endsWith("lost"))!;
    assert.equal(await claim(sent.id.slice(organizerId.length + 1)),
      "sending");
    assert.equal(await claim("unsent"), "withheld");
  } finally {
    const mine = await rows.where("organizerId", "==", organizerId).get();
    await Promise.all(mine.docs.map((doc) => doc.ref.delete()));
    await deleteApp(app);
  }
});
