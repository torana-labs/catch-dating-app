"use strict";

// The four places everything a Function does passes through. Installing them
// before Functions load lets the sweep watch 579 callables without knowing
// anything about one of them:
//   network   nothing leaves this machine; an attempt is noted and refused
//   accounts  Firebase Auth answers from the practice world's people
//   writes    every document a call wrote, so it can be checked and undone
//   payloads  which contract a call checked its input against

const net = require("node:net");
const path = require("node:path");
const {OutsideWorldError, aboutToAnswer, answers, noteOutside} = require("./outsideCalls.cjs");
const {PEOPLE, PHONES} = require("./world.cjs");

const LOCAL = new Set(["127.0.0.1", "localhost", "::1", "[::1]"]);

function install(seen) {
  const connect = net.Socket.prototype.connect;
  net.Socket.prototype.connect = function guarded(...args) {
    const [first] = args.flat();
    const host = typeof first === "object" ? first?.host ?? (first?.path ? "localhost" : "localhost") :
      typeof args[1] === "string" ? args[1] : "localhost";
    if (LOCAL.has(host)) return connect.apply(this, args);
    noteOutside(host);
    process.nextTick(() => this.destroy(new OutsideWorldError(host)));
    return this;
  };
  const realFetch = globalThis.fetch;
  globalThis.fetch = async (input, init) => {
    const {hostname} = new URL(typeof input === "string" ? input : input.url ?? String(input));
    if (LOCAL.has(hostname)) return realFetch(input, init);
    if (answers.has(hostname)) aboutToAnswer(hostname);
    if (answers.has(hostname)) return Response.json(await answers.get(hostname)({url: String(input.url ?? input), body: JSON.parse(init?.body ?? "null")}));
    noteOutside(hostname);
    // Set while the sweep asks the other question: what if they answer, and say no?
    if (process.env.SWEEP_OUTSIDE === "refuse") return Response.json({error: {message: "Refused.", code: 100}}, {status: 400});
    throw new OutsideWorldError(hostname);
  };

  // Secret Manager retries a refused connection for minutes, in the background,
  // where the next Function would be blamed for it. Refuse before it connects.
  const {SecretManagerServiceClient} = require("@google-cloud/secret-manager");
  for (const name of Object.getOwnPropertyNames(SecretManagerServiceClient.prototype)) {
    if (!/^(?:access|add|create|delete|destroy|disable|enable|get|list|update)[A-Z]?.*Secret/u.test(name) || /Async$|Stream$/u.test(name)) continue;
    SecretManagerServiceClient.prototype[name] = async (request) => {
      if (answers.has("secretmanager.googleapis.com")) aboutToAnswer("secretmanager.googleapis.com");
      if (answers.has("secretmanager.googleapis.com")) return await answers.get("secretmanager.googleapis.com")({call: name, request});
      noteOutside("secretmanager.googleapis.com");
      throw new OutsideWorldError("secretmanager.googleapis.com");
    };
  }

  const {WriteBatch} = require("@google-cloud/firestore");
  const commit = WriteBatch.prototype._commit;
  for (const method of ["create", "set", "update", "delete"]) {
    const original = WriteBatch.prototype[method];
    WriteBatch.prototype[method] = function noted(ref, ...rest) {
      (this.sweepPaths ??= new Set()).add(ref.path);
      return original.call(this, ref, ...rest);
    };
  }
  WriteBatch.prototype._commit = async function noted(...args) {
    for (const written of this.sweepPaths ?? []) seen.written.add(written);
    return await commit.apply(this, args);
  };

  // What a call looked for, and whether it was there.
  const {DocumentReader} = require(path.join(path.dirname(require.resolve("@google-cloud/firestore")), "document-reader.js"));
  const readDocuments = DocumentReader.prototype._get;
  DocumentReader.prototype._get = async function noted(...args) {
    const answer = await readDocuments.apply(this, args);
    for (const snap of answer.result) seen.read.set(snap.ref.path, snap.exists);
    return answer;
  };
  const {Query} = require("@google-cloud/firestore");
  const readQuery = Query.prototype._get;
  Query.prototype._get = async function noted(...args) {
    const answer = await readQuery.apply(this, args);
    for (const snap of answer.result.docs) seen.read.set(snap.ref.path, true);
    if (answer.result.empty) seen.empty.push(this.toProto().structuredQuery);
    return answer;
  };

  const {getAuth} = require("firebase-admin/auth");
  // An account made during a call exists from then on, and may do nothing.
  const made = new Map();
  const record = (uid) => {
    if (made.has(uid)) return made.get(uid);
    const role = Object.keys(PEOPLE).find((name) => PEOPLE[name] === uid);
    if (!role) throw Object.assign(new Error("No account has this id."), {code: "auth/user-not-found"});
    return {uid, phoneNumber: PHONES[role], email: `${role}@example.com`, emailVerified: true, disabled: false,
      displayName: `Sample ${role}`, customClaims: role === "staff" ? {admin: true, adminOwner: true} : {},
      providerData: [{providerId: "phone", uid: PHONES[role], phoneNumber: PHONES[role]}],
      metadata: {creationTime: "2026-01-01T00:00:00Z", lastSignInTime: "2026-01-02T00:00:00Z"}, tokensValidAfterTime: "2026-01-01T00:00:00Z"};
  };
  const accounts = {
    getUser: async (uid) => record(uid),
    getUserByPhoneNumber: async (phone) => record(PEOPLE[Object.keys(PHONES).find((role) => PHONES[role] === phone)]),
    getUserByEmail: async (email) => record(PEOPLE[email.split("@")[0]]),
    getUsers: async (ids) => {
      const users = ids.flatMap((id) => {
        try {
          return [record(id.uid ?? PEOPLE[Object.keys(PHONES).find((role) => PHONES[role] === id.phoneNumber)])];
        } catch {
          return [];
        }
      });
      return {users, notFound: ids.filter((id) => id.uid && !users.some((user) => user.uid === id.uid))};
    },
    listUsers: async () => ({users: Object.values(PEOPLE).map(record)}),
    createUser: async ({uid = "new-account-sweep-000001", ...rest}) => {
      const account = {emailVerified: false, disabled: false, customClaims: {}, providerData: [], metadata: {}, ...rest, uid};
      made.set(uid, account);
      return account;
    },
    createCustomToken: async () => "sample-custom-token",
    verifyIdToken: async () => { throw Object.assign(new Error("Not a token."), {code: "auth/argument-error"}); },
  };
  for (const name of ["updateUser", "setCustomUserClaims", "revokeRefreshTokens", "deleteUser", "deleteUsers"]) {
    accounts[name] = async (uid) => typeof uid === "string" ? record(uid) : {successCount: 0, failureCount: 0, errors: []};
  }
  const base = Object.getPrototypeOf(Object.getPrototypeOf(getAuth()));
  for (const [name, answer] of Object.entries(accounts)) base[name] = answer;

  const {getMessaging} = require("firebase-admin/messaging");
  const messaging = Object.getPrototypeOf(getMessaging());
  for (const name of ["send", "sendEach", "sendEachForMulticast"]) {
    messaging[name] = async (message) => {
      noteOutside("fcm");
      const count = Array.isArray(message) ? message.length : message.tokens?.length ?? 1;
      return name === "send" ? "sample-message" : {successCount: count, failureCount: 0,
        responses: Array.from({length: count}, () => ({success: true, messageId: "sample-message"}))};
    };
  }
}

