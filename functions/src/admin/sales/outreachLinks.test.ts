/* eslint-disable max-len */
import {strict as assert} from "node:assert";
import {test} from "node:test";
import {contractValidator} from "../../shared/contractTestValidators";
import {BRAND} from "../../shared/generated/brand";

const domain = BRAND.web.domain;
import {
  MAX_RECORDED_OPENS, OUTREACH_LINK_DESTINATION, TRACKED_LINKS_ENABLED,
  classifyOpen, mintOutreachLink, newOutreachLinkToken, outreachLinkId,
  outreachLinkNotice, outreachLinkToken, readOutreachLinkOpens,
  recordOutreachLinkOpen, summarizeOutreachLinkOpens, trackedOutreachMessage,
} from "./outreachLinks";

type Doc = Record<string, unknown>;

class Ref {
  constructor(readonly db: MemoryDb, readonly path: string) {}
  get id() {
    return this.path.split("/").at(-1)!;
  }
  collection(name: string) {
    return new Collection(this.db, `${this.path}/${name}`);
  }
}
class Collection {
  private cap = Infinity;
  constructor(readonly db: MemoryDb, readonly path: string) {}
  doc(id: string) {
    return new Ref(this.db, `${this.path}/${id}`);
  }
  limit(value: number) {
    this.cap = value;
    return this;
  }
  async get() {
    const docs = [...this.db.docs.entries()].filter(([key]) =>
      key.startsWith(`${this.path}/`) && !key.slice(this.path.length + 1).includes("/"))
      .slice(0, this.cap).map(([, value]) => ({data: () => value}));
    return {docs, size: docs.length};
  }
}
class Tx {
  writes: Array<() => void> = [];
  constructor(readonly db: MemoryDb) {}
  async get(ref: Ref) {
    const data = this.db.docs.get(ref.path);
    return {id: ref.id, exists: data !== undefined, data: () => data};
  }
  create(ref: Ref, value: Doc) {
    if (this.db.docs.has(ref.path)) throw new Error(`exists: ${ref.path}`);
    this.writes.push(() => this.db.docs.set(ref.path, value));
  }
  update(ref: Ref, patch: Doc) {
    const current = this.db.docs.get(ref.path);
    if (!current) throw new Error(`missing: ${ref.path}`);
    this.writes.push(() => this.db.docs.set(ref.path, {...current, ...patch}));
  }
}
class MemoryDb {
  docs = new Map<string, Doc>();
  failReads = false;
  collection(name: string) {
    return new Collection(this, name);
  }
  async runTransaction<T>(run: (tx: Tx) => Promise<T>): Promise<T> {
    if (this.failReads) throw new Error("unavailable");
    const tx = new Tx(this);
    const result = await run(tx);
    for (const write of tx.writes) write();
    return result;
  }
}

const minted = "2026-12-22T10:00:00.000Z";
const token = "Ab3dEf6hIj9k";
const browser = {method: "GET", purpose: null, userAgent:
  "Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15"};
const instagram = {...browser, userAgent: `${browser.userAgent} Instagram 360.0.0.0`};

function world(channel: "message" | "email" = "message") {
  const db = new MemoryDb();
  const fs = db as unknown as FirebaseFirestore.Firestore;
  const tx = new Tx(db);
  const link = mintOutreachLink(tx as unknown as FirebaseFirestore.Transaction,
    fs, {draftId: "draft-1", organizerId: "org-1", opportunityId: "opp-1",
      channel}, minted, token);
  for (const write of tx.writes) write();
  db.docs.set("salesOutreachDrafts/draft-1", {draftId: "draft-1",
    status: "approved", trackedLink: link});
  db.docs.set("organizerSalesAccounts/org-1", {suppressionStatus: "clear"});
  db.docs.set("salesOutreachQueue/draft-1", {state: "sent",
    sentAt: "2026-12-22T11:00:00.000Z", lease: null});
  let opens = 0;
  const open = (request = browser, at = "2026-12-22T12:00:00.000Z",
    path = `/go/${token}`) => recordOutreachLinkOpen(fs, path, request,
    new Date(at), () => `open-${++opens}`);
  const linkDoc = () => db.docs.get(`salesOutreachLinks/${link.linkId}`)!;
  const openDocs = () => [...db.docs.entries()].filter(([key]) =>
    key.includes("/outreachLinkOpens/")).map(([, value]) => value);
  return {db, link, open, linkDoc, openDocs};
}

