import assert from "node:assert/strict";
import test from "node:test";
import {PaymentProviderError} from "../providerPort";
import {StripeCheckoutClient, type StripeFields, type StripeObject} from
  "./stripeCheckoutClient";
import {STRIPE_MIN_SESSION_MILLIS, StripeCheckoutProvider,
  type StripeChargeTerms} from "./stripeCheckoutProvider";

const now = 1_800_000_000_000;
const receipt = "pp_moonlit_1";
const terms: StripeChargeTerms = {kind: "destination",
  accountId: "acct_1Lantern", paymentAmountMinor: 2500,
  applicationFeeMinor: 125, currency: "USD"};

interface Call {
  method: "GET" | "POST"; path: string; account: string | null;
  fields?: StripeFields; key?: string;
}

function harness(answers: Array<StripeObject | Error>,
  overrides: Partial<StripeChargeTerms> = {}) {
  const calls: Call[] = [];
  const next = () => {
    const answer = answers.shift();
    if (!answer) throw new Error("No answer left.");
    if (answer instanceof Error) throw answer;
    return answer;
  };
  const provider = new StripeCheckoutProvider({keyHandle: "stripe_platform",
    secretKey: "sk_test_abc123", mode: "test", receipt,
    terms: {...terms, ...overrides},
    page: {successUrl: "https://example.test/paid?s={CHECKOUT_SESSION_ID}",
      cancelUrl: "https://example.test/event", title: "Moonlit Run Club",
      expiresAtMillis: now + 15 * 60_000},
    now: () => now,
    client: {
      get: async (path, account) => {
        calls.push({method: "GET", path, account});
        return next();
      },
      post: async (path, fields, key, account) => {
        calls.push({method: "POST", path, account, fields, key});
        return next();
      },
    }});
  return {provider, calls};
}

const session = (patch: StripeObject = {}): StripeObject => ({id: "cs_test_a1",
  client_reference_id: receipt, amount_total: 2500, currency: "usd",
  status: "open", payment_status: "unpaid",
  url: "https://checkout.stripe.com/c/pay/cs_test_a1#fragment",
  payment_intent: null, ...patch});
const intent = (patch: StripeObject = {}): StripeObject => ({id: "pi_1",
  amount: 2500, currency: "usd", status: "succeeded",
  latest_charge: {amount_refunded: 0,
    balance_transaction: {fee: 103, currency: "usd"}}, ...patch});
const field = (call: Call, name: string) =>
  call.fields?.find(([key]) => key === name)?.[1];

test("the provider refuses setup that could charge the wrong amount", () => {
  const build = (patch: Partial<StripeChargeTerms>, secretKey =
  "sk_test_abc123") => () => new StripeCheckoutProvider({
    keyHandle: "h", secretKey, mode: "test", receipt, page: null,
    terms: {...terms, ...patch}});
  assert.throws(build({}, "sk_live_abc123"));
  assert.throws(build({accountId: "acc_1"}));
  assert.throws(build({applicationFeeMinor: 2500}));
  assert.throws(build({paymentAmountMinor: 10}));
  assert.throws(build({currency: "usd"}));
  assert.doesNotThrow(build({}));
});

test("a destination checkout takes the fee at source, once, and lasts at " +
  "least Stripe's minimum", async () => {
  const {provider, calls} = harness([session()]);
  const checkout = await provider.createCheckout("stripe_platform",
    {amount: 2500, currency: "USD", receipt});
  assert.deepEqual(checkout, {id: "cs_test_a1", amount: 2500,
    currency: "USD", receipt, status: "created",
    pageUrl: "https://checkout.stripe.com/c/pay/cs_test_a1#fragment"});
  const [call] = calls;
  assert.equal(call.key, `checkout_${receipt}`);
  assert.equal(call.account, null);
  assert.equal(field(call, "payment_intent_data[application_fee_amount]"),
    "125");
  assert.equal(field(call, "payment_intent_data[transfer_data][destination]"),
    "acct_1Lantern");
  assert.equal(field(call, "line_items[0][price_data][currency]"), "usd");
  // The 15-minute hold is shorter than Stripe allows a session to be.
  assert.ok(Number(field(call, "expires_at")) * 1000 >
    now + STRIPE_MIN_SESSION_MILLIS);
});

test("a direct checkout runs on the organizer's account", async () => {
  const {provider, calls} = harness([session()], {kind: "direct"});
  await provider.createCheckout("stripe_platform",
    {amount: 2500, currency: "USD", receipt});
  assert.equal(calls[0].account, "acct_1Lantern");
  assert.equal(field(calls[0],
    "payment_intent_data[transfer_data][destination]"), undefined);
});

