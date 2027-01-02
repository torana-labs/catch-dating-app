"use strict";

// Calls every callable Function the way each kind of person would, inside one
// practice world, and reports what broke. A refusal with a reason is fine. A
// crash, a query with no index, or a stored record that breaks its contract
// is not. See docs/testing/function_sweep.md.

module.exports = {askAgain, exploreAll, openWorld, sweep};

const crypto = require("node:crypto");
const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");

const FUNCTIONS = path.resolve(__dirname, "../..");
const LIB = path.join(FUNCTIONS, "lib");
const CALL_LIMIT_MS = 20000;
/** Refusals that tell the person nothing: the caller cannot act on them. */
const UNEXPLAINED = new Set(["internal", "unknown", "data-loss"]);

/** A made-up service account, so cloud clients get as far as the network. */
function sampleCredentials() {
  const {privateKey} = crypto.generateKeyPairSync("rsa", {modulusLength: 2048,
    privateKeyEncoding: {type: "pkcs8", format: "pem"}, publicKeyEncoding: {type: "spki", format: "pem"}});
  const file = path.join(fs.mkdtempSync(path.join(os.tmpdir(), "catch-sweep-")), "sample-account.json");
  fs.writeFileSync(file, JSON.stringify({type: "service_account", project_id: "demo-catch-sweep", private_key_id: "sample",
    private_key: privateKey, client_email: "sweep@demo-catch-sweep.iam.gserviceaccount.com", client_id: "1",
    token_uri: "https://oauth2.googleapis.com/token"}), {mode: 0o600});
  return file;
}

function prepareEnvironment(project) {
  forgetProxy();
  const readiness = require(path.join(FUNCTIONS, "../tool/firebase/environment_readiness.json"));
  Object.assign(process.env, {
    GCLOUD_PROJECT: project, GOOGLE_CLOUD_PROJECT: project,
    FIREBASE_CONFIG: JSON.stringify({projectId: project, storageBucket: `${project}.appspot.com`}),
    GOOGLE_APPLICATION_CREDENTIALS: sampleCredentials(),
    FUNCTIONS_EMULATOR: "true",
  });
  // Values with a shape of their own; none of them opens anything.
  Object.assign(process.env, {META_WHATSAPP_ENABLED: "true", RAZORPAY_PUBLIC_KEY_ID: "rzp_test_sample",
    STRIPE_SECRET_KEY: "sk_test_sample"});
  for (const {name, kind} of readiness.requirements) {
    if (name && /^[A-Z][A-Z0-9_]+$/u.test(name)) {
      process.env[name] ??= kind === "secret-version" ? Buffer.alloc(32, 7).toString("base64") : "sample";
    }
  }
}

/** Loads every Function behind the watch points. */
function openStage({project = "demo-catch-sweep"} = {}) {
  prepareEnvironment(project);
  const seen = {written: new Set(), payloadContracts: new Set(), missing: [], unhandled: [],
    read: new Map(), empty: [], ownSchemas: [], badAnswers: [], logged: []};
  // Work a call left running and nobody waits for: its failure would vanish.
  process.on("unhandledRejection", (error) => seen.unhandled.push(error));
  const chokePoints = require("./chokePoints.cjs");
  const {enforceIndexes} = require("./firestoreIndexes.cjs");
  chokePoints.watchPayloadChecks(seen, LIB);
  chokePoints.watchRateLimits(seen, LIB);
  // Every way of logging ends at this one console. Keep the errors, print nothing.
  const {UNPATCHED_CONSOLE} = require(path.join(path.dirname(require.resolve("firebase-functions/logger")), "common.js"));
  for (const level of Object.keys(UNPATCHED_CONSOLE)) UNPATCHED_CONSOLE[level] = (line) => seen.logged.push(line);
  // A plain path, so CI sees that any change to a Function reaches this test.
  const entry = require("../../lib/index.js");
  chokePoints.install(seen);
  enforceIndexes({onMissing: (needed) => seen.missing.push(...needed)});
  const callables = Object.fromEntries(Object.entries(entry).filter(([, value]) => value?.__endpoint?.callableTrigger)
    .sort(([left], [right]) => left < right ? -1 : 1));
  const {getEmulatorFirestore} = require(path.join(LIB, "platform/testing/emulatorFirestore.js"));
  return {seen, callables, entry, db: getEmulatorFirestore()};
}