test("tokens are twelve unbiased base62 characters with no other content",
  () => {
    for (let index = 0; index < 50; index++) {
      assert.match(newOutreachLinkToken(), /^[A-Za-z0-9]{12}$/u);
    }
    // Bytes of 248 and above are dropped rather than wrapped.
    const bytes = [255, 249, 248, ...Array.from({length: 21}, (_, i) => i)];
    assert.equal(newOutreachLinkToken(() => Buffer.from(bytes)),
      "ABCDEFGHIJKL");
    assert.equal(outreachLinkId(token), outreachLinkId(token));
    assert.notEqual(outreachLinkId(token), outreachLinkId("Ab3dEf6hIj9K"));
  });

test("only an exact /go/<token> path yields a token", () => {
  assert.equal(outreachLinkToken(`/go/${token}`), token);
  assert.equal(outreachLinkToken(`/go/${token}/`), token);
  for (const path of [`/go/${token}x`, "/go/short", `/go/${token}/more`,
    `/host/${token}`, `/go/${token.slice(0, 11)}-`, null, 42]) {
    assert.equal(outreachLinkToken(path), null, String(path));
  }
});

test("a minted link is private, keyed by a hash, and holds no token", () => {
  const {link, linkDoc} = world();
  assert.match(link.url, /^https:\/\/[a-z0-9.-]+\/go\/Ab3dEf6hIj9k$/u);
  assert.equal(link.expiresAt, "2027-04-21T10:00:00.000Z");
  assert.equal(link.linkId, outreachLinkId(token));
  assert.equal(JSON.stringify(linkDoc()).includes(token), false);
  // Deleted 180 days after the link stops recording.
  assert.equal((linkDoc().deleteAt as Date).toISOString(), "2027-10-18T10:00:00.000Z");
  const validate = contractValidator("SalesOutreachLinkDocument");
  const deleteAt = {_seconds: (linkDoc().deleteAt as Date).getTime() / 1000, _nanoseconds: 0};
  assert.equal(validate({...linkDoc(), deleteAt}), true, JSON.stringify(validate.errors));
  assert.equal(trackedOutreachMessage("Hello.", link), `Hello.\n\n${link.url}`);
  assert.equal(trackedOutreachMessage("Hello.", null), "Hello.");
});

test("previews, scanners and prefetches count as automated, not people", () => {
  const cases: Array<[Record<string, string | null>, string]> = [
    [{method: "HEAD"}, "head_request"],
    [{purpose: "prefetch;prerender"}, "prefetch"],
    [{userAgent: ""}, "no_user_agent"],
    [{userAgent: "facebookexternalhit/1.1"}, "preview_fetcher"],
    [{userAgent: "meta-externalagent/1.1"}, "preview_fetcher"],
    [{userAgent: "WhatsApp/2.24.1.6 i"}, "preview_fetcher"],
    [{userAgent: "Mozilla/5.0 (compatible; Mimecast)"}, "link_scanner"],
    [{userAgent: "curl/8.4.0"}, "link_scanner"],
  ];
  for (const [change, reason] of cases) {
    const result = classifyOpen({...browser, ...change} as typeof browser,
      "message", 600);
    assert.deepEqual([result.kind, result.reason], ["automated", reason],
      JSON.stringify(change));
  }
  assert.deepEqual(classifyOpen(browser, "email", 12).reason,
    "too_soon_after_send");
  assert.deepEqual(classifyOpen(browser, "email", null),
    {kind: "unknown", reason: "send_time_unknown", client: "browser"});
  assert.deepEqual(classifyOpen(browser, "message", 12),
    {kind: "person_likely", reason: "browser", client: "browser"});
  assert.deepEqual(classifyOpen(instagram, "message", 600).client,
    "instagram_in_app");
});

