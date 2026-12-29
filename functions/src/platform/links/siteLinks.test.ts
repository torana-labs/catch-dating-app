/* eslint-disable max-len */
import {strict as assert} from "node:assert";
import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {test} from "node:test";
import {contractValidator} from "../testing/contractTestValidators";
import {classifyOpen} from "./classifyOpen";
import {destinationPath, eventDestination, formDestination, hostHomeDestination, type LinkDestination} from "./destinations";
import {LinkTestDb} from "./linkTestDb";
import {LINK_DELETION, LINK_URL_LENGTH, MAX_RECORDED_OPENS, findLink, issueLink, issueLinks, linkMessageKey, linkToken, linksSentTo, newLinkToken,
  readLinkOpens, recordLinkOpen, storedSiteLink, summarizeLinkOpens, untrackFormLinks, type LinkMessage} from "./siteLinks";

const token = "Ab3dEf6hIj9k";
const minted = new Date("2026-12-22T10:00:00.000Z");
const browser = {method: "GET", purpose: null as string | null, userAgent:
  "Mozilla/5.0 (iPhone; CPU iPhone OS 18_2 like Mac OS X) AppleWebKit/605.1.15" as string | null};
const instagram = {...browser, userAgent: `${browser.userAgent} Instagram 360.0.0.0`};
const preview = {...browser, userAgent: "facebookexternalhit/1.1"};
const anonymousForm = () => formDestination("form-1", {definition: {identityPolicy: "anonymous"}});
const stamped = (value: Record<string, unknown>) => JSON.parse(JSON.stringify(value));

function world() {
  const db = new LinkTestDb();
  const sent: LinkMessage = {record: true, sendState: "confirmed", sentAt: "2026-12-22T11:00:00.000Z"};
  const state = {message: sent};
  let events = 0;
  const issue = (change: {messageKey?: string; to?: string; destination?: LinkDestination; at?: Date; token?: string} = {}) =>
    db.firestore.runTransaction((tx) => issueLink(tx, db.firestore, {
      destination: change.destination ?? hostHomeDestination(), purpose: "salesOutreach",
      messageKey: change.messageKey ?? "draft-1", recipient: {kind: "salesAccount", id: change.to ?? "org-1"},
      channel: "message"}, change.at ?? minted, change.token ? () => change.token! : undefined));
  const open = (linkId: string, request = browser, at = "2026-12-22T12:00:00.000Z") =>
    recordLinkOpen(db.firestore, linkId, request, {salesOutreach: async () => state.message,
      broadcast: async () => state.message, referral: async () => state.message, approval: async () => state.message,
      formBroadcast: async () => state.message},
    new Date(at), () => `event-${++events}`);
  return {db, state, issue, open, link: (id: string) => db.docs.get(`trackedLinks/${id}`)!,
    history: () => db.under("trackedLinkEvents")};
}

test("tokens are twelve unbiased base62 characters, and only an exact /go/ path yields one", () => {
  for (let index = 0; index < 50; index++) assert.match(newLinkToken(), /^[A-Za-z0-9]{12}$/u);
  // Bytes of 248 and above are dropped rather than wrapped.
  const bytes = [255, 249, 248, ...Array.from({length: 21}, (_, i) => i)];
  assert.equal(newLinkToken(() => Buffer.from(bytes)), "ABCDEFGHIJKL");
  assert.equal(linkToken(`/go/${token}`), token);
  assert.equal(linkToken(`/go/${token}/`), token);
  for (const path of [`/go/${token}x`, "/go/short", `/go/${token}/more`, `/host/${token}`,
    `/go/${token.slice(0, 11)}-`, null, 42]) {
    assert.equal(linkToken(path), null, String(path));
  }
});