test("a checkout for another amount, currency or credential is never sent",
  async () => {
    const {provider, calls} = harness([]);
    for (const [handle, input] of [
      ["stripe_platform", {amount: 2400, currency: "USD", receipt}],
      ["stripe_platform", {amount: 2500, currency: "EUR", receipt}],
      ["other", {amount: 2500, currency: "USD", receipt}],
    ] as const) {
      await assert.rejects(provider.createCheckout(handle, input),
        (error: PaymentProviderError) =>
          error.disposition === "requestNotSent");
    }
    assert.equal(calls.length, 0);
  });

test("a session whose answer was lost is found by its receipt", async () => {
  const other = session({id: "cs_test_other", client_reference_id: "pp_x"});
  const {provider, calls} = harness([
    {data: [other], has_more: true},
    {data: [session()], has_more: false},
  ]);
  assert.equal((await provider.findCheckoutByReceipt("stripe_platform",
    receipt))?.id, "cs_test_a1");
  assert.match(calls[1].path, /starting_after=cs_test_other/u);
  const empty = harness([{data: [], has_more: false}]);
  assert.equal(await empty.provider.findCheckoutByReceipt("stripe_platform",
    receipt), null);
});

test("payments are read from the session's PaymentIntent", async () => {
  const open = harness([session()]);
  assert.deepEqual(await open.provider.listCheckoutPayments(
    "stripe_platform", "cs_test_a1"), []);

  const paid = harness([session({payment_status: "paid",
    status: "complete", payment_intent: intent()})]);
  assert.deepEqual(await paid.provider.listCheckoutPayments(
    "stripe_platform", "cs_test_a1"), [{id: "pi_1", orderId: "cs_test_a1",
    amount: 2500, currency: "USD", status: "captured", captured: true,
    amountRefunded: 0, fee: 103, tax: null}]);

  const refunded = harness([session({payment_intent: intent({
    latest_charge: {amount_refunded: 2500,
      balance_transaction: {fee: 90, currency: "eur"}}})})]);
  const [payment] = await refunded.provider.listCheckoutPayments(
    "stripe_platform", "cs_test_a1");
  assert.deepEqual([payment.status, payment.amountRefunded, payment.fee],
    ["refunded", 2500, null]);

  const expired = harness([session({status: "expired"})]);
  assert.equal((await expired.provider.listCheckoutPayments(
    "stripe_platform", "cs_test_a1"))[0].status, "failed");

  const wrong = harness([session({payment_intent: intent({amount: 99})})]);
  await assert.rejects(wrong.provider.listCheckoutPayments("stripe_platform",
    "cs_test_a1"), (error: PaymentProviderError) =>
    error.disposition === "outcomeUnknown");
});

test("a refund is full, under its frozen key, and takes the transfer back",
  async () => {
    const answer = {id: "re_1", payment_intent: "pi_1", amount: 2500,
      currency: "usd", status: "pending"};
    const {provider, calls} = harness([answer,
      {...answer, status: "succeeded"}]);
    const refund = await provider.refundPayment("stripe_platform", {
      paymentId: "pi_1", checkoutId: "cs_test_a1", amount: 2500,
      idempotencyKey: "public_refund_pp_moonlit_1"});
    assert.equal(refund.status, "pending");
    assert.equal(calls[0].key, "public_refund_pp_moonlit_1");
    assert.equal(field(calls[0], "reverse_transfer"), "true");
    assert.equal(field(calls[0], "refund_application_fee"), "true");
    assert.equal((await provider.fetchRefund("stripe_platform", "re_1"))
      .status, "processed");
    await assert.rejects(provider.refundPayment("stripe_platform", {
      paymentId: "pi_1", checkoutId: "cs_test_a1", amount: 1000,
      idempotencyKey: "public_refund_pp_moonlit_1"}));
  });

test("the client says when Stripe may have acted", async () => {
  const seen: RequestInit[] = [];
  const reply = (status: number, body: unknown) =>
    async (_url: unknown, init?: RequestInit) => {
      seen.push(init!);
      return new Response(JSON.stringify(body), {status});
    };
  const call = (fetchImpl: typeof fetch) => new StripeCheckoutClient(
    "sk_test_abc123", fetchImpl).post("/v1/refunds", [["amount", "1"]],
    "key_0000000001", "acct_1Lantern");
  const disposition = (fetchImpl: typeof fetch) => call(fetchImpl).then(
    () => "ok", (error: PaymentProviderError) => error.disposition);
  assert.equal(await disposition(reply(200, {id: "re_1"}) as typeof fetch),
    "ok");
  const headers = seen[0].headers as Record<string, string>;
  assert.equal(headers["Idempotency-Key"], "key_0000000001");
  assert.equal(headers["Stripe-Account"], "acct_1Lantern");
  assert.equal(await disposition(reply(400, {error: {message: "No"}}) as
    typeof fetch), "rejected");
  assert.equal(await disposition(reply(500, {}) as typeof fetch),
    "outcomeUnknown");
  assert.equal(await disposition(reply(409, {}) as typeof fetch),
    "outcomeUnknown");
  assert.equal(await disposition((async () => {
    throw new Error("socket");
  }) as typeof fetch), "outcomeUnknown");
});
