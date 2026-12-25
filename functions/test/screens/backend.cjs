"use strict";

// The real backend behind a screen: the compiled Functions, answering over the
// practice world. Calls run one at a time, because each is undone when it ends,
// so a page can press Save, Delete or Refund and the next page sees the same world.

module.exports = {loadRules, openBackend};

const fs = require("node:fs");
const path = require("node:path");
const {records} = require("./records.cjs");
const {openWorld} = require("../sweep/sweep.cjs");
const {PEOPLE, PHONES} = require("../sweep/world.cjs");

const STATUS = {
  "aborted": 409, "already-exists": 409, "failed-precondition": 400, "invalid-argument": 400, "not-found": 404,
  "out-of-range": 400, "permission-denied": 403, "resource-exhausted": 429, "unauthenticated": 401, "unavailable": 503,
};
/** Records only the product itself can make well: calls whose writes stay. */
const MADE = [
  ["adminCreateMarketingContentDraft", "staff", {draftType: "event_highlights", cityId: "mumbai"}],
];
const encode = (value) => Buffer.from(JSON.stringify(value)).toString("base64url");

/** The answer in the form Firebase's own client expects over HTTP. */
function wire({result, error}) {
  if (!error) return {status: 200, body: {result: result ?? null}};
  const code = String(error.code ?? "internal");
  return {status: STATUS[code] ?? 500, body: {error: {
    status: code.toUpperCase().replaceAll("-", "_"), message: error.message, details: error.details}}};
}

const RULES = process.env.CATCH_SCREENS_RULES ?? path.resolve(__dirname, "../../../firestore.rules");

/** Puts firestore.rules in front of the practice records, for whatever reads them directly. */
async function loadRules() {
  const loaded = await fetch(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${process.env.GCLOUD_PROJECT}:securityRules`, {method: "PUT",
    body: JSON.stringify({rules: {files: [{name: "firestore.rules", content: fs.readFileSync(RULES, "utf8")}]}})});
  if (!loaded.ok) throw new Error(`The emulator refused firestore.rules: ${await loaded.text()}`);
}

/** @param {string} [project] What to call the practice project, when an app was built for one. */
async function openBackend({shard, project}) {
  const opened = await openWorld({shard: `screens-${shard}`, optional: "all", make: records, project});
  const {call, stage, world} = opened;
  for (const [name, person, payload] of MADE) {
    const {outcome} = await call(name, person, payload, {keep: true});
    if (outcome.kind !== "ok") throw new Error(`The practice world needs ${name}, which answered ${outcome.why}`);
  }
  let last = Promise.resolve();
  const inTurn = (work) => (last = last.then(work, work));

  /** @return {Promise<object>} What the Function did, and the HTTP answer for it. */
  async function answer(name, person, payload, options) {
    if (!stage.callables[name]) {
      const error = {code: "not-found", message: `No Function is called ${name}.`};
      return {kind: "broken", why: error.message, ...wire({error})};
    }
    const done = await inTurn(() => call(name, person, payload, options));
    return {...done.outcome, code: done.error?.code, wrote: done.paths, ...wire(done)};
  }

  /** What Firebase Auth keeps in the browser for someone who has signed in. */
  function signedIn(person, {project, apiKey, claims = {}}) {
    const uid = PEOPLE[person];
    const now = Math.floor(Date.now() / 1000);
    const email = `${person}@example.com`;
    const displayName = `Sample ${person[0].toUpperCase()}${person.slice(1)}`;
    const token = [{alg: "none"}, {...claims, iss: `https://securetoken.google.com/${project}`, aud: project, sub: uid,
      user_id: uid, auth_time: now, iat: now, exp: now + 86400, email, email_verified: true, phone_number: PHONES[person],
      firebase: {identities: {}, sign_in_provider: "google.com"}}].map(encode).join(".") + ".sample";
    const user = {localId: uid, email, emailVerified: true, displayName, providerUserInfo: [],
      lastLoginAt: "1700000000000", createdAt: "1700000000000"};
    const saved = {uid, email, emailVerified: true, displayName, isAnonymous: false, providerData: [],
      stsTokenManager: {refreshToken: "sample", accessToken: token, expirationTime: Date.now() + 86400_000},
      createdAt: "1700000000000", lastLoginAt: "1700000000000", apiKey, appName: "[DEFAULT]"};
    return {displayName, user, storage: [`firebase:authUser:${apiKey}:[DEFAULT]`, JSON.stringify(saved)]};
  }
  return {answer, signedIn, world, opened};
}
