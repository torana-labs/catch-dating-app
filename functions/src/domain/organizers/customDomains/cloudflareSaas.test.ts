import {strict as assert} from "node:assert";
import {describe, it} from "node:test";
import {cloudflareSaasProvider, CustomHostnameProviderError} from
  "./cloudflareSaas";

const zoneId = "0123456789abcdef0123456789abcdef";
const entry = {id: "9f1c2d3e-0000-4000-8000-000000000001",
  hostname: "www.example-events.test", status: "pending",
  ssl: {status: "pending_validation",
    validation_errors: [{message: "CAA records block issuance"}]},
  verification_errors: ["No valid CNAME"]};

type Call = {method: string; url: string; body: unknown; auth: string | null};

function provider(answers: Array<{status: number; body: unknown} | Error>) {
  const calls: Call[] = [];
  const send = (async (url: string, init: RequestInit) => {
    calls.push({method: String(init.method), url,
      body: init.body ? JSON.parse(String(init.body)) : null,
      auth: new Headers(init.headers).get("authorization")});
    const answer = answers.shift();
    if (!answer || answer instanceof Error) {
      throw answer ?? new Error("unexpected call");
    }
    return new Response(JSON.stringify(answer.body), {status: answer.status});
  }) as unknown as typeof fetch;
  return {calls, client: cloudflareSaasProvider({zoneId,
    apiToken: async () => "test-token", fetch: send})};
}

const ok = (result: unknown) => ({status: 200, body: {success: true, result}});

describe("the web address provider", () => {
  it("adds an address once, and reads what it said", async () => {
    const {calls, client} = provider([
      // The filter also returns longer names.
      ok([{...entry, id: "another-entry", hostname: `x.${entry.hostname}`}]),
      ok(entry),
    ]);
    assert.deepEqual(await client.ensure(entry.hostname), {id: entry.id,
      hostname: entry.hostname, hostnameStatus: "pending",
      sslStatus: "pending_validation",
      errors: ["No valid CNAME", "CAA records block issuance"]});
    assert.deepEqual(calls.map((call) => call.method), ["GET", "POST"]);
    assert.deepEqual(calls[1].body, {hostname: entry.hostname,
      ssl: {method: "http", type: "dv", settings: {min_tls_version: "1.2"}}});
    assert.equal(calls[1].auth, "Bearer test-token");
    assert.ok(calls.every((call) => call.url.startsWith(
      `https://api.cloudflare.com/client/v4/zones/${zoneId}/`)));
  });

  it("uses the entry already there, also after a race", async () => {
    const there = provider([ok([entry])]);
    assert.equal((await there.client.ensure(entry.hostname)).id, entry.id);
    assert.equal(there.calls.length, 1);
    const raced = provider([ok([]),
      {status: 409, body: {success: false, errors: [{code: 1406}]}},
      ok([entry])]);
    assert.equal((await raced.client.ensure(entry.hostname)).id, entry.id);
  });

  it("treats a missing entry as gone", async () => {
    const missing = {status: 404, body: {success: false, errors: []}};
    assert.equal(await provider([missing]).client.read(entry.id), null);
    await provider([missing]).client.remove(entry.id);
  });

  it("tells an outage from a refusal, and never repeats the token",
    async () => {
      const kindOf = async (answer: {status: number; body: unknown} | Error) =>
        provider([answer]).client.read(entry.id).then(() => "none", (error) => {
          assert.ok(error instanceof CustomHostnameProviderError);
          assert.doesNotMatch(error.message, /test-token|secret detail/u);
          return error.kind;
        });
      const refusal = {success: false,
        errors: [{code: 1412, message: "secret detail"}]};
      assert.equal(await kindOf(new Error("socket secret detail")),
        "unavailable");
      assert.equal(await kindOf({status: 503, body: refusal}), "unavailable");
      assert.equal(await kindOf({status: 429, body: refusal}), "unavailable");
      assert.equal(await kindOf({status: 403, body: refusal}), "refused");
      assert.throws(() => cloudflareSaasProvider({zoneId: " ",
        apiToken: async () => "x"}), CustomHostnameProviderError);
    });
});
