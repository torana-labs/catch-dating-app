import {Timestamp} from "firebase-admin/firestore";
import assert from "node:assert/strict";
import {createHash} from "node:crypto";
import test from "node:test";
import * as admin from "firebase-admin";
import {HttpsError} from "firebase-functions/v2/https";
import type {CallableRequest} from "firebase-functions/v2/https";
import {FakeInstagramProvider} from "./instagramMessagingProvider";
import {FakeLumaClaimPageReader} from "./lumaClaimPage";
import {organizerClaimRequestId} from "./organizerClaimApproval";
import {
  CLAIM_CODE_LIFETIME_MILLIS,
  confirmOrganizerClaimVerificationHandler,
  getOrganizerClaimVerificationOptionsHandler,
  organizerClaimAttemptId,
  processInstagramClaimMessages,
  startOrganizerClaimVerificationHandler,
} from "./organizerClaimVerification";
import type {InstagramClaimMessageDeps} from "./organizerClaimVerification";
import {BRAND} from "../../platform/generated/brand";
import {prepareClaimSalesTransition} from "../sales/claimTransition";
import {seededRecord} from
  "../../platform/testing/storedRecord";

const SERVER_TIME = Timestamp.fromMillis(1_800_000_000_000);

type Data = Record<string, unknown>;

class Ref {
  constructor(readonly path: string,
    private readonly docs: Map<string, Data>) {}
  get id() {
    return this.path.split("/").pop()!;
  }
  get ref() {
    return this;
  }
  collection(name: string) {
    return {doc: (id: string) => new Ref(`${this.path}/${name}/${id}`,
      this.docs)};
  }
  async get() {
    return snapshot(this, this.docs);
  }
}

function snapshot(ref: Ref, docs: Map<string, Data>) {
  const data = docs.get(ref.path);
  return {id: ref.id, ref, exists: data !== undefined,
    data: () => data ? {...data} : undefined};
}

/** Transactions buffer writes and apply them only after the callback. */
function fakeFirestore() {
  const docs = new Map<string, Data>();
  const db = {
    collection: (name: string) => ({doc: (id: string) =>
      new Ref(`${name}/${id}`, docs)}),
    runTransaction: async <T>(run: (tx: unknown) => Promise<T>) => {
      const pending: Array<() => void> = [];
      const write = (ref: Ref, value: Data, merge: boolean) =>
        pending.push(() => docs.set(ref.path, merge ?
          {...docs.get(ref.path), ...value} : {...value}));
      const result = await run({
        get: async (ref: Ref) => {
          assert.equal(pending.length, 0,
            "Firestore reads must precede writes");
          return snapshot(ref, docs);
        },
        set: (ref: Ref, value: Data, options?: {merge?: boolean}) =>
          write(ref, value, options?.merge === true),
        update: (ref: Ref, value: Data) => {
          assert.ok(docs.has(ref.path), `update of missing ${ref.path}`);
          write(ref, value, true);
        },
        create: (ref: Ref, value: Data) => {
          assert.equal(docs.has(ref.path), false, `create of ${ref.path}`);
          write(ref, value, false);
        },
      });
      pending.forEach((apply) => apply());
      return result;
    },
  };
  return {docs, db: db as unknown as FirebaseFirestore.Firestore};
}

const handle = "driftwoodbayrunners";
const organizerId = "driftwood-bay-runners";
const requesterUid = "organiser-one";
const startMillis = Date.UTC(2026, 9, 26, 9, 0, 0);

const lumaUrl = "https://luma.com/driftwood-bay-runners";