test("a personal link is short, matches its contract and has an end date", async () => {
  const {issue, link} = world();
  const issued = await issue({token});
  assert.match(issued.url, /^https:\/\/[a-z0-9.-]+\/go\/Ab3dEf6hIj9k$/u);
  assert.equal(issued.url.length, LINK_URL_LENGTH);
  assert.equal(issued.expiresAt, "2027-04-21T10:00:00.000Z");
  assert.equal((link(issued.linkId).deleteAt as FirebaseFirestore.Timestamp).toDate().toISOString(), "2027-10-16T10:00:00.000Z");
  const validate = contractValidator("TrackedLinkDocument");
  assert.equal(validate(stamped(link(issued.linkId))), true, JSON.stringify(validate.errors));
  assert.deepEqual(storedSiteLink(stamped({...issued})), issued);
  assert.equal(storedSiteLink({url: issued.url}), null);
});

test("a retry of the same message gets the same link, and each message its own", async () => {
  const {db, issue} = world();
  const first = await issue();
  assert.deepEqual(await issue({at: new Date("2026-12-23T10:00:00.000Z")}), first);
  const second = await issue({messageKey: "draft-2"});
  assert.notEqual(second.url, first.url);
  assert.equal(db.under("trackedLinks").length, 2);
  await assert.rejects(issue({destination: eventDestination("event", "event-1")}), /somewhere else/u);
});

test("a form that becomes anonymous forgets who its links were sent to, and the links keep working", async () => {
  const {db, issue, open, link, history} = world();
  const identified = formDestination("form-1", {definition: {identityPolicy: "phoneVerified"}});
  const mine = await issue({destination: identified, messageKey: "to-asha", to: "asha", token});
  await issue({destination: identified, messageKey: "to-kabir", to: "kabir"});
  const other = await issue({destination: formDestination("form-2", {definition: {identityPolicy: "phoneVerified"}}), messageKey: "other"});
  assert.equal(await open(mine.linkId), "recorded");
  assert.equal(await open(other.linkId), "recorded");
  const later = new Date("2026-12-24T10:00:00.000Z");
  assert.equal(await untrackFormLinks(db.firestore, "form-1", later), 2);
  assert.equal(await untrackFormLinks(db.firestore, "form-1", later), 0);
  const stored = link(mine.linkId);
  assert.deepEqual(Object.keys(stored).sort(), ["audience", "deleteAt", "destination", "linkId", "schemaVersion", "token"]);
  const validate = contractValidator("TrackedLinkDocument");
  assert.equal(validate(stamped(stored)), true, JSON.stringify(validate.errors));
  assert.equal(validate({...stamped(stored), subject: {kind: "organizerContact", id: "asha"}}), false);
  assert.deepEqual(history().map((row) => row.linkId), [other.linkId], "only the other form's open is left");
  assert.equal(await open(mine.linkId), "ignored");
  assert.equal(history().length, 1);
  assert.deepEqual(await findLink(db.firestore, `/go/${token}`), {linkId: mine.linkId, path: "/f/form-1/"});
  assert.equal(await linkMessageKey(db.firestore, token, ["salesOutreach"]), null);
  // A retry of the message still says the same words.
  assert.deepEqual(await issue({destination: anonymousForm(), messageKey: "to-asha"}).then(({linkId}) => linkId === mine.linkId), false);
  assert.equal((await issue({destination: identified, messageKey: "to-asha"})).url, mine.url);
});

test("the form decides whether its link is anonymous, and an unknown policy counts as anonymous", () => {
  for (const policy of ["emailVerified", "phoneVerified", "emailOrPhoneVerified", "catchAccount"]) {
    assert.equal(formDestination("form-1", {definition: {identityPolicy: policy}}).anonymous, false, policy);
  }
  for (const version of [{definition: {identityPolicy: "anonymous"}}, {definition: {identityPolicy: "later"}}, {definition: {}}, {}]) {
    assert.equal(formDestination("form-1", version).anonymous, true, JSON.stringify(version));
  }
});

