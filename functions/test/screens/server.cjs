"use strict";

// The practice backend for an app that is not a web page. The Flutter screen
// checks start this, then send it the app's Function calls and its own
// database reads and writes. Function calls run the real code. Database
// requests go through firestore.rules as the signed-in person, and a query
// production would refuse for want of an index is refused here too.
//
//   node functions/test/screens/server.cjs --shard=host-1 --person=owner
//
// It prints one line of JSON when it is ready.

const fs = require("node:fs");
const http = require("node:http");
const path = require("node:path");
const {openBackend} = require("./backend.cjs");
const {CONNECTION_ID, PAYMENT_ID} = require("./records.cjs");
const {missingIndexes, readIndexes} = require("../sweep/firestoreIndexes.cjs");
const {PEOPLE, PHONES, idFor} = require("../sweep/world.cjs");

const RULES = process.env.CATCH_SCREENS_RULES ?? path.resolve(__dirname, "../../../firestore.rules");
const PARAMETERS = ["organizerId", "eventId", "formId", "programId", "contactId", "responseId", "sessionId", "applicationId",
  "pickupPointId", "hotelId", "audienceId", "functionId", "matchId", "invitationId",
  "householdId", "guestId", "threadId", "momentId", "vendorId"];
const encode = (value) => Buffer.from(JSON.stringify(value)).toString("base64url");

async function openServer({shard, person}) {
  const backend = await openBackend({shard});
  const project = process.env.GCLOUD_PROJECT;
  const emulator = `http://${process.env.FIRESTORE_EMULATOR_HOST}`;
  const documents = `projects/${project}/databases/(default)/documents`;
  const indexes = readIndexes();

  const loaded = await fetch(`${emulator}/emulator/v1/projects/${project}:securityRules`, {method: "PUT",
    body: JSON.stringify({rules: {files: [{name: "firestore.rules", content: fs.readFileSync(RULES, "utf8")}]}})});
  if (!loaded.ok) throw new Error(`The emulator refused firestore.rules: ${await loaded.text()}`);

  const bearer = (who) => {
    const uid = PEOPLE[who];
    if (!uid) return {};
    const now = Math.floor(Date.now() / 1000);
    const token = [{alg: "none"}, {iss: `https://securetoken.google.com/${project}`, aud: project, sub: uid, user_id: uid,
      auth_time: now, iat: now, exp: now + 3600, phone_number: PHONES[who], email: `${who}@example.com`, email_verified: true,
      firebase: {identities: {}, sign_in_provider: "phone"}}].map(encode).join(".") + ".";
    return {authorization: `Bearer ${token}`};
  };
  const database = async (who, suffix, body) => {
    const response = await fetch(`${emulator}/v1/${documents}${suffix}`, {method: "POST", body: JSON.stringify(body),
      headers: {"content-type": "application/json", ...bearer(who)}});
    const answer = await response.json();
    const error = Array.isArray(answer) ? answer.find((row) => row.error)?.error : answer.error;
    if (error) return {error: {code: String(error.status ?? "UNKNOWN").toLowerCase().replaceAll("_", "-"), message: error.message}};
    return {answer};
  };
  const bare = (name) => name.slice(documents.length + 1);
  const row = (document) => ({path: bare(document.name), fields: document.fields ?? {}});

  // What the app changed stays until it asks for the world as it was, so
  // something just made can be opened.
  const changed = new Set();
  const note = (paths) => {
    for (const at of paths) changed.add(at);
    return paths;
  };
  const doors = {
    call: async (who, {name, data}) => {
      const {kind, why, body, wrote = []} = await backend.answer(name, who, data, {leave: true});
      return {kind, why, wrote: note(wrote), ...body};
    },
    undo: async () => {
      await backend.world.putBack(changed);
      changed.clear();
      return {};
    },
    get: async (who, {path: at}) => {
      const {answer, error} = await database(who, ":batchGet", {documents: [`${documents}/${at}`]});
      return error ? {error} : {document: answer[0].found ? row(answer[0].found) : null};
    },
    query: async (who, {parent = "", structuredQuery}) => {
      const needed = missingIndexes(indexes, structuredQuery);
      if (needed.length) return {error: {code: "failed-precondition", message: `The query requires an index: ${needed.join("; ")}`}};
      const {answer, error} = await database(who, `${parent && `/${parent}`}:runQuery`, {structuredQuery});
      return error ? {error} : {documents: answer.filter(({document}) => document).map(({document}) => row(document))};
    },
    // What the app writes itself is checked by the rules.
    commit: async (who, {writes}) => {
      const full = writes.map((write) => write.update ?
        {...write, update: {...write.update, name: `${documents}/${write.update.name}`}} :
        {...write, delete: `${documents}/${write.delete}`});
      const {error} = await database(who, ":commit", {writes: full});
      return error ? {error} : {wrote: note(writes.map((write) => write.update?.name ?? write.delete))};
    },
  };

  const server = http.createServer(async (request, response) => {
    let text = "";
    for await (const chunk of request) text += chunk;
    let body;
    try {
      const {person: who = person, ...rest} = JSON.parse(text || "{}");
      const door = doors[request.url.slice(1)];
      body = door ? await door(who, rest) : {error: {code: "not-found", message: `Nothing answers ${request.url}.`}};
    } catch (error) {
      console.error(error);
      body = {error: {code: "internal", message: `The practice backend crashed on ${request.url}. Its own output says why.`}};
    }
    response.writeHead(200, {"content-type": "application/json"});
    response.end(JSON.stringify(body));
  });
  // The app keeps its connections; closing one it is about to use breaks a read.
  server.keepAliveTimeout = 600_000;
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  // Route parameters that go by another name in the records.
  const ids = {...Object.fromEntries(PARAMETERS.map((name) => [name, idFor(name)])), participantUid: PEOPLE.guest, connectionId: CONNECTION_ID, uid: PEOPLE.owner,
    paymentId: PAYMENT_ID};
  return {origin: `http://127.0.0.1:${server.address().port}`, documents, uid: PEOPLE[person], phone: PHONES[person], people: PEOPLE, ids};
}

module.exports = {openServer};

if (require.main === module) {
  const flags = Object.fromEntries(process.argv.slice(2).map((flag) => flag.replace(/^--/u, "").split("=")));
  openServer({shard: flags.shard ?? "app", person: flags.person ?? "owner"}).then((ready) => {
    console.log(JSON.stringify(ready));
    // The test that started this owns it: when its pipe closes, so does this.
    process.stdin.resume();
    process.stdin.on("end", () => process.exit(0));
  }, (error) => {
    console.error(error);
    process.exit(1);
  });
}