function fixture(options: {enabled?: boolean; lumaEnabled?: boolean} = {}) {
  const {docs, db} = fakeFirestore();
  docs.set(`organizers/${organizerId}`, seededRecord(`organizers/${organizerId}`, {
    name: "Driftwood Bay Runners", instagramHandle: null,
    ownership: {state: "programmatic", ownerUserId: null, primaryHostUserId: null,
      hostUserIds: [], claimedAt: null, claimedByUid: null},
    claim: {state: "unclaimed", claimHref: null, lastClaimRequestId: null},
    provenance: {origin: "import"},
    publicSources: [{type: "instagram", label: "instagram page",
      detail: "Public instagram page.",
      href: `https://www.instagram.com/${handle}/`, confidence: "medium",
      lastCheckedAt: null}, {type: "luma", label: "luma page",
      detail: "Public luma page.", href: "https://lu.ma/driftwood-bay-runners",
      confidence: "medium", lastCheckedAt: null}],
  }));
  docs.set(`users/${requesterUid}`, seededRecord(`users/${requesterUid}`, {name: "Asha Rao",
    displayName: "Asha Rao", phoneNumber: "+919800000001",
    profileComplete: false}));
  const provider = new FakeInstagramProvider(senderUsernames);
  const lumaPages = new FakeLumaClaimPageReader();
  lumaPages.enabled = async () => options.lumaEnabled ?? true;
  const limited = new Set<string>();
  const clock = {now: startMillis};
  const codes = ["482173", "551209", "730611", "118834"];
  let codeIndex = 0;
  const deps: InstagramClaimMessageDeps = {
    prepareSalesStep: prepareClaimSalesTransition,
    firestore: () => db,
    serverTimestamp: () => SERVER_TIME as unknown as
      FirebaseFirestore.FieldValue,
    now: () => clock.now,
    config: () => ({instagramEnabled: options.enabled ?? true,
      catchInstagramHandle: BRAND.social.instagramHandle}),
    randomCode: () => codes[codeIndex++ % codes.length],
    checkRateLimit: async (_db, key) => {
      if (limited.has(key)) {
        throw new HttpsError("resource-exhausted", "Rate limit exceeded.");
      }
    },
    provider: () => provider,
    lumaPages: () => lumaPages,
  };
  return {docs, deps, provider, clock, limited, lumaPages};
}

function callable(data: unknown, uid = requesterUid) {
  return {auth: {uid, token: {}}, data, rawRequest: {headers: {}}} as
    unknown as CallableRequest<unknown>;
}

const senderIds: Record<string, string> = {
  [handle]: "9001", someoneelse: "9002",
};
const senderUsernames = Object.fromEntries(
  Object.entries(senderIds).map(([username, id]) => [id, username]));

function message(mid: string, username: string, text: string) {
  return {messageKey: createHash("sha256").update(mid).digest("hex"),
    senderId: senderIds[username] ?? "9999", text,
    attachments: [], unsupported: false};
}

async function startCode(deps: InstagramClaimMessageDeps) {
  return startOrganizerClaimVerificationHandler(callable({organizerId,
    method: "instagramMessage"}), deps);
}

const attemptPath = `organizerClaimVerifications/${
  organizerClaimAttemptId(organizerId, requesterUid, "instagramMessage")}`;
const requestPath = `organizerClaimRequests/${
  organizerClaimRequestId(organizerId, requesterUid)}`;

test("options offer Instagram with the listing's handle once switched on",
  async () => {
    const on = fixture();
    const options = await getOrganizerClaimVerificationOptionsHandler(
      callable({organizerId}), on.deps);
    assert.deepEqual(options.methods[0], {method: "instagramMessage",
      available: true, proofTarget: handle, unavailableReason: null});
    assert.equal(options.catchInstagramHandle, BRAND.social.instagramHandle);
    const off = fixture({enabled: false});
    const hidden = await getOrganizerClaimVerificationOptionsHandler(
      callable({organizerId}), off.deps);
    assert.equal(hidden.methods[0].available, false);
    assert.equal(hidden.methods[0].unavailableReason, "turnedOff");
    assert.equal(hidden.catchInstagramHandle, null);
    await assert.rejects(startCode(off.deps), {code: "failed-precondition"});
  });

test("starting shows a 30-minute code bound to this account and listing",
  async () => {
    const {docs, deps, clock} = fixture();
    const started = await startCode(deps);
    assert.equal(started.code, "482173");
    assert.equal(started.proofTarget, handle);
    assert.equal(started.catchInstagramHandle, BRAND.social.instagramHandle);
    assert.equal(Date.parse(started.expiresAt),
      startMillis + CLAIM_CODE_LIFETIME_MILLIS);
    const attempt = docs.get(attemptPath)!;
    assert.equal(attempt.requesterUid, requesterUid);
    assert.equal(attempt.status, "awaitingProof");
    assert.equal(docs.get("organizerClaimInstagramCodes/482173")?.attemptId,
      attempt.attemptId);
    // Starting again keeps the live code instead of minting codes.
    clock.now += 10 * 60 * 1000;
    assert.equal((await startCode(deps)).code, "482173");
    // Near expiry a fresh code replaces it and the old one is retired.
    clock.now += 17 * 60 * 1000;
    assert.equal((await startCode(deps)).code, "551209");
    assert.notEqual(
      docs.get("organizerClaimInstagramCodes/482173")?.consumedAt, null);
  });

