/* eslint-disable max-len */
import {strict as assert} from "node:assert";
import {createHash} from "node:crypto";
import {test} from "node:test";
import {LinkTestDb} from "../../platform/links/linkTestDb";
import {recordLinkOpen} from "../../platform/links/siteLinks";
import {BRAND} from "../../platform/generated/brand";
import {TRACKED_LINKS_ENABLED, findEarlierOutreachLink, issueOutreachLink, linkMatches, outreachLinkMessage,
  outreachLinkNotice, trackedOutreachMessage} from "./outreachLinks";

const domain = BRAND.web.domain;
const browser = {method: "GET", purpose: null, userAgent:
  "Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15"};

async function world(channel: "message" | "email" = "message") {
  const db = new LinkTestDb();
  const link = await db.firestore.runTransaction((tx) => issueOutreachLink(tx, db.firestore,
    {draftId: "draft-1", organizerId: "org-1", channel}, "2026-12-22T10:00:00.000Z"));
  db.docs.set("salesOutreachDrafts/draft-1", {draftId: "draft-1", status: "approved", trackedLink: link});
  db.docs.set("organizerSalesAccounts/org-1", {suppressionStatus: "clear"});
  const queue = (state: string, sentAt: string | null = null) =>
    db.docs.set("salesOutreachQueue/draft-1", {state, sentAt});
  queue("sent", "2026-12-22T11:00:00.000Z");
  const open = (at = "2026-12-22T12:00:00.000Z") => recordLinkOpen(db.firestore, link.linkId, browser,
    {salesOutreach: outreachLinkMessage, broadcast: outreachLinkMessage, referral: outreachLinkMessage, approval: outreachLinkMessage,
      formBroadcast: outreachLinkMessage}, new Date(at));
  const history = () => db.under("trackedLinkEvents").map((row) => [row.sendState, row.kind]);
  return {db, link, queue, open, history};
}

test("a draft's link goes after its text and leads to the plain host page", async () => {
  const {db, link} = await world();
  assert.equal(trackedOutreachMessage("Hello.", link), `Hello.\n\n${link.url}`);
  assert.equal(trackedOutreachMessage("Hello.", null), "Hello.");
  const [stored] = db.under("trackedLinks");
  assert.deepEqual([stored.destination, stored.purpose, stored.messageKey, stored.subject],
    [{kind: "hostHome", id: null}, "salesOutreach", "draft-1", {kind: "salesAccount", id: "org-1"}]);
  assert.deepEqual([linkMatches(link, {linkId: link.linkId}), linkMatches(link, null), linkMatches(null, undefined)],
    [true, false, true]);
});

test("an open before the send is confirmed is kept apart, never lost", async () => {
  // Sent in the app, not yet confirmed in Sales; then confirmed late.
  const early = await world("email");
  early.queue("leased");
  assert.equal(await early.open(), "recorded");
  early.queue("sent", "2026-12-22T11:00:00.000Z");
  assert.equal(await early.open("2026-12-22T14:00:00.000Z"), "recorded");
  assert.deepEqual(early.history(), [["unconfirmed", "unknown"], ["confirmed", "person_likely"]]);

  const notSent = await world();
  notSent.queue("not_sent");
  await notSent.open();
  assert.equal(notSent.history()[0][0], "not_sent");

  // Copied by hand and never marked: the approval's queue entry is still ready.
  const copied = await world();
  copied.queue("ready");
  await copied.open();
  assert.deepEqual(copied.history(), [["unconfirmed", "person_likely"]]);
});

test("unapproved drafts, replaced links and suppressed, restricted or missing accounts record nothing", async () => {
  const changes: Array<(db: LinkTestDb) => void> = [
    (db) => db.docs.set("salesOutreachDrafts/draft-1", {...db.docs.get("salesOutreachDrafts/draft-1"), status: "pending_review"}),
    (db) => db.docs.set("salesOutreachDrafts/draft-1", {status: "approved", trackedLink: {linkId: "other", url: "x", expiresAt: "x"}}),
    (db) => db.docs.set("organizerSalesAccounts/org-1", {suppressionStatus: "suppressed"}),
    (db) => db.docs.delete("organizerSalesAccounts/org-1"),
    (db) => db.docs.set("salesPrivacyRestrictions/org-1", {organizerId: "org-1", status: "restricted"}),
  ];
  for (const change of changes) {
    const {db, open, history} = await world();
    change(db);
    assert.equal(await open(), "ignored", String(change));
    assert.equal(history().length, 0);
  }
});

test("an open writes nothing outside the link and its history", async () => {
  const {db, open} = await world();
  const before = new Map(db.docs);
  await open();
  const changed = [...db.docs.keys()].filter((key) => before.get(key) !== db.docs.get(key));
  assert.ok(changed.length > 0);
  assert.ok(changed.every((key) => key.startsWith("trackedLinks/")), changed.join(", "));
});

test("an address sent before links were shared still leads to the host page", async () => {
  const db = new LinkTestDb();
  const linkId = createHash("sha256").update("outreach-link\0Ab3dEf6hIj9k").digest("hex");
  db.docs.set(`salesOutreachLinks/${linkId}`, {linkId});
  assert.deepEqual(await findEarlierOutreachLink(db.firestore, "/go/Ab3dEf6hIj9k"), {path: "/host/"});
  assert.equal(await findEarlierOutreachLink(db.firestore, "/go/Zz3dEf6hIj9k"), null);
  assert.equal(await findEarlierOutreachLink(db.firestore, "/go/nope"), null);
});

test("wording that already links to the site, or is too long, gets no link", () => {
  assert.equal(outreachLinkNotice(`Have a look at ${domain}/host.`), "untracked_link_in_text");
  assert.equal(outreachLinkNotice(`See https://www.${domain} today.`), "untracked_link_in_text");
  assert.equal(outreachLinkNotice(`Our friends at not${domain}pany say hi.`), null);
  assert.equal(outreachLinkNotice("Hello there."), null);
  assert.equal(outreachLinkNotice("x".repeat(2460)), "too_long");
  assert.equal(TRACKED_LINKS_ENABLED, true, "new drafts get a link");
});