const {PEOPLE, PHONES, bind, contractsAt, hydrate, operationContracts, recordContracts, records, written} = require("./world.cjs");
const {build, failures} = require("./contractValues.cjs");
const {followCall, forgetProxy, refusedHost} = require("./outsideCalls.cjs");
const {explore, follow, guess, recordAt} = require("./explore.cjs");

/** Writes the practice world and returns how to put any part of it back. */
async function seedWorld(db, {now, optional, make = records}) {
  const {Timestamp} = require("firebase-admin/firestore");
  const {built, refused} = make({now, optional, timestamp: (seconds, nanos) => new Timestamp(seconds, nanos)});
  const baseline = new Map(built.map((record) => [record.path, record.data]));
  const plain = new Map(built.map((record) => [record.path, record.plain]));
  const old = await fetch(`http://${process.env.FIRESTORE_EMULATOR_HOST}/emulator/v1/projects/${
    process.env.GCLOUD_PROJECT}/databases/(default)/documents`, {method: "DELETE", headers: {authorization: "Bearer owner"}});
  if (!old.ok) throw new Error(`Could not clear the emulator: ${old.status}`);
  for (let at = 0; at < built.length; at += 200) {
    const batch = db.batch();
    for (const record of built.slice(at, at + 200)) batch.set(db.doc(record.path), record.data);
    await batch.commit();
  }
  const putBack = async (paths) => {
    const list = [...paths];
    for (let at = 0; at < list.length; at += 200) {
      const batch = db.batch();
      for (const documentPath of list.slice(at, at + 200)) {
        if (baseline.has(documentPath)) batch.set(db.doc(documentPath), baseline.get(documentPath));
        else batch.delete(db.doc(documentPath));
      }
      await batch.commit();
    }
  };
  /** Lays changed records over the world for one call; null takes one away. */
  const layOver = async (overlay) => {
    if (!overlay?.size) return;
    const batch = db.batch();
    for (const [documentPath, value] of overlay) {
      if (value === null) batch.delete(db.doc(documentPath));
      else batch.set(db.doc(documentPath), hydrate(value, (seconds, nanos) => new Timestamp(seconds, nanos)));
    }
    await batch.commit();
  };
  /** Makes what a call wrote part of the world from now on. */
  const adopt = async (paths) => {
    for (const documentPath of paths) {
      const snap = await db.doc(documentPath).get();
      if (snap.exists) baseline.set(documentPath, snap.data());
      else baseline.delete(documentPath);
    }
  };
  return {baseline, plain, refused, putBack, adopt, layOver};
}

function requestFrom(person, data) {
  const uid = PEOPLE[person];
  const now = Math.floor(Date.now() / 1000);
  const token = uid && {uid, sub: uid, phone_number: PHONES[person], auth_time: now, iat: now, exp: now + 3600,
    email: `${person}@example.com`, email_verified: true,
    firebase: {identities: {phone: [PHONES[person]]}, sign_in_provider: "phone"},
    ...(person === "staff" ? {admin: true, adminOwner: true, safetyReviewer: true, support: true} : {})};
  const headers = {"user-agent": "sweep", "x-forwarded-for": "127.0.0.1", "origin": "https://example.com"};
  return {data, acceptsStreaming: false, app: {appId: "sweep-app", token: {}},
    ...(uid ? {auth: {uid, token, rawToken: "sample"}} : {}),
    rawRequest: {headers, header: (name) => headers[name.toLowerCase()], get: (name) => headers[name.toLowerCase()],
      ip: "127.0.0.1", socket: {remoteAddress: "127.0.0.1"}, method: "POST", body: {data}, query: {}}};
}