test("a live code held by someone else is never handed out twice",
  async () => {
    const {docs, deps} = fixture();
    docs.set("organizerClaimInstagramCodes/482173", seededRecord("organizerClaimInstagramCodes/482173", {code: "482173",
      attemptId: "someone-else", organizerId: "other",
      expiresAt: admin.firestore.Timestamp.fromMillis(startMillis + 60000),
      consumedAt: null}));
    assert.equal((await startCode(deps)).code, "551209");
  });

test("starting needs a listing with Instagram and a finished account",
  async () => {
    const noHandle = fixture();
    noHandle.docs.get(`organizers/${organizerId}`)!.publicSources = [];
    await assert.rejects(startCode(noHandle.deps),
      {code: "failed-precondition"});
    const noPhone = fixture();
    noPhone.docs.get(`users/${requesterUid}`)!.phoneNumber = "";
    await assert.rejects(startCode(noPhone.deps),
      {code: "failed-precondition"});
    await assert.rejects(startOrganizerClaimVerificationHandler(
      {data: {organizerId, method: "instagramMessage"}} as
        CallableRequest<unknown>, noPhone.deps), {code: "unauthenticated"});
  });

test("the code from the listing's own account claims the page", async () => {
  const {docs, deps, provider} = fixture();
  await startCode(deps);
  await processInstagramClaimMessages(
    [message("m1", handle, "482 173")], deps);
  const organizer = docs.get(`organizers/${organizerId}`)!;
  assert.equal(organizer.ownerUserId, requesterUid);
  assert.equal((organizer.ownership as Data).state, "claimed");
  assert.equal((organizer.provenance as Data).verificationStatus,
    "ownerVerified");
  assert.equal(docs.get(
    `organizerTeamMemberships/${organizerId}_${requesterUid}`)?.role, "owner");
  const request = docs.get(requestPath)!;
  assert.equal(request.status, "approved");
  assert.equal(request.decidedByUid, null);
  assert.equal(request.requesterName, "Asha Rao");
  assert.deepEqual(request.proofUrls,
    [`https://www.instagram.com/${handle}/`]);
  const attempt = docs.get(attemptPath)!;
  assert.equal(attempt.status, "verified");
  assert.equal(attempt.claimRequestId, request.requestId);
  assert.deepEqual({...attempt.evidence as Data, observedAt: null}, {
    source: "instagramMessage", observedIdentity: handle,
    messageKey: message("m1", handle, "").messageKey, observedAt: null});
  assert.equal(provider.replies.length, 1);
  assert.match(provider.replies[0].text, /now yours/);
  assert.equal(docs.get(
    `organizerClaimInstagramMessages/${message("m1", "", "").messageKey}`)
    ?.outcome, "verified");
});

test("a code sent from another account does not claim the page",
  async () => {
    const {docs, deps, provider} = fixture();
    await startCode(deps);
    await processInstagramClaimMessages(
      [message("m1", "someoneelse", "482173")], deps);
    assert.equal(docs.get(`organizers/${organizerId}`)?.ownerUserId ?? null,
      null);
    const attempt = docs.get(attemptPath)!;
    assert.equal(attempt.status, "awaitingProof");
    assert.equal((attempt.lastRejection as Data).reason, "wrongSender");
    assert.match(provider.replies[0].text, new RegExp(`@${handle}`));
    // The right account can still use the same code afterwards.
    await processInstagramClaimMessages(
      [message("m2", handle, "482173")], deps);
    assert.equal(docs.get(attemptPath)?.status, "verified");
  });

test("an expired code is refused with a way forward", async () => {
  const {docs, deps, provider, clock} = fixture();
  await startCode(deps);
  clock.now += CLAIM_CODE_LIFETIME_MILLIS + 1;
  await processInstagramClaimMessages(
    [message("m1", handle, "482173")], deps);
  assert.equal(docs.get(`organizers/${organizerId}`)?.ownerUserId ?? null, null);
  assert.equal(docs.get(attemptPath)?.status, "awaitingProof");
  assert.match(provider.replies[0].text, /expired/);
});

