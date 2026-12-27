import assert from "node:assert/strict";
import test from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import {createFormPaymentFixture} from "./formPaymentTestStore";
import {prepareFormPaymentRouting, formPaymentCollectionSetup,
  formPaymentExecutionFor} from "./formPaymentRoutingRuntime";
import {reserveFormPayment} from "./formPaymentSubmission";
import {formPaymentId} from "../../payments/formPayments/formPaymentIdentity";
import {projectFormPayment} from "./formPaymentProjection";
import {FormPaymentProcessor} from "./formPaymentProcessor";
import {KhaltiFormAuthority} from "../../payments/formPayments/khaltiFormAuthority";
import {KhaltiCheckoutProvider} from "../../payments/khalti/khaltiCheckoutProvider";
import type {KhaltiLookup} from "../../payments/khalti/khaltiClient";
import type {GetOrganizerFormPaymentCallableResponse} from
  "../../../platform/generated/getOrganizerFormPaymentCallableResponse";
import {contractValidator} from "../../../platform/testing/contractTestValidators";

const validateResponse =
  contractValidator<GetOrganizerFormPaymentCallableResponse>(
    "GetOrganizerFormPaymentCallableResponse");

const now = Timestamp.fromMillis(1000);
const connectionId = `kpc_${"c".repeat(32)}`;
const pidx = "KhaltiFormPidx000001";

type Stored = Awaited<ReturnType<typeof reserveFormPayment>>["payment"];
const stored = (h: {store: {records: Map<string, unknown>};
  paymentId: string}) =>
  h.store.records.get(`guestPayments/${h.paymentId}`) as Stored;

/** An NPR form fee whose organizer collects through one Khalti account. */
function fixture() {
  const h = createFormPaymentFixture();
  const paymentId = formPaymentId(h.data.draftId);
  Object.assign(h.version.definition.payment!, {connectionId: null,
    currency: "NPR"});
  h.store.records.delete("organizerPaymentConnections/connection");
  h.store.records.set("paymentRoutingPolicies/app", {
    scope: "app", organizerId: null, revision: 1, updatedAt: now,
    formFee: {route: "nepalDirect", mode: "test", currency: "NPR",
      merchantCountry: "NP"}, eventAdmission: null,
  });
  h.store.records.set(`organizerPaymentConnections/${connectionId}`, {
    organizerId: "org", provider: "khalti",
    connection: "apiKeys", mode: "test", status: "ready",
    accountId: null, publicToken: null,
    secretVersionResource:
      "projects/catch-test/secrets/ORGANIZER_KHALTI_KEYS/versions/1",
    tokenExpiresAt: null, webhookId: null, webhookUrl: null,
    webhookVerifiedAt: null, connectedByUid: "host", revision: 1,
    refreshLeaseUntil: null, createdAt: now, updatedAt: now,
    disconnectedAt: null, lastErrorCode: null,
  });
  const deps: NonNullable<Parameters<typeof prepareFormPaymentRouting>[1]> = {
    oauth: async () => {
      throw new Error("Razorpay OAuth must not be loaded");
    },
    platformVersion: () => {
      throw new Error("The platform profile must not be loaded");
    },
    platform: async () => {
      throw new Error("The platform profile must not be loaded");
    },
    verifyDestination: async () => {
      throw new Error("No Razorpay destination applies");
    },
  };
  const reserve = async () => {
    const prepared = await prepareFormPaymentRouting({db: h.db, paymentId,
      organizerId: "org", connectionId: null, amountPaise: 10000}, deps);
    return reserveFormPayment({db: h.db, request: h.request, data: h.data,
      now, routing: prepared.snapshot, authority: prepared.runtime.authority});
  };
  let lookup: Partial<KhaltiLookup> = {status: "pending"};
  const processor = (receipt: string) => {
    const payment = h.store.records.get(`guestPayments/${paymentId}`) as {
      routing: ConstructorParameters<typeof KhaltiFormAuthority>[1]};
    const authority = new KhaltiFormAuthority(h.db, payment.routing, {
      vault: () => ({access: async () =>
        ({secretKey: "test_secret_key_0123456789"})}) as never});
    return new FormPaymentProcessor({db: h.db, authority, now: () => 2000,
      boundPaymentId: paymentId, expectedRouting: payment.routing,
      provider: new KhaltiCheckoutProvider({mode: "test", receipt,
        page: {returnUrl: "https://example.test/f/form/",
          websiteUrl: "https://example.test/", title: "Application fee"},
        client: {
          initiate: async () => ({pidx, paymentUrl:
            `https://test-pay.khalti.com/?pidx=${pidx}`, expiresAtMillis: 1}),
          lookup: async (_key, id) => ({pidx: id, status: "pending",
            totalAmountPaisa: 10000, transactionId: null, feePaisa: null,
            refunded: false, ...lookup}),
          refundInFull: async () => undefined,
        }})});
  };
  type ProjectInput = Parameters<typeof projectFormPayment>[0];
  const project = (payment: ProjectInput["payment"]) => projectFormPayment({
    db: h.db, paymentId, payment, respondentUid: "person", now: 1000});
  return {...h, paymentId, deps, reserve, processor, project,
    setLookup: (next: Partial<KhaltiLookup>) => {
      lookup = next;
    }};
}