test("an anonymous form has one link, whoever sends it to whomever, and stores nothing about them", async () => {
  const {db, issue, open, link, history} = world();
  const destination = anonymousForm();
  const one = await issue({destination, messageKey: "message-to-asha", to: "asha"});
  const two = await issue({destination, messageKey: "message-to-kabir", to: "kabir", at: new Date("2027-01-04T10:00:00.000Z")});
  assert.equal(one.url, two.url);
  assert.equal(await open(one.linkId), "counted");
  assert.equal(await open(one.linkId, instagram), "counted");
  assert.equal(await open(one.linkId, preview), "counted");
  assert.equal(db.under("trackedLinks").length, 1);
  assert.equal(history().length, 0);
  const stored = link(one.linkId);
  assert.deepEqual([stored.openCount, stored.automaticCount], [2, 1]);
  assert.deepEqual(Object.keys(stored).sort(), ["audience", "automaticCount", "deleteAt", "destination",
    "linkId", "openCount", "schemaVersion", "token"]);
  assert.doesNotMatch(JSON.stringify(stored), /asha|kabir|message-to|2026-12-2/u);
  // The deletion date is a whole month, so it can't say when the link was used.
  assert.match((stored.deleteAt as FirebaseFirestore.Timestamp).toDate().toISOString(), /-01T00:00:00\.000Z$/u);
  const validate = contractValidator("TrackedLinkDocument");
  assert.equal(validate(stamped(stored)), true, JSON.stringify(validate.errors));
  assert.equal(validate({...stamped(stored), subject: {kind: "salesAccount", id: "asha"}}), false);
  assert.equal(validate({...stamped(stored), createdAt: minted.toISOString()}), false);
});

test("a link leads only to our own pages", async () => {
  const {db, issue} = world();
  const form = await issue({destination: anonymousForm(), token});
  assert.deepEqual(await findLink(db.firestore, `/go/${token}`), {linkId: form.linkId, path: "/f/form-1/"});
  assert.equal(await findLink(db.firestore, "/go/Zz3dEf6hIj9k"), null);
  assert.equal(await findLink(db.firestore, "/go/nope"), null);
  assert.equal(destinationPath({kind: "hostHome", id: null}), "/host/");
  for (const stored of [{kind: "form", id: "//evil.example"}, {kind: "form", id: "../x"}, {kind: "form", id: null},
    {kind: "url", id: "https://evil.example"}, null]) {
    assert.equal(destinationPath(stored), null, JSON.stringify(stored));
  }
  assert.throws(() => formDestination("https://evil.example", {}), /public form id/u);
});

test("previews, scanners and prefetches count as automated, not people", () => {
  const cases: Array<[Partial<typeof browser>, string]> = [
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
    const result = classifyOpen({...browser, ...change}, "message", 600);
    assert.deepEqual([result.kind, result.reason], ["automated", reason], JSON.stringify(change));
  }
  assert.equal(classifyOpen(browser, "email", 12).reason, "too_soon_after_send");
  assert.deepEqual(classifyOpen(browser, "email", null), {kind: "unknown", reason: "send_time_unknown", client: "browser"});
  assert.deepEqual(classifyOpen(browser, "message", 12), {kind: "person_likely", reason: "browser", client: "browser"});
  assert.equal(classifyOpen(instagram, "message", 600).client, "instagram_in_app");
});

test("an open joins the link's history with no address or agent", async () => {
  const {db, issue, open, link, history} = world();
  const {linkId} = await issue();
  assert.equal(await open(linkId, instagram), "recorded");
  assert.equal(await open(linkId, preview), "recorded");
  // Open times live only in the history, which TTL deletes.
  assert.deepEqual([link(linkId).recordedOpens, Object.keys(link(linkId)).some((key) => /opened/iu.test(key))], [2, false]);
  const [first, second] = history();
  assert.deepEqual([first.type, first.kind, first.client, first.sendState, first.secondsSinceSend],
    ["opened", "person_likely", "instagram_in_app", "confirmed", 3600]);
  assert.equal(second.kind, "automated");
  assert.equal(JSON.stringify(history()).includes("Mozilla"), false);
  assert.equal((first.expiresAt as FirebaseFirestore.Timestamp).toDate().toISOString(), "2027-06-18T12:00:00.000Z");
  const validate = contractValidator("TrackedLinkEventDocument");
  assert.equal(validate(stamped(first)), true, JSON.stringify(validate.errors));
  assert.ok([...db.docs.keys()].every((key) => key.startsWith("trackedLinks/")));
});