/** Notes the contract behind each payload check. Call before Functions load. */
function watchPayloadChecks(seen, libRoot) {
  const runtime = require(`${libRoot}/platform/generated/schemaValidationRuntime.js`);
  const lazy = runtime.lazyValidator;
  runtime.lazyValidator = (schema) => {
    const validate = lazy(schema);
    if (/CallableResponse$/u.test(schema.title ?? "")) {
      // An answer that breaks its own contract; the Function only says so.
      const answered = (data) => {
        const right = validate(data);
        const [first] = right ? [] : validate.errors ?? [];
        if (first) seen.badAnswers.push(`${first.instancePath} ${first.message}`);
        return right;
      };
      Object.defineProperty(answered, "errors", {get: () => validate.errors});
      return answered;
    }
    if (!/CallablePayload$/u.test(schema.title ?? "")) return validate;
    const noted = (data) => {
      seen.payloadContracts.add(schema.title);
      return validate(data);
    };
    Object.defineProperty(noted, "errors", {get: () => validate.errors});
    return noted;
  };
  // Areas that check input with a schema of their own.
  const {default: Ajv} = require("ajv");
  const compile = Ajv.prototype.compile;
  Ajv.prototype.compile = function noted(schema, ...rest) {
    const validate = compile.call(this, schema, ...rest);
    if (!schema || typeof schema !== "object" || /(?:CallablePayload|CallableResponse|Document)$/u.test(schema.title ?? "")) return validate;
    return new Proxy(validate, {apply: (target, self, args) => {
      seen.ownSchemas.push(schema);
      return Reflect.apply(target, self, args);
    }});
  };
}

/**
 * Lets the sweep leave the shared rate-limit counter out of a call made twice
 * at once. The emulator locks where production retries, so two calls meeting
 * on that one counter take seconds and say nothing about the Function itself.
 */
function watchRateLimits(seen, libRoot) {
  const limits = require(`${libRoot}/platform/callables/rateLimit.js`);
  const check = limits.checkRateLimit;
  limits.checkRateLimit = async (...args) => seen.skipRateLimit ? undefined : await check(...args);
}

module.exports = {install, OutsideWorldError, watchPayloadChecks, watchRateLimits};