test("Host setup reports the Nepal route, its currency and Khalti readiness",
  async () => {
    const h = fixture();
    assert.deepEqual(await formPaymentCollectionSetup({db: h.db,
      organizerId: "org"}, h.deps),
    {route: "nepalDirect", mode: "test", currency: "NPR", ready: true});
    h.store.records.delete(`organizerPaymentConnections/${connectionId}`);
    assert.deepEqual(await formPaymentCollectionSetup({db: h.db,
      organizerId: "org"}, h.deps),
    {route: "nepalDirect", mode: "test", currency: "NPR", ready: false});
  });

test("a form fee paid on Khalti's page is bound to the Khalti account and " +
  "submits once a lookup says it completed", async () => {
  const h = fixture();
  const {payment} = await h.reserve();
  assert.equal(payment.connectionId, connectionId);
  assert.equal(payment.accountId, connectionId);
  assert.equal(payment.currency, "NPR");

  // The saved route rebuilds a Khalti execution without Razorpay config.
  const execution = await formPaymentExecutionFor({db: h.db,
    paymentId: h.paymentId, payment}, h.deps);
  assert.ok(execution.authority instanceof KhaltiFormAuthority);

  await h.processor(payment.receipt).ensureOrder(h.paymentId);
  const ready = stored(h);
  assert.equal(ready.status, "checkoutReady");
  assert.equal(ready.providerOrderId, pidx);
  const output = await h.project(ready);
  assert.equal(output.checkout, null);
  assert.deepEqual(output.nextAction, {type: "redirect",
    url: `https://test-pay.khalti.com/?pidx=${pidx}`});
  assert.ok(validateResponse(output));

  // Coming back from Khalti is no evidence: a pending lookup submits nothing.
  await h.processor(payment.receipt).reconcile(h.paymentId);
  assert.equal((stored(h)).responseId, null);

  h.setLookup({status: "completed", transactionId: "KhaltiTxn0003",
    feePaisa: 300});
  await h.processor(payment.receipt).reconcile(h.paymentId);
  const paid = stored(h);
  assert.equal(paid.providerPaymentId, "KhaltiTxn0003");
  // The lookup captures and submits the frozen response.
  assert.equal(paid.status, "submitted");
  assert.ok(paid.responseId);
});

test("a Khalti fee cannot reserve once its account is no longer ready, " +
  "and a cancelled page is not payable", async () => {
  const h = fixture();
  const path = `organizerPaymentConnections/${connectionId}`;
  const connection = h.store.records.get(path)!;
  const {payment} = await h.reserve();
  await h.processor(payment.receipt).ensureOrder(h.paymentId);
  h.setLookup({status: "canceled"});
  await h.processor(payment.receipt).reconcile(h.paymentId);
  const failed = stored(h);
  assert.equal(failed.status, "failed");
  assert.equal((await h.project(failed)).nextAction, undefined);

  const other = fixture();
  other.store.records.set(path, {...connection, status: "needsAttention",
    lastErrorCode: "keyRejected"});
  await assert.rejects(other.reserve(), /not ready/u);
});
