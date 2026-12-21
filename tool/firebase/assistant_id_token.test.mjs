import assert from "node:assert/strict";
import test from "node:test";
import {mintAssistantIdToken, parseArgs} from "./assistant_id_token.mjs";

function fakeAdmin(user) {
  const state = {deleted: false, minted: null};
  return {state, admin: {
    credential: {applicationDefault: () => ({})},
    initializeApp: () => ({
      auth: () => ({
        getUser: async () => user,
        createCustomToken: async (uid) => {
          state.minted = uid; return "custom-token";
        },
      }),
      delete: async () => { state.deleted = true; },
    }),
  }};
}

const options = {uid: "agent-claude-uid", project: "demo-catch",
  webApiKey: "fixture-key"};

test("sign-in is refused for an account holding any role", async () => {
  const {admin, state} = fakeAdmin({disabled: false,
    customClaims: {adminOwner: true}});
  await assert.rejects(mintAssistantIdToken({...options,
    loadAdmin: () => admin,
    fetchImpl: async () => { throw new Error("must not exchange"); }}),
  {code: "NOT_AN_AGENT"});
  assert.equal(state.minted, null);
  assert.equal(state.deleted, true);
});

test("sign-in exchanges a custom token for the agent's ID token", async () => {
  const {admin, state} = fakeAdmin({disabled: false, customClaims: {}});
  const exchanged = [];
  const idToken = await mintAssistantIdToken({...options,
    loadAdmin: () => admin, fetchImpl: async (url, init) => {
      exchanged.push({url, body: JSON.parse(init.body)});
      return {ok: true, status: 200,
        json: async () => ({idToken: "agent-id-token"})};
    }});
  assert.equal(idToken, "agent-id-token");
  assert.equal(state.minted, "agent-claude-uid");
  assert.equal(exchanged[0].body.token, "custom-token");
  assert.match(exchanged[0].url, /signInWithCustomToken\?key=fixture-key$/u);
  assert.equal(state.deleted, true);
});

test("arguments are named and complete", () => {
  assert.deepEqual(parseArgs(["--uid", "agent-uid", "--project", "demo-catch",
    "--web-api-key", "fixture-key"]), {uid: "agent-uid",
    project: "demo-catch", webApiKey: "fixture-key"});
  assert.throws(() => parseArgs(["--uid"]), {code: "ARGS"});
  assert.throws(() => parseArgs(["--token", "x"]), {code: "ARGS"});
});