/** What came of a call, in the words the report uses. */
function outcomeOf(error, noted) {
  if (noted.missing.length) return {kind: "broken", why: `no index: ${noted.missing[0]}`};
  if (!error) return {kind: "ok"};
  const {HttpsError} = require("firebase-functions/v2/https");
  // Nothing outside answers here, as on a day it is down. Saying so is right; crashing is not.
  const outside = noted.outside[0] ?? refusedHost(error);
  if (outside) {
    const told = (error instanceof HttpsError || error?.httpErrorCode) && !["internal", "unknown"].includes(error.code);
    const at = String(error?.stack ?? "").split("\n").find((line) => line.includes("/functions/lib/"))?.replace(/^.*\/functions\/lib\//u, "").replace(/\)$/u, "");
    return told ? {kind: "outside", why: outside} :
      {kind: "broken", why: `crashes when ${outside} ${process.env.SWEEP_OUTSIDE === "refuse" ? "refuses" : "is down"}: ${String(error?.message ?? error).split("\n")[0].slice(0, 160)}`, where: at ?? ""};
  }
  const frames = String(error.stack ?? "").split("\n").filter((line) => line.includes("/functions/lib/"))
    .map((line) => line.replace(/^.*\/functions\/lib\//u, "").replace(/\)$/u, "")).slice(0, 5);
  const where = frames[0] ?? "";
  if (error instanceof HttpsError || error?.httpErrorCode) {
    if (!UNEXPLAINED.has(error.code)) return {kind: "refused", why: `${error.code}: ${error.message}`, where, frames};
    return {kind: "broken", why: `answers only "${error.code}": ${error.message}${noted.badAnswer}`, where};
  }
  return {kind: "broken", why: `${error?.name ?? "Error"}: ${String(error?.message ?? error).split("\n")[0]}`, where};
}

/** Asks a Function that serves web requests, and waits for its whole answer. */
async function visit(page, {method, path: at, query = {}, headers = {}, body = {}, raw = null}) {
  const {EventEmitter} = require("node:events");
  const named = Object.fromEntries(Object.entries({"user-agent": "sweep", ...headers}).map(([name, value]) => [name.toLowerCase(), value]));
  const get = (name) => named[name.toLowerCase()];
  return await new Promise((resolve, reject) => {
    const answer = {status: 200, headers: {}, body: undefined, location: undefined};
    const finish = (rest) => {
      Object.assign(answer, rest);
      res.emit("finish");
      resolve(answer);
      return res;
    };
    const res = Object.assign(new EventEmitter(), {
      status: (status) => Object.assign(res, {statusCode: Object.assign(answer, {status}).status}),
      set: (name, value) => {
        for (const [key, entry] of typeof name === "string" ? [[name, value]] : Object.entries(name)) answer.headers[key.toLowerCase()] = entry;
        return res;
      },
      type: (value) => res.set("Content-Type", value),
      json: (value) => finish({body: structuredClone(value)}),
      send: (value) => finish({body: value}),
      end: () => finish({}),
      redirect: (status, location) => finish({status, location}),
    });
    const req = {method, path: at, url: at, query, headers: named, header: get, get, body: raw === null ? body : JSON.parse(raw), rawBody: Buffer.from(raw ?? JSON.stringify(body)), protocol: "https", ip: "127.0.0.1", socket: {remoteAddress: "127.0.0.1"}};
    Promise.resolve(page(req, res)).catch(reject);
  });
}

function makeCaller({seen, callables, entry, db}, world, contracts) {
  const watched = async (work, {times = 1, overlay = null, keep = false, leave = false} = {}) => {
    await world.layOver(overlay);
    seen.read.clear();
    seen.empty.length = 0;
    seen.ownSchemas.length = 0;
    seen.missing.length = 0;
    seen.written.clear();
    seen.payloadContracts.clear();
    seen.unhandled.length = 0;
    seen.badAnswers.length = 0;
    const attempt = async () => {
      let timer;
      const limit = new Promise((_, reject) => {
        timer = setTimeout(() => reject(new Error(`No answer in ${CALL_LIMIT_MS / 1000} seconds`)), CALL_LIMIT_MS);
      });
      try {
        const result = await Promise.race([work(), limit]);
        return {result};
      } catch (error) {
        return {error};
      } finally {
        clearTimeout(timer);
      }
    };
    seen.skipRateLimit = times > 1;
    const began = Date.now();
    const {answer: answers, outside} = await followCall(() => Promise.all(Array.from({length: times}, attempt)));
    const noted = {outside: [...outside], missing: [...seen.missing],
      badAnswer: seen.badAnswers.length ? ` [answer ${seen.badAnswers[0]}]` : ""};
    const paths = [...seen.written];
    const outcomes = [...answers.map(({error}) => error), ...seen.unhandled].map((error) => outcomeOf(error, noted));
    const outcome = outcomes.find(({kind}) => kind === "broken") ?? outcomes.find(({kind}) => kind === "ok") ?? outcomes[0];
    const contractsUsed = [...seen.payloadContracts];
    // A record the call left behind must still follow its contract.
    const invalid = [];
    const made = [];
    for (let at = 0; at < paths.length; at += 200) {
      const snaps = await db.getAll(...paths.slice(at, at + 200).map((entry) => db.doc(entry)));
      for (const snap of snaps) {
        if (!snap.exists) continue;
        if (snap.createTime.toMillis() >= began) made.push(snap.ref.path);
        const value = written(snap.data());
        // A copy with less in it, for a host who may see less, keeps the record's own shape.
        const options = contractsAt(contracts, snap.ref.path.replace(/^hostReducedCopies\/[^/]+\//u, ""));
        if (!options.length) invalid.push(`${snap.ref.path.split("/")[0]}: no contract describes this record`);
        else {
          const wrong = options.map(({schema}) => failures(schema, value));
          if (wrong.every((list) => list.length)) {
            const [first] = wrong[0];
            invalid.push(`${snap.ref.parent.id}${first.instancePath} ${first.message}${
              first.params?.additionalProperty ? ` (${first.params.additionalProperty})` : ""}`);
          }
        }
      }
    }
    const unchanged = paths.length === 0;
    const read = new Map(seen.read);
    const empty = [...seen.empty];
    const ownSchemas = [...seen.ownSchemas];
    if (keep) await world.adopt(paths);
    // The caller puts these back itself, once nothing needs them.
    else if (!leave) await world.putBack(new Set([...paths, ...(overlay?.keys() ?? [])]));
    return {read, empty, ownSchemas, outcome, invalid: [...new Set(invalid)], contractsUsed, paths, made, unchanged, result: answers[0].result, error: answers[0].error};
  };
  const call = (name, person, payload, options) => watched(() => callables[name].run(requestFrom(person, structuredClone(payload))), options);
  // The same watch over a Function that serves web requests instead.
  call.page = (name, request, options) => watched(() => visit(entry[name], structuredClone(request)), options);
  // And over a Function nobody calls, such as one on a timer.
  call.work = watched;
  return call;
}

/** Fields that carry an id made up by whoever asks, so that asking again is safe. */
const REPEAT_IDS = ["requestId", "clientRequestId", "idempotencyKey", "clientOperationId", "operationId", "attemptId", "commandId"];
/** Records that count every call, repeated or not. */
const COUNTS_CALLS = new Set(["rateLimits"]);

/**
 * Calls whose id is not one the caller made up for a repeat. In the first
 * five it names the thing being decided, and a second decision is refused,
 * or for a recommendation written down again. The last never keeps the reply
 * it wrote, so it has nothing to give back.
 */
const ONCE_ONLY = new Set(["adminDecideAssistantConnection", "adminDecideOrganizerClaim", "adminRecommendOrganizerClaim",
  "adminUpdateTakedownRequest", "decideAgentConnection", "previewProgramAssistantReply"]);

/**
 * Sends a call that has just worked again, a moment later, as an app does
 * when the first answer never arrived. It must work, and make nothing new.
 * The first call's records must still be there.
 */
async function askAgain(call, name, person, payload) {
  if (ONCE_ONLY.has(name) || !REPEAT_IDS.some((key) => typeof payload?.[key] === "string")) return null;
  await new Promise((resolve) => setTimeout(resolve, 5));
  const answer = await call(name, person, payload, {leave: true});
  const added = answer.made.filter((at) => !COUNTS_CALLS.has(at.split("/").at(-2)));
  const faults = [
    ...(answer.outcome.kind === "ok" ? [] : [`refuses the same request sent again: ${answer.outcome.why}`]),
    ...(added.length ? [`does its work twice when the same request is sent again: another ${[...new Set(added.map((at) => at.split("/").at(-2)))].sort().join(", ")}`] : []),
  ];
  return {answer, faults};
}

/** The inputs worth trying for one contract: least, most, and one at a time. */
function payloadsFor(schema, now) {
  if (!schema) return [["empty", {}]];
  const options = {bind, now};
  const branches = (schema.oneOf ?? schema.anyOf ?? [null]).length;
  const list = [];
  for (let branch = 0; branch < branches; branch += 1) {
    const label = branches > 1 ? `form ${branch + 1}, ` : "";
    list.push([`${label}required only`, build(schema, {...options, branch})]);
    list.push([`${label}everything`, build(schema, {...options, branch, optional: "all"})]);
  }
  const required = new Set(schema.required ?? []);
  for (const [key, property] of Object.entries(schema.properties ?? {})) {
    if (!required.has(key)) list.push([`with ${key}`, build(schema, {...options, optional: new Set([key])})]);
    for (const value of (property.enum ?? []).slice(0, 12)) {
      list.push([`${key}=${value}`, build(schema, {...options, optional: new Set([key]),
        bind: (name, part, at) => at.length === 1 && name === key ? value : bind(name, part, at)})]);
    }
  }
  const tried = new Set();
  const valid = list.filter(([, payload]) => {
    const text = JSON.stringify(payload);
    return !failures(schema, payload).length && !tried.has(text) && tried.add(text);
  });
  return valid.length ? valid : [["incomplete", list[0][1]]];
}

const camel = (file) => file.replace(/_payload\.schema\.json$/u, "").replace(/_([a-z0-9])/gu, (_, letter) => letter.toUpperCase());

const WAYS_IN = path.join(__dirname, "ways_in.json");
const readWaysIn = () => fs.existsSync(WAYS_IN) ? JSON.parse(fs.readFileSync(WAYS_IN, "utf8")).functions : {};

/** A stage with the practice world on it, ready to call any Function. */
async function openWorld({shard, optional, make, project = `demo-catch-sweep-${optional}-${shard}`}) {
  const now = new Date();
  const stage = openStage({project});
  const contracts = [...recordContracts(), ...operationContracts()];
  const world = await seedWorld(stage.db, {now, optional, make});
  const call = makeCaller(stage, world, contracts);
  const schemas = require("./contractRegistry.cjs").schemas();
  const directory = path.join(FUNCTIONS, "../contracts/callables");
  const named = new Map(fs.readdirSync(directory).map((file) => [camel(file), require(path.join(directory, file)).title]));

  /** What a Function takes: its contract, its own schema, or what it asks for. */
  async function inputFor(name) {
    const first = name.startsWith("admin") ? "staff" : "owner";
    let answer = await call(name, first, {});
    const title = answer.contractsUsed[0] ?? named.get(name);
    if (schemas.has(title)) return {title, schema: schemas.get(title), first, payloads: payloadsFor(schemas.get(title), now)};
    // Some areas check input with their own code and say which field is
    // missing. Following those answers reaches past the check.
    const learned = {};
    for (let round = 0; round < 12; round += 1) {
      if (answer.ownSchemas.length) {
        const [schema] = answer.ownSchemas;
        return {title: `${name} (own schema)`, schema, first, payloads: payloadsFor(schema, now)};
      }
      const wanted = [...String(answer.outcome.why ?? "").matchAll(
        /(?:\b([a-z]\w+) (?:is )?required|required property '(\w+)')/gu)].map((match) => match[1] ?? match[2]);
      const added = wanted.filter((key) => !(key in learned));
      if (!added.length) break;
      for (const key of added) learned[key] = guess(key);
      answer = await call(name, first, learned);
    }
    return {title: null, schema: null, first, payloads: [["learned", learned]]};
  }
  return {now, stage, contracts, world, call, inputFor};
}

const inShard = (names, {shard, shards, only}) =>
  names.filter((name, index) => only ? only.includes(name) : index % shards === shard - 1);
const RANK = {ok: 3, outside: 2, refused: 1, broken: 0};
const EVERYONE = ["nobody", "stranger", "guest", "host", "owner", "staff"];

/**
 * Sweeps the callables in this shard.
 * @return {Promise<object[]>} One row per callable: who reached it, how far,
 *   and everything that broke.
 */
async function sweep({shard = 1, shards = 1, only = null, optional = "all", waysIn = {}, log = () => {}} = {}) {
  const {now, stage, contracts, world, call, inputFor} = await openWorld({shard, optional});
  const policies = require(path.join(LIB, "platform/callables/callable.js")).declaredCallables();
  const rows = [];
  for (const name of inShard(Object.keys(stage.callables), {shard, shards, only})) {
    const began = Date.now();
    const row = {name, policy: policies.get(name)?.policy.name ?? null, reached: {}, broken: [], payloads: 0, contract: null, best: null};
    const note = (person, label, answer) => {
      if (answer.outcome.kind === "broken") row.broken.push({person, label, ...answer.outcome});
      for (const why of answer.invalid) row.broken.push({person, label, why: `stores a record outside its contract: ${why}`});
    };
    const input = await inputFor(name);
    // The saved way in, if this Function needs one, sets its stage.
    const way = waysIn[name];
    const prepared = (payload, steps) => way ? follow(steps, {contracts, plain: world.plain, payload, now}) : {payload, overlay: null};
    const start = way ? [...input.payloads].sort(([left], [right]) => (right === way.payload) - (left === way.payload)) : input.payloads;
    row.contract = input.title;
    row.payloads = input.payloads[0]?.[0] === "incomplete" ? 0 : input.payloads.length;
    const attempt = (person, payload, options = {}) => {
      const stageFor = prepared(payload, way?.steps ?? []);
      return call(name, person, stageFor.payload, {...options, overlay: stageFor.overlay});
    };
    for (const person of EVERYONE) {
      let reached = null;
      for (const [label, payload] of start.slice(0, 2)) {
        const answer = await attempt(person, payload);
        note(person, label, answer);
        if (!reached || RANK[answer.outcome.kind] > RANK[reached.kind]) {
          reached = {...answer.outcome, wrote: answer.paths.filter((entry) => !entry.startsWith("rateLimits/")).length};
        }
      }
      row.reached[person] = reached;
    }
    row.best = [way?.person ?? input.first, "owner", "guest", "host", "staff", "stranger", "nobody"]
      .reduce((best, person) => RANK[row.reached[person].kind] > RANK[row.reached[best].kind] ? person : best);
    for (const [label, payload] of input.payloads.slice(2, 60)) note(row.best, label, await attempt(row.best, payload));
    if (row.reached[row.best].kind === "ok") {
      for (const [label, payload] of start.slice(0, 2)) {
        const stageFor = prepared(payload, way?.steps ?? []);
        const first = await call(name, row.best, stageFor.payload, {overlay: stageFor.overlay, leave: true});
        const again = first.outcome.kind === "ok" ? await askAgain(call, name, row.best, stageFor.payload) : null;
        await world.putBack(new Set([...first.paths, ...(again?.answer.paths ?? []), ...(stageFor.overlay?.keys() ?? [])]));
        for (const why of again?.faults ?? []) row.broken.push({person: row.best, label: `${label}, sent again`, why});
      }
    }
    note(row.best, "twice at once", await attempt(row.best, start[0][1], {times: 2}));
    // Records written before a field existed lack it, and some were never
    // written at all. A call that works must cope with both.
    const usual = await attempt(row.best, start[0][1]);
    if (usual.outcome.kind === "outside") {
      // The other bad day: they answer, and say no.
      process.env.SWEEP_OUTSIDE = "refuse";
      try {
        note(row.best, "refused outside", await attempt(row.best, start[0][1]));
      } finally {
        delete process.env.SWEEP_OUTSIDE;
      }
    }
    if (usual.outcome.kind === "ok") {
      const stageFor = prepared(start[0][1], way?.steps ?? []);
      const again = async (label, documentPath, value) => {
        const overlay = new Map(stageFor.overlay ?? []);
        overlay.set(documentPath, value);
        note(row.best, label, await call(name, row.best, stageFor.payload, {overlay}));
      };
      for (const [documentPath, exists] of usual.read) {
        const collection = documentPath.split("/").at(-2);
        if (!exists || collection === "rateLimits") continue;
        const older = recordAt(contracts, documentPath, stageFor.payload, now, ["none"]);
        const current = stageFor.overlay?.get(documentPath) ?? world.plain.get(documentPath);
        // Keep what the current record says wherever the older one says anything.
        if (older && current) {
          await again(`${collection} in its oldest form`, documentPath, Object.fromEntries(Object.keys(older).map((key) =>
            [key, current[key] ?? older[key]])));
        }
      }
      for (const documentPath of usual.paths) {
        const collection = documentPath.split("/").at(-2);
        if (collection !== "rateLimits" && (stageFor.overlay?.get(documentPath) ?? world.plain.get(documentPath))) {
          await again(`without ${collection}`, documentPath, null);
        }
      }
    }
    const same = new Set();
    row.broken = row.broken.filter(({why, where}) => !same.has(`${why}|${where}`) && same.add(`${why}|${where}`));
    row.ms = Date.now() - began;
    rows.push(row);
    log(row);
  }
  return {rows, refused: world.refused, records: world.baseline.size};
}

/** Looks for a way in to every callable in this shard that lacks one. */
async function exploreAll({shard = 1, shards = 1, only = null, missing = false, budget = 300, log = () => {}} = {}) {
  const {now, stage, contracts, world, call, inputFor} = await openWorld({shard, optional: "all"});
  const rows = [];
  const known = missing ? readWaysIn() : {};
  for (const name of inShard(Object.keys(stage.callables).filter((entry) => !(entry in known)), {shard, shards, only})) {
    const began = Date.now();
    const input = await inputFor(name);
    const people = [...new Set([input.first, "owner", "guest", "host", "staff", "nobody"])];
    const starts = input.payloads.slice(0, 6).flatMap(([label, payload]) => people.map((person) => ({person, label, payload})));
    const result = await explore(call, name, {contracts, plain: world.plain, schema: input.schema, now, lib: LIB, starts}, {budget});
    rows.push({name, ...result, ms: Date.now() - began});
    log({name, calls: result.calls, ms: Date.now() - began, steps: result.found?.steps, reaches: result.found?.reaches,
      closest: result.closest, broken: result.broken.map(({why}) => why)});
  }
  return {rows};
}


if (require.main === module) {
  const option = (name, fallback) => process.argv.find((arg) => arg.startsWith(`--${name}=`))?.split("=").slice(1).join("=") ?? fallback;
  const [shard, shards] = option("shard", "1/1").split("/").map(Number);
  const output = option("out", null);
  sweep({shard, shards, optional: option("world", "all"), waysIn: readWaysIn(), only: option("only", null)?.split(",") ?? null}).then((report) => {
    if (output) fs.writeFileSync(output, JSON.stringify(report, null, 1));
    else fs.writeSync(1, JSON.stringify(report, null, 1));
    process.exit(0);
  }).catch((error) => {
    console.error(error);
    process.exit(1);
  });
}
