import assert from "node:assert/strict";
import test from "node:test";
import {KhaltiClient} from "./khaltiClient";

const key = "test_secret_key_0123456789abcdef";

function fakeFetch(status: number, body: unknown,
  calls: Array<{url: string; init: RequestInit}> = []): typeof fetch {
  return (async (url: string, init: RequestInit) => {
    calls.push({url, init});
    return new Response(JSON.stringify(body), {status});
  }) as unknown as typeof fetch;
}

test("a checkout starts on the organizer's key and returns Khalti's page",
  async () => {
    const calls: Array<{url: string; init: RequestInit}> = [];
    const client = new KhaltiClient("test", fakeFetch(200, {
      pidx: "bZQLD9wRVWo4CdESSfuSsB", expires_in: 1800,
      payment_url: "https://test-pay.khalti.com/?pidx=bZQLD9wRVWo4CdESSfuSsB",
      expires_at: "2026-12-18T19:03:36.000+05:45"}, calls));
    const checkout = await client.initiate(key, {amountPaisa: 150000,
      purchaseOrderId: "gp_123", purchaseOrderName: "Sunday trail run",
      returnUrl: "https://joinoutmore.com/pay/return",
      websiteUrl: "https://joinoutmore.com"});
    assert.equal(checkout.pidx, "bZQLD9wRVWo4CdESSfuSsB");
    assert.equal(calls[0].url,
      "https://dev.khalti.com/api/v2/epayment/initiate/");
    assert.equal((calls[0].init.headers as Record<string, string>)
      .Authorization, `Key ${key}`);
    assert.equal(JSON.parse(String(calls[0].init.body)).amount, 150000);
  });

test("a checkout below Khalti's minimum or off Khalti's page is refused",
  async () => {
    const calls: Array<{url: string; init: RequestInit}> = [];
    const input = {amountPaisa: 999, purchaseOrderId: "gp_1",
      purchaseOrderName: "x", returnUrl: "https://a.example/r",
      websiteUrl: "https://a.example"};
    await assert.rejects(new KhaltiClient("test", fakeFetch(200, {}, calls))
      .initiate(key, input), {disposition: "requestNotSent"});
    assert.equal(calls.length, 0);
    await assert.rejects(new KhaltiClient("live", fakeFetch(200, {
      pidx: "bZQLD9wRVWo4CdESSfuSsB", expires_at: "2026-12-18T19:03:36Z",
      payment_url: "https://evil.example/?pidx=1"})).initiate(key,
      {...input, amountPaisa: 1000}), {disposition: "outcomeUnknown"});
  });

test("only a lookup decides; expired and canceled are final", async () => {
  const pidx = "bZQLD9wRVWo4CdESSfuSsB";
  const done = await new KhaltiClient("test", fakeFetch(200, {pidx,
    status: "Completed", total_amount: 150000, transaction_id: "GFq9PFS7b2",
    fee: 4500, refunded: false})).lookup(key, pidx);
  assert.deepEqual(done, {pidx, status: "completed", totalAmountPaisa: 150000,
    transactionId: "GFq9PFS7b2", feePaisa: 4500, refunded: false});
  const expired = await new KhaltiClient("test", fakeFetch(400, {pidx,
    status: "Expired", total_amount: 150000, transaction_id: null,
    fee: 0, refunded: false})).lookup(key, pidx);
  assert.equal(expired.status, "expired");
  // A 400 that is not a final status, or an unreadable 200, is not an answer.
  await assert.rejects(new KhaltiClient("test", fakeFetch(400,
    {detail: "bad"})).lookup(key, pidx), {disposition: "rejected"});
  await assert.rejects(new KhaltiClient("test", fakeFetch(200,
    {pidx, status: "Mystery"})).lookup(key, pidx),
  {disposition: "outcomeUnknown"});
});

test("a key is checked without creating anything", async () => {
  const calls: Array<{url: string; init: RequestInit}> = [];
  assert.equal(await new KhaltiClient("live", fakeFetch(404,
    {detail: "Not found."}, calls)).acceptsKey(key), true);
  assert.ok(calls[0].url.endsWith("/epayment/lookup/"));
  assert.equal(await new KhaltiClient("live", fakeFetch(401,
    {detail: "Invalid token."})).acceptsKey(key), false);
  await assert.rejects(new KhaltiClient("live", fakeFetch(503, {}))
    .acceptsKey(key), {disposition: "outcomeUnknown"});
});

test("refunds are full only, by transaction id", async () => {
  const calls: Array<{url: string; init: RequestInit}> = [];
  await new KhaltiClient("live", fakeFetch(200, {}, calls))
    .refundInFull(key, "GFq9PFS7b2");
  assert.equal(calls[0].url,
    "https://khalti.com/api/merchant-transaction/GFq9PFS7b2/refund/");
  assert.equal(calls[0].init.body, undefined);
});