test("nothing is recorded past the end date, past the limit, without a link, or when the sender says no", async () => {
  const {db, state, issue, open, link, history} = world();
  const {linkId} = await issue();
  assert.equal(await open("missing"), "ignored");
  assert.equal(await open(linkId, browser, "2027-04-21T10:00:00.000Z"), "ignored");
  state.message = {...state.message, record: false};
  assert.equal(await open(linkId), "ignored");
  state.message = {...state.message, record: true};
  db.docs.set(`trackedLinks/${linkId}`, {...link(linkId), purpose: "constructor"});
  assert.equal(await open(linkId), "ignored", "a purpose without a reader");
  db.docs.set(`trackedLinks/${linkId}`, {...link(linkId), purpose: "salesOutreach", recordedOpens: MAX_RECORDED_OPENS});
  assert.equal(await open(linkId), "capped");
  assert.equal(history().length, 0);
});

test("the summary counts a person only after the send, and never an automatic check", async () => {
  const {db, state, issue, open} = world();
  const {linkId} = await issue();
  const read = () => readLinkOpens(db.firestore, linkId);
  const none = {person: 0, automatic: 0, unclear: 0, beforeSent: 0, lastPersonAt: null, capped: false};
  assert.deepEqual(await read(), none);
  const confirmed = state.message;
  state.message = {record: true, sendState: "unconfirmed", sentAt: null};
  await open(linkId, preview);
  await open(linkId);
  assert.deepEqual(await read(), {...none, automatic: 1, beforeSent: 1});
  state.message = confirmed;
  await open(linkId, instagram, "2026-12-22T15:00:00.000Z");
  await open(linkId, browser, "2026-12-22T14:00:00.000Z");
  assert.deepEqual(await read(), {...none, automatic: 1, beforeSent: 1, person: 2, lastPersonAt: "2026-12-22T15:00:00.000Z"});
});

test("the summary keeps unclear opens apart, leaves out messages not sent, and says when it is full", () => {
  const row = {type: "opened", kind: "person_likely", sendState: "confirmed", occurredAt: minted.toISOString()};
  assert.deepEqual(summarizeLinkOpens([{...row, kind: "unknown"}, {...row, sendState: "not_sent"},
    {...row, kind: "automated", sendState: "not_sent"}, {...row, type: "other"}]),
  {person: 0, automatic: 0, unclear: 1, beforeSent: 0, lastPersonAt: null, capped: false});
  assert.equal(summarizeLinkOpens(Array.from({length: MAX_RECORDED_OPENS}, () => row)).capped, true);
});

test("one recipient's links can be found to delete them, and an anonymous link never is", async () => {
  const {db, issue} = world();
  const mine = [await issue(), await issue({messageKey: "draft-2"})];
  await issue({messageKey: "draft-3", to: "org-2"});
  await issue({messageKey: "draft-4", destination: anonymousForm()});
  const found = await linksSentTo(db.firestore, {kind: "salesAccount", id: "org-1"}).get();
  assert.deepEqual(found.docs.map((doc) => doc.id).sort(), mine.map((link) => link.linkId).sort());
});

test("every kind of recipient a link can name has code that deletes its links", () => {
  const contract = JSON.parse(readFileSync(resolve(process.cwd(), "../contracts/firestore/tracked_links.schema.json"), "utf8"));
  assert.deepEqual(Object.keys(LINK_DELETION).sort(), [...contract.properties.subject.properties.kind.enum].sort());
  for (const [kind, file] of Object.entries(LINK_DELETION)) {
    const source = readFileSync(resolve(process.cwd(), "src", file), "utf8");
    assert.match(source, new RegExp(`linksSentTo\\([^)]*kind: "${kind}"`, "u"), `${file} must delete ${kind} links`);
  }
});

const invitation = (messageKey: string, purpose: "broadcast" | "referral" = "broadcast") => ({
  destination: eventDestination("event", "event-1"), purpose, messageKey, channel: "message" as const,
  recipient: {kind: "organizerContact" as const, id: `contact-${messageKey}`}});