test("an approved draft's link records opens with no address or agent",
  async () => {
    const {open, linkDoc, openDocs} = world();
    assert.equal(await open(instagram), "recorded");
    assert.equal(await open({...browser, userAgent: "facebookexternalhit/1.1"},
      "2026-12-22T12:05:00.000Z"), "recorded");
    // Open times live only on the opens, which TTL deletes.
    assert.deepEqual([linkDoc().recordedOpens, "lastOpenedAt" in linkDoc()],
      [2, false]);
    const [first, second] = openDocs();
    assert.deepEqual([first.kind, first.client, first.sendState,
      first.secondsSinceSend], ["person_likely", "instagram_in_app",
      "confirmed", 3600]);
    assert.equal(second.kind, "automated");
    assert.equal(JSON.stringify(openDocs()).includes("Mozilla"), false);
    assert.equal((first.expiresAt as Date).toISOString(),
      "2027-06-20T12:00:00.000Z");
    const validate = contractValidator("SalesOutreachLinkOpenDocument");
    const seconds = (first.expiresAt as Date).getTime() / 1000;
    assert.equal(validate({...first, expiresAt: {_seconds: seconds, _nanoseconds: 0}}),
      true, JSON.stringify(validate.errors));
  });

test("an open before the send is confirmed is kept apart, never lost", async () => {
  // Sent in the app, not yet confirmed in Sales.
  const early = world("email");
  early.db.docs.set("salesOutreachQueue/draft-1", {state: "leased", sentAt: null,
    lease: {leasedAt: "2026-12-22T11:00:00.000Z", expiresAt: "2026-12-22T11:30:00.000Z"}});
  assert.equal(await early.open(), "recorded");
  // The lease ran out unconfirmed: the message may still have gone.
  assert.equal(await early.open(browser, "2026-12-22T13:00:00.000Z"), "recorded");
  // A late confirmation: later opens count as confirmed.
  early.db.docs.set("salesOutreachQueue/draft-1", {state: "sent",
    sentAt: "2026-12-22T11:00:00.000Z", lease: null});
  assert.equal(await early.open(browser, "2026-12-22T14:00:00.000Z"), "recorded");
  assert.deepEqual(early.openDocs().map((row) => [row.sendState, row.kind]), [
    ["unconfirmed", "unknown"], ["unconfirmed", "unknown"],
    ["confirmed", "person_likely"]]);

  const notSent = world();
  notSent.db.docs.set("salesOutreachQueue/draft-1", {state: "not_sent",
    sentAt: null, lease: null});
  await notSent.open();
  assert.equal(notSent.openDocs()[0].sendState, "not_sent");

  // Copied by hand and never marked: the approval's queue entry is still ready.
  const copied = world();
  copied.db.docs.set("salesOutreachQueue/draft-1", {state: "ready", sentAt: null, lease: null});
  await copied.open();
  assert.deepEqual([copied.openDocs()[0].sendState, copied.openDocs()[0].kind],
    ["unconfirmed", "person_likely"]);
});

test("the summary counts a person only after the send, and never an automatic check", async () => {
  const {db, link, open} = world();
  const read = () => readOutreachLinkOpens(db as unknown as FirebaseFirestore.Firestore, link.linkId);
  const none = {person: 0, automatic: 0, unclear: 0, beforeSent: 0, lastPersonAt: null, capped: false};
  assert.deepEqual(await read(), none);
  const preview = {...browser, userAgent: "facebookexternalhit/1.1"};
  // The app builds its preview before anyone marks the message sent.
  db.docs.set("salesOutreachQueue/draft-1", {state: "leased", sentAt: null, lease: null});
  await open(preview);
  await open();
  assert.deepEqual(await read(), {...none, automatic: 1, beforeSent: 1});
  db.docs.set("salesOutreachQueue/draft-1", {state: "sent", sentAt: "2026-12-22T11:00:00.000Z", lease: null});
  await open(instagram, "2026-12-22T15:00:00.000Z");
  await open(browser, "2026-12-22T14:00:00.000Z");
  await open(preview, "2026-12-22T16:00:00.000Z");
  assert.deepEqual(await read(), {...none, automatic: 2, beforeSent: 1, person: 2,
    lastPersonAt: "2026-12-22T15:00:00.000Z"});
});