test("a used code cannot be replayed and a message counts once",
  async () => {
    const {docs, deps, provider} = fixture();
    await startCode(deps);
    const first = message("m1", handle, "482173");
    await processInstagramClaimMessages([first], deps);
    // Meta redelivers the same message: nothing happens twice.
    await processInstagramClaimMessages([first], deps);
    assert.equal(provider.replies.length, 1);
    // The same code in a new message is a replay.
    await processInstagramClaimMessages(
      [message("m2", handle, "482173")], deps);
    assert.equal(provider.replies.length, 2);
    assert.match(provider.replies[1].text, /used or replaced/);
    assert.equal(docs.get(
      `organizerClaimInstagramMessages/${message("m2", "", "").messageKey}`)
      ?.outcome, "codeAlreadyUsed");
  });

test("an unknown code and ordinary messages are handled apart", async () => {
  const {docs, deps, provider} = fixture();
  await processInstagramClaimMessages([
    message("m1", handle, "999999"),
    message("m2", handle, "Hi! Do you host events in Bandra?"),
  ], deps);
  assert.equal(provider.replies.length, 1);
  assert.match(provider.replies[0].text, /don't recognize/);
  assert.equal(docs.has(
    `organizerClaimInstagramMessages/${message("m2", "", "").messageKey}`),
  false);
});

test("a sender over the limit gets no reply", async () => {
  const {deps, provider, limited} = fixture();
  await startCode(deps);
  limited.add(`instagram_${createHash("sha256")
    .update(senderIds[handle]).digest("hex").slice(0, 32)}`);
  await processInstagramClaimMessages(
    [message("m1", handle, "482173")], deps);
  assert.equal(provider.replies.length, 0);
});

test("verified proof supersedes another account's waiting staff claim",
  async () => {
    const {docs, deps} = fixture();
    await startCode(deps);
    const organizer = docs.get(`organizers/${organizerId}`)!;
    organizer.claim = {state: "claimPending", claimHref: null,
      lastClaimRequestId: "someone-elses-request"};
    docs.set("organizerClaimRequests/someone-elses-request", seededRecord("organizerClaimRequests/someone-elses-request", {
      requestId: "someone-elses-request", organizerId,
      requesterUid: "someone-else", status: "pending"}));
    await processInstagramClaimMessages(
      [message("m1", handle, "482173")], deps);
    assert.equal(docs.get(`organizers/${organizerId}`)?.ownerUserId,
      requesterUid);
    assert.equal(
      docs.get("organizerClaimRequests/someone-elses-request")?.status,
      "superseded");
  });

test("a page claimed meanwhile is not taken over", async () => {
  const {docs, deps, provider} = fixture();
  await startCode(deps);
  docs.get(`organizers/${organizerId}`)!.ownerUserId = "earlier-owner";
  await processInstagramClaimMessages(
    [message("m1", handle, "482173")], deps);
  assert.equal(docs.get(`organizers/${organizerId}`)?.ownerUserId,
    "earlier-owner");
  assert.equal(docs.get(attemptPath)?.status, "awaitingProof");
  assert.match(provider.replies[0].text, /our team/);
});

const lumaAttemptPath = `organizerClaimVerifications/${
  organizerClaimAttemptId(organizerId, requesterUid, "lumaDescription")}`;

async function startLuma(deps: InstagramClaimMessageDeps) {
  return startOrganizerClaimVerificationHandler(callable({organizerId,
    method: "lumaDescription"}), deps);
}

async function checkLuma(attemptId: string, deps: InstagramClaimMessageDeps,
  uid = requesterUid) {
  return confirmOrganizerClaimVerificationHandler(callable({attemptId}, uid),
    deps);
}

test("Luma is offered only while page fetching is on", async () => {
  const on = fixture();
  const options = await getOrganizerClaimVerificationOptionsHandler(
    callable({organizerId}), on.deps);
  assert.deepEqual(options.methods[1], {method: "lumaDescription",
    available: true, proofTarget: lumaUrl, unavailableReason: null});
  const off = fixture({lumaEnabled: false});
  const hidden = await getOrganizerClaimVerificationOptionsHandler(
    callable({organizerId}), off.deps);
  assert.equal(hidden.methods[1].unavailableReason, "turnedOff");
  await assert.rejects(startLuma(off.deps), {code: "failed-precondition"});
});

test("the Luma code is a catch- marker bound to the calendar", async () => {
  const {docs, deps} = fixture();
  const started = await startLuma(deps);
  assert.equal(started.proofText, `catch-${started.code}`);
  assert.equal(started.proofTarget, lumaUrl);
  assert.equal(started.catchInstagramHandle, null);
  // Luma codes are checked on their own attempt, not reserved by value.
  assert.equal(docs.has(`organizerClaimInstagramCodes/${started.code}`),
    false);
});

test("the marker on the listing's calendar claims the page", async () => {
  const {docs, deps, lumaPages} = fixture();
  const started = await startLuma(deps);
  lumaPages.pages[lumaUrl] = "Saturday runs on Carter Road.";
  const missing = await checkLuma(started.attemptId, deps);
  assert.equal(missing.status, "awaitingProof");
  assert.equal(missing.lastRejection, "codeNotFound");
  assert.equal(
    (docs.get(lumaAttemptPath)?.lastRejection as Data).reason,
    "codeNotFound");
  lumaPages.pages[lumaUrl] =
    `Saturday runs on Carter Road. ${started.proofText}`;
  const verified = await checkLuma(started.attemptId, deps);
  assert.equal(verified.status, "verified");
  assert.equal(verified.claimRequestId, organizerClaimRequestId(organizerId,
    requesterUid));
  assert.equal(docs.get(`organizers/${organizerId}`)?.ownerUserId,
    requesterUid);
  assert.equal((docs.get(lumaAttemptPath)?.evidence as Data).source,
    "lumaDescription");
  assert.deepEqual(docs.get(requestPath)?.proofUrls, [lumaUrl]);
  // Leaving the marker in the description is harmless.
  assert.equal((await checkLuma(started.attemptId, deps)).status,
    "verified");
  assert.equal(lumaPages.reads.length, 2);
});

test("only the exact marker counts, and only for its owner", async () => {
  const {deps, lumaPages} = fixture();
  const started = await startLuma(deps);
  lumaPages.pages[lumaUrl] = `catch-${started.code}0 and ${started.code}`;
  assert.equal((await checkLuma(started.attemptId, deps)).lastRejection,
    "codeNotFound");
  await assert.rejects(checkLuma(started.attemptId, deps, "someone-else"),
    {code: "not-found"});
  delete lumaPages.pages[lumaUrl];
  assert.equal((await checkLuma(started.attemptId, deps)).lastRejection,
    "pageUnavailable");
});

test("an expired Luma code is not checked", async () => {
  const {deps, lumaPages, clock} = fixture();
  const started = await startLuma(deps);
  lumaPages.pages[lumaUrl] = started.proofText;
  clock.now += CLAIM_CODE_LIFETIME_MILLIS + 1;
  assert.equal((await checkLuma(started.attemptId, deps)).status, "expired");
  assert.equal(lumaPages.reads.length, 0);
});

/**
 * A try-it workspace the requester already owns, filled from a third
 * party's public page: its importProvenance names the imported identities,
 * and the owner has since pointed the editable fields at another account.
 */
function importedWorkspace(options: {verification?: string} = {}) {
  const setup = fixture();
  const organizer = setup.docs.get(`organizers/${organizerId}`)!;
  Object.assign(organizer, {
    ownerUserId: requesterUid,
    ownership: {state: "claimed", ownerUserId: requesterUid,
      primaryHostUserId: requesterUid, hostUserIds: [requesterUid],
      claimedAt: null, claimedByUid: requesterUid},
    claim: {state: "claimed", claimHref: null, lastClaimRequestId: null},
    instagramHandle: "someoneelse",
    publicSources: [{type: "instagram", label: "instagram page",
      detail: "Public instagram page.",
      href: "https://www.instagram.com/driftwoodbay/", confidence: "medium",
      lastCheckedAt: null}],
    importProvenance: {requestId: `tryit-${"0123456789".repeat(4)}`,
      listingId: "listing-1", contentHash: "b".repeat(64),
      sourceUrls: [`https://www.instagram.com/${handle}/`, lumaUrl],
      identities: [{platform: "instagram",
        url: `https://www.instagram.com/${handle}/`},
      {platform: "luma", url: "https://lu.ma/driftwood-bay-runners"}],
      verification: options.verification ?? "unverified", importedAt: Timestamp.fromMillis(0)},
  });
  return setup;
}

const importAttemptPath = (method: "instagramMessage" | "lumaDescription") =>
  `organizerClaimVerifications/${organizerClaimAttemptId(organizerId,
    requesterUid, method, "importVerification")}`;

test("import verification targets only the imported identities",
  async () => {
    const {deps} = importedWorkspace();
    const options = await getOrganizerClaimVerificationOptionsHandler(
      callable({organizerId, purpose: "importVerification"}), deps);
    assert.deepEqual(options.methods.map((entry) => entry.proofTarget),
      [handle, lumaUrl]);
    // The editable handle points elsewhere; a claim would read it, an
    // import verification never does.
    const started = await startOrganizerClaimVerificationHandler(callable({
      organizerId, method: "instagramMessage",
      purpose: "importVerification"}), deps);
    assert.equal(started.proofTarget, handle);
    assert.notEqual(importAttemptPath("instagramMessage"), attemptPath,
      "an import verification never renews a claim attempt");
  });

test("the imported account's code verifies the import, and ownership stays",
  async () => {
    const {docs, deps, provider} = importedWorkspace();
    await startOrganizerClaimVerificationHandler(callable({organizerId,
      method: "instagramMessage", purpose: "importVerification"}), deps);
    // A code from the account the owner typed in proves nothing.
    await processInstagramClaimMessages(
      [message("m1", "someoneelse", "482173")], deps);
    assert.equal(((docs.get(`organizers/${organizerId}`)!
      .importProvenance) as Data).verification, "unverified");
    await processInstagramClaimMessages(
      [message("m2", handle, "482173")], deps);
    const organizer = docs.get(`organizers/${organizerId}`)!;
    assert.equal(organizer["importProvenance.verification"] ??
      (organizer.importProvenance as Data).verification, "verified");
    assert.equal(organizer.ownerUserId, requesterUid);
    const attempt = docs.get(importAttemptPath("instagramMessage"))!;
    assert.equal(attempt.purpose, "importVerification");
    assert.equal(attempt.status, "verified");
    assert.equal(attempt.claimRequestId, null);
    assert.equal(docs.has(requestPath), false, "no claim request is made");
    assert.equal(provider.replies.length, 2);
    // The owner is in Host, not on the claim page.
    assert.match(provider.replies[1].text, new RegExp(
      `Go back to ${BRAND.stores.hostAppName}`));
    assert.doesNotMatch(provider.replies[1].text, /claim/);
  });

test("the Luma marker on the imported calendar verifies the import",
  async () => {
    const {docs, deps, lumaPages} = importedWorkspace();
    const started = await startOrganizerClaimVerificationHandler(callable({
      organizerId, method: "lumaDescription",
      purpose: "importVerification"}), deps);
    assert.equal(started.proofTarget, lumaUrl);
    lumaPages.pages[lumaUrl] = `Runs every Saturday. ${started.proofText}`;
    const verified = await checkLuma(started.attemptId, deps);
    assert.equal(verified.status, "verified");
    assert.equal(verified.claimRequestId, null);
    const organizer = docs.get(`organizers/${organizerId}`)!;
    assert.equal(organizer["importProvenance.verification"] ??
      (organizer.importProvenance as Data).verification, "verified");
  });

test("import verification is only for the owner of an unverified import",
  async () => {
    for (const verification of ["verified", "not_needed"]) {
      const {deps} = importedWorkspace({verification});
      await assert.rejects(startOrganizerClaimVerificationHandler(callable({
        organizerId, method: "instagramMessage",
        purpose: "importVerification"}), deps),
      {code: "failed-precondition"});
    }
    const {deps} = importedWorkspace();
    await assert.rejects(getOrganizerClaimVerificationOptionsHandler(
      callable({organizerId, purpose: "importVerification"}, "someone-else"),
      deps), {code: "failed-precondition"});
    // An unknown purpose is refused by the payload contract.
    await assert.rejects(startOrganizerClaimVerificationHandler(callable({
      organizerId, method: "instagramMessage", purpose: "takeover"}), deps),
    {code: "invalid-argument"});
  });