test("a broadcast gets every recipient's link in one go, and a retry gets the same ones", async () => {
  const {db, link} = world();
  const send = () => db.firestore.runTransaction((tx) =>
    issueLinks(tx, db.firestore, ["a", "b", "c"].map((key) => invitation(key)), minted));
  const first = await send();
  assert.equal(new Set(first.map(({url}) => url)).size, 3);
  assert.deepEqual(await send(), first);
  assert.deepEqual(first.map(({linkId}) => (link(linkId).subject as {id: string}).id), ["contact-a", "contact-b", "contact-c"]);
  // Everyone gets an anonymous destination's one link, even inside one broadcast.
  const forms = await db.firestore.runTransaction((tx) => issueLinks(tx, db.firestore,
    ["d", "e"].map((key) => ({...invitation(key), destination: anonymousForm()})), minted));
  assert.equal(forms[0].url, forms[1].url);
});

test("only an invitation's event page gets the token, after the #", async () => {
  const {db} = world();
  await db.firestore.runTransaction((tx) => issueLink(tx, db.firestore, invitation("a"), minted, () => token));
  assert.equal((await findLink(db.firestore, `/go/${token}`))?.path, `/events/event-1/#i=${token}`);
  const approval = "Ap3dEf6hIj9k";
  await db.firestore.runTransaction((tx) => issueLink(tx, db.firestore, {...invitation("b"), purpose: "approval",
    recipient: {kind: "appUser", id: "guest-1"}}, minted, () => approval));
  assert.equal((await findLink(db.firestore, `/go/${approval}`))?.path, "/events/event-1/", "an approval isn't an invitation");
  assert.equal(destinationPath({kind: "eventRuntime", id: "run_1"}, token), `/join/run_1/#i=${token}`);
  assert.equal(destinationPath({kind: "eventInvite", id: "event-1"}, token), `/invite/link/#i=${token}`);
  assert.equal(destinationPath({kind: "hostHome", id: null}, token), "/host/");
  assert.equal(destinationPath({kind: "form", id: "form-1"}, token), "/f/form-1/");
  assert.equal(destinationPath({kind: "event", id: "../x"}, token), null);
  assert.throws(() => eventDestination("event", "//evil.example"), /page id/u);
});

test("a token leads back to its message only for the purposes asked for", async () => {
  const {db, issue} = world();
  await db.firestore.runTransaction((tx) => issueLink(tx, db.firestore, invitation("a"), minted, () => token));
  await issue({token: "Sa3dEf6hIj9k"});
  await issue({destination: anonymousForm(), token: "Fo3dEf6hIj9k"});
  assert.equal(await linkMessageKey(db.firestore, token, ["broadcast", "referral"]), "a");
  for (const other of ["Sa3dEf6hIj9k", "Fo3dEf6hIj9k", "Zz3dEf6hIj9k", "nope"]) {
    assert.equal(await linkMessageKey(db.firestore, other, ["broadcast", "referral"]), null, other);
  }
});

test("a shared link keeps no history and only raises its sender's total", async () => {
  const {db, state, open, link, history} = world();
  const {linkId} = await db.firestore.runTransaction((tx) =>
    issueLink(tx, db.firestore, invitation("a", "referral"), minted));
  db.docs.set("totals/a", {openCount: 4, likelyHumanOpenCount: 2});
  state.message = {record: true, sendState: "confirmed", sentAt: null,
    total: db.firestore.collection("totals").doc("a")};
  const before = JSON.stringify(link(linkId));
  assert.equal(await open(linkId), "counted");
  assert.equal(await open(linkId, instagram), "counted");
  assert.equal(await open(linkId, preview), "counted");
  assert.deepEqual(db.docs.get("totals/a"), {openCount: 6, likelyHumanOpenCount: 4});
  assert.equal(history().length, 0);
  assert.equal(JSON.stringify(link(linkId)), before, "nothing about an open is kept on the link");
  const validate = contractValidator("TrackedLinkDocument");
  assert.equal(validate(stamped(link(linkId))), true, JSON.stringify(validate.errors));
  assert.equal(validate({...stamped(link(linkId)), recordedOpens: 1}), false);
  state.message = {...state.message, record: false};
  assert.equal(await open(linkId), "ignored");
  assert.deepEqual(db.docs.get("totals/a"), {openCount: 6, likelyHumanOpenCount: 4});
});
