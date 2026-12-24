"use strict";

// Who gets as far as a deployed callable. First, every one is called over HTTP
// the way a script outside the apps would, with no App Check token, and must
// turn the caller away before its own checks run. Then each must say, under
// its own name, who may call it. Both read the built Functions, so they hold
// however a Function was put together.
const assert = require("node:assert/strict");
const http = require("node:http");
const test = require("node:test");

process.env.GCLOUD_PROJECT ??= "demo-app-check";
// The SDK logs each refusal, and keeps the console it finds when it loads.
console.debug = console.warn = () => {};
const deployed = require("../lib/index.js");
const {declaredCallables} = require("../lib/platform/callables/callable.js");

const callables = () => Object.keys(deployed)
  .filter((name) => deployed[name]?.__endpoint?.callableTrigger).sort();

const post = (port, name) => new Promise((resolve, reject) => {
  const request = http.request({port, path: `/${name}`, method: "POST",
    headers: {"content-type": "application/json"}}, (response) => {
    let body = "";
    response.on("data", (chunk) => {
      body += chunk;
    }).on("end", () => resolve({status: response.statusCode, body}));
  });
  request.on("error", reject);
  request.end(JSON.stringify({data: {}}));
});

test("every deployed callable refuses a caller without App Check", async (t) => {
  const names = callables();
  assert.ok(names.length > 500, `only ${names.length} callables were loaded`);
  const app = require("express")();
  app.use(require("express").json());
  app.post("/:name", (request, response) => deployed[request.params.name](request, response));
  const server = http.createServer(app).listen(0);
  t.after(() => server.close());
  const {port} = server.address();
  const open = [];
  for (const name of names) {
    const {status, body} = await post(port, name);
    // The SDK's own refusal; a Function's sign-in refusal has its own words.
    if (status !== 401 || JSON.parse(body).error?.message !== "Unauthenticated") {
      open.push(`${name}: ${status} ${body.slice(0, 120)}`);
    }
  }
  assert.deepEqual(open, []);
});

test("every deployed callable declares a policy under its own name", async () => {
  const {waiting} = await import("../../tool/audit/check_callable_policy.mjs");
  const declared = declaredCallables();
  const names = callables();
  assert.deepEqual(names.filter((name) => !declared.has(name)), Object.values(waiting).flat().sort());
  for (const name of names.filter((each) => declared.has(each))) assert.match(declared.get(name).policy.name, /^\w+(\(.+\))?( or \w+\(.+\))?(, phone confirmed)?$/u, name);
});

test("only the isolated demo suite may go without App Check", () => {
  const {appCheckCallableOptions, enforceAppCheckForRuntime} = require("../lib/shared/callableOptions.js");
  assert.equal(appCheckCallableOptions.enforceAppCheck, true);
  assert.equal(appCheckCallableOptions.invoker, "public", "App Check, not IAM, turns strangers away");
  assert.equal(enforceAppCheckForRuntime({}), true);
  const demo = {FUNCTIONS_EMULATOR: "true", GCLOUD_PROJECT: "demo-catch",
    FIREBASE_AUTH_EMULATOR_HOST: "127.0.0.1:9099", FIRESTORE_EMULATOR_HOST: "127.0.0.1:8080",
    FIREBASE_STORAGE_EMULATOR_HOST: "127.0.0.1:9199"};
  assert.equal(enforceAppCheckForRuntime(demo), false);
  for (const name of Object.keys(demo)) {
    assert.equal(enforceAppCheckForRuntime({...demo, [name]: undefined}), true, name);
    assert.equal(enforceAppCheckForRuntime({...demo, [name]: `${demo[name]}-elsewhere`}), true, name);
  }
});