test("the summary keeps unclear opens apart, leaves out messages not sent, and says when it is full", () => {
  const row = {classification: "sales_private", kind: "person_likely", sendState: "confirmed", occurredAt: minted};
  const summary = summarizeOutreachLinkOpens([{...row, kind: "unknown"}, {...row, sendState: "not_sent"},
    {...row, kind: "automated", sendState: "not_sent"}, {...row, classification: "public"}]);
  assert.deepEqual(summary, {person: 0, automatic: 0, unclear: 1, beforeSent: 0, lastPersonAt: null, capped: false});
  assert.equal(summarizeOutreachLinkOpens(Array.from({length: MAX_RECORDED_OPENS}, () => row)).capped, true);
});

test("wording that already links to the site, or is too long, gets no link", () => {
  assert.equal(outreachLinkNotice(`Have a look at ${domain}/host.`),
    "untracked_link_in_text");
  assert.equal(outreachLinkNotice(`See https://www.${domain} today.`),
    "untracked_link_in_text");
  assert.equal(outreachLinkNotice(`Our friends at not${domain}pany say hi.`), null);
  assert.equal(outreachLinkNotice("Hello there."), null);
  assert.equal(outreachLinkNotice("x".repeat(2460)), "too_long");
  assert.equal(TRACKED_LINKS_ENABLED, false, "links stay off until the redirect and notice are live");
});

test("unknown, expired, unapproved and suppressed links record nothing",
  async () => {
    const unknown = world();
    assert.equal(await unknown.open(browser, undefined, "/go/Zz3dEf6hIj9k"),
      "ignored");
    assert.equal(await unknown.open(browser, undefined, "/go/nope"), "ignored");

    const expired = world();
    assert.equal(await expired.open(browser, "2027-04-21T10:00:00.000Z"),
      "ignored");

    const pending = world();
    pending.db.docs.set("salesOutreachDrafts/draft-1", {
      ...pending.db.docs.get("salesOutreachDrafts/draft-1"),
      status: "pending_review"});
    assert.equal(await pending.open(), "ignored");

    const suppressed = world();
    suppressed.db.docs.set("organizerSalesAccounts/org-1",
      {suppressionStatus: "suppressed"});
    assert.equal(await suppressed.open(), "ignored");

    for (const run of [unknown, expired, pending, suppressed]) {
      assert.deepEqual([run.linkDoc().recordedOpens, run.openDocs().length],
        [0, 0]);
    }
  });

test("past the cap an open is not recorded at all", async () => {
  const {db, link, open, linkDoc, openDocs} = world();
  db.docs.set(`salesOutreachLinks/${link.linkId}`, {...linkDoc(),
    recordedOpens: MAX_RECORDED_OPENS});
  assert.equal(await open(), "capped");
  assert.deepEqual([linkDoc().recordedOpens, openDocs().length],
    [MAX_RECORDED_OPENS, 0]);
});

test("an open writes nothing outside the link and its opens", async () => {
  const {db, open} = world();
  const before = new Map(db.docs);
  await open();
  const changed = [...db.docs.keys()].filter((key) =>
    before.get(key) !== db.docs.get(key));
  assert.ok(changed.length > 0);
  assert.ok(changed.every((key) => key.startsWith("salesOutreachLinks/")),
    changed.join(", "));
});

test("once the link record is deleted the redirect records nothing and still works", async () => {
  const {db, link, open} = world();
  db.docs.delete(`salesOutreachLinks/${link.linkId}`);
  assert.equal(await open(), "ignored");
  assert.equal([...db.docs.keys()].some((key) => key.startsWith("salesOutreachLinks/")), false);
});

test("every link lands on the plain host page", () => {
  assert.equal(OUTREACH_LINK_DESTINATION, "/host/");
});
