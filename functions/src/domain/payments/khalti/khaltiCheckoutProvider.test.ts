import assert from "node:assert/strict";
import test from "node:test";
import {PaymentProviderError} from "../providerPort";
import type {KhaltiLookup} from "./khaltiClient";
import {khaltiPaymentPageUrl} from "./khaltiClient";
import {KhaltiCheckoutProvider} from "./khaltiCheckoutProvider";

const key = "test_secret_key_0123456789";
const pidx = "PidxForTheTestPayment01";
const receipt = "pp_0123456789abcdef0123456789abcdef";
const page = {returnUrl: "https://example.test/booking/e1?payment=pp_1",
  websiteUrl: "https://example.test/", title: "Sunrise run"};

function provider(lookups: Array<Partial<KhaltiLookup>> = []) {
  const calls: string[] = [];
  let index = 0;
  const lookup = async (secretKey: string, id: string):
    Promise<KhaltiLookup> => {
    calls.push(`lookup:${id}`);
    assert.equal(secretKey, key);
    const next = lookups[Math.min(index++, lookups.length - 1)] ?? {};
    return {pidx: id, status: "pending", totalAmountPaisa: 150000,
      transactionId: null, feePaisa: null, refunded: false, ...next};
  };
  const adapter = new KhaltiCheckoutProvider({mode: "test", receipt, page,
    client: {
      initiate: async (_secret, input) => {
        calls.push(`initiate:${input.purchaseOrderId}:${input.amountPaisa}:` +
          `${input.returnUrl}`);
        return {pidx, paymentUrl: khaltiPaymentPageUrl("test", pidx),
          expiresAtMillis: 1};
      },
      lookup,
      refundInFull: async (_secret, transactionId) => {
        calls.push(`refund:${transactionId}`);
      },
    }});
  return {adapter, calls};
}

test("a checkout is a Khalti pidx for this payment's receipt, in NPR",
  async () => {
    const {adapter, calls} = provider();
    const checkout = await adapter.createCheckout(key, {amount: 150000,
      currency: "NPR", receipt});
    assert.deepEqual(checkout, {id: pidx, amount: 150000, currency: "NPR",
      receipt, status: "created"});
    assert.deepEqual(calls, [`initiate:${receipt}:150000:${page.returnUrl}`]);
    assert.equal(khaltiPaymentPageUrl("test", pidx),
      `https://test-pay.khalti.com/?pidx=${pidx}`);
    for (const input of [{amount: 150000, currency: "INR", receipt},
      {amount: 150000, currency: "NPR", receipt: "pp_other"}]) {
      await assert.rejects(adapter.createCheckout(key, input),
        (error: unknown) => error instanceof PaymentProviderError &&
          error.disposition === "requestNotSent");
    }
    const recovering = new KhaltiCheckoutProvider({mode: "test", receipt,
      page: null, client: {} as never});
    await assert.rejects(recovering.createCheckout(key, {amount: 150000,
      currency: "NPR", receipt}), /input is invalid/u);
  });

test("only a lookup reports a payment, and pending means none yet",
  async () => {
    const {adapter} = provider([{status: "pending"}, {status: "initiated"}]);
    assert.deepEqual(await adapter.listCheckoutPayments(key, pidx), []);
    assert.deepEqual(await adapter.listCheckoutPayments(key, pidx), []);
    assert.equal(adapter.verifyReturn(), false);
    assert.equal(await adapter.findCheckoutByReceipt(), null);
    await assert.rejects(adapter.fetchPayment(), /looked up by pidx/u);
  });

test("a completed lookup is a captured payment with Khalti's fee",
  async () => {
    const {adapter} = provider([{status: "completed",
      transactionId: "TxnCompleted01", feePaisa: 4500}]);
    const [payment] = await adapter.listCheckoutPayments(key, pidx);
    assert.deepEqual(payment, {id: "TxnCompleted01", orderId: pidx,
      amount: 150000, currency: "NPR", status: "captured", captured: true,
      amountRefunded: 0, fee: 4500, tax: null});
    const checkout = await adapter.fetchCheckout(key, pidx);
    assert.equal(checkout.receipt, receipt);
  });

test("an expired or cancelled pidx is a final failure", async () => {
  for (const status of ["expired", "canceled"] as const) {
    const {adapter} = provider([{status}]);
    const [payment] = await adapter.listCheckoutPayments(key, pidx);
    assert.equal(payment.status, "failed");
    assert.equal(payment.captured, false);
    assert.equal(payment.orderId, pidx);
  }
});

test("a refund happens once and is read back from the pidx", async () => {
  const {adapter, calls} = provider([
    {status: "completed", transactionId: "TxnRefund01"},
    {status: "refunded", transactionId: "TxnRefund01", refunded: true},
  ]);
  const refund = await adapter.refundPayment(key, {paymentId: "TxnRefund01",
    checkoutId: pidx, amount: 150000, idempotencyKey: "refund_key_1"});
  assert.deepEqual(refund, {id: pidx, paymentId: "TxnRefund01",
    amount: 150000, currency: "NPR", status: "processed"});
  assert.deepEqual(calls, [`lookup:${pidx}`, "refund:TxnRefund01",
    `lookup:${pidx}`]);

  // An earlier refund whose answer was lost is not sent again.
  const replay = provider([{status: "refunded", transactionId: "TxnRefund01",
    refunded: true}]);
  await replay.adapter.refundPayment(key, {paymentId: "TxnRefund01",
    checkoutId: pidx, amount: 150000, idempotencyKey: "refund_key_1"});
  assert.equal(replay.calls.includes("refund:TxnRefund01"), false);

  // A refund for another transaction or amount is never sent.
  const mismatch = provider([{status: "completed",
    transactionId: "TxnOther01"}]);
  await assert.rejects(mismatch.adapter.refundPayment(key, {
    paymentId: "TxnRefund01", checkoutId: pidx, amount: 150000,
    idempotencyKey: "refund_key_1"}), /refund input is invalid/u);
  assert.deepEqual(mismatch.calls, [`lookup:${pidx}`]);
});

test("a payment refunded in part in Khalti's dashboard goes to review",
  async () => {
    const {adapter} = provider([{status: "partiallyRefunded",
      transactionId: "TxnPartial01"}]);
    const [payment] = await adapter.listCheckoutPayments(key, pidx);
    assert.equal(payment.captured, true);
    assert.ok(payment.amountRefunded > 0 &&
      payment.amountRefunded < payment.amount);
  });
