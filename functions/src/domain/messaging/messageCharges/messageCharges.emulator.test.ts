import {seedDoc} from
  "../../../platform/testing/storedRecord";
import assert from "node:assert/strict";
import {randomUUID} from "node:crypto";
import test from "node:test";
import {deleteApp, initializeApp} from "firebase-admin/app";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import type {OrganizerBillDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {getEmulatorFirestore} from "../../../platform/testing/emulatorFirestore";
import {platformTermsDocument} from
  "../../payments/commercialTerms/testFixture";
import {dayMillis} from "../../payments/money/hostTrial";
import {
  messageChargeId,
  organizerMessageChargesCollection,
  type Charge,
} from "../../payments/money/messageCharges";
import {monthLedgerRows} from
  "../../payments/money/moneyLedgerExport";
import {generateCycleBills} from
  "../../payments/money/organizerCycleBills";
import {getOrganizerMessageChargesHandler} from
  "../../payments/money/organizerMessageCharges";
import {listMonthCosts} from "../../payments/money/platformCosts";
import {CATCH_RECEIPTS} from "../catchMessaging/whatsappEndpointStops";
import {processCatchWhatsappReceipt} from
  "../catchMessaging/whatsappReceiptConsumer";
import {parseCatchWhatsappWebhook, WEBHOOK_RETENTION_MILLIS} from
  "../catchMessaging/whatsappWebhookProtocol";
import {guestPaymentReceiptInput} from "../guestReceipts/guestPaymentInput";
import {recordGuestReceipts} from "../guestReceipts/recordGuestReceipts";
import type {BridgeConfig} from "../transactional/config";
import {messages} from "../transactional/model";
import {TransactionalMessageWorker} from "../transactional/worker";
import {settleWaitingCharges} from "./chargeAcceptedSends";

const ist = (5 * 60 + 30) * 60 * 1000;
const cycle = 30 * dayMillis;
const phone = "+919000000001";
const off = {email: false, whatsapp: false};

/**
 * Real sends, webhooks and bills against the Firestore emulator: whichever
 * of the send and its delivery report is saved second prices the message,
 * and the first bill charges for the messages of the free trial.
 */
test("message charges in the Firestore emulator: both orders, then a bill",
  {skip: !process.env.FIRESTORE_EMULATOR_HOST}, async () => {
    const run = randomUUID().slice(0, 8);
    const app = initializeApp({projectId: "demo-catch-rules"},
      `message-charges-${run}`);
    const db = getEmulatorFirestore(app);
    const organizerId = `${run}-org`;
    const eventId = `${run}-event`;
    const scope = {wabaId: "100",
      phoneNumberId: String(parseInt(run, 16))};
    const config: BridgeConfig = {catchWhatsapp: scope, lanes: {
      guestPaymentReceipt: {email: false, whatsapp: true},
      hostMembershipRenewalReminder: off, paymentRequest: off,
      eventRunUpdate: off}};
    // First event 10 Oct 2026, 12:00 IST; the free trial runs 30 days.
    const firstEvent = Date.UTC(2026, 9, 10, 12) - ist;
    const trialEnd = firstEvent + 30 * dayMillis;
    const refs: FirebaseFirestore.DocumentReference[] = [];
    const put = async (path: string, data: Record<string, unknown>) => {
      refs.push(db.doc(path));
      await seedDoc(db.doc(path), data);
    };

    /** One receipt message; the report comes after, before or is missed. */
    const message = async (name: string, atMillis: number,
      report: "after" | "before" | "missed") => {
      const paymentId = `${run}-${name}`;
      const wamid = `wamid.${paymentId}`;
      const payment = {purpose: "publicEvent", organizerId, eventId,
        recipientUid: `${run}-guest`, amountPaise: 100, currency: "NPR",
        refundedAmountPaise: 0, capturedAt: Timestamp.fromMillis(atMillis),
        eventName: "River Walk Social", displayName: "Asha Rao",
        phoneE164: phone, status: "admitted"};
      await put(`guestPayments/${paymentId}`, payment);
      const [receiptId] = await recordGuestReceipts(db, {paymentId,
        before: null, after: guestPaymentReceiptInput(paymentId, payment),
        eventTimeMillis: atMillis, now: atMillis, config});
      refs.push(db.doc(`guestReceipts/${receiptId}`));
      const queued = (await db.collection(messages)
        .where("intent.context.subjectId", "==", receiptId).get()).docs;
      assert.equal(queued.length, 1);
      refs.push(queued[0].ref);
      const worker = new TransactionalMessageWorker(db, {
        config: () => config,
        channels: {email: async () => null,
          whatsapp: async () => async () => wamid},
        account: async () => ({uid: `${run}-guest`, email: null,
          phoneE164: phone, displayName: "Asha Rao", disabled: false}),
        now: () => atMillis});
      const statuses = ["delivered", "read"].map((status, index) => ({
        id: wamid, status, recipient_id: phone.slice(1),
        timestamp: String(Math.ceil(atMillis / 1000) + index),
        pricing: {billable: true, category: "utility", type: "regular"}}));
      const events = parseCatchWhatsappWebhook(Buffer.from(JSON.stringify({
        object: "whatsapp_business_account", entry: [{id: scope.wabaId,
          changes: [{field: "messages", value: {
            messaging_product: "whatsapp",
            metadata: {phone_number_id: scope.phoneNumberId}, statuses}}]}],
      })), scope);
      const deliver = async () => {
        for (const event of events) {
          await put(`${CATCH_RECEIPTS}/${event.eventId}`, {...event,
            receivedAtMillis: atMillis, expiresAt: Timestamp.fromMillis(
              atMillis + WEBHOOK_RETENTION_MILLIS)});
        }
        // Delivered and read at once, each twice.
        if (report !== "missed") {
          await Promise.all([...events, ...events].map((event) =>
            processCatchWhatsappReceipt(db, event.eventId, scope, atMillis)));
        }
      };
      const chargeRef = db.collection(organizerMessageChargesCollection)
        .doc(messageChargeId(scope.phoneNumberId, wamid));
      refs.push(chargeRef);
      if (report === "before") await deliver();
      assert.equal((await worker.process(queued[0].id)).reason,
        "providerAccepted");
      if (report !== "before") await deliver();
      return async () => (await chargeRef.get()).data() as Charge;
    };

    try {
      // Shared with other emulator tests, so it is written, never deleted.
      await seedDoc(db.doc("commercialTerms/platform"), platformTermsDocument());
      await put(`organizers/${organizerId}`, {name: "Lantern Walks",
        ownerUserId: `${run}-owner`});
      await put(`events/${eventId}`, {name: "River Walk Social",
        organizerId});
      await put(`organizerGrowthFacts/${organizerId}`, {organizerId,
        milestones: {firstEventAt: Timestamp.fromMillis(firstEvent),
          firstPaidBookingAt: null}});
      const inTrial = await message("trial", firstEvent + dayMillis, "after");
      const early = await message("early", trialEnd + dayMillis, "before");
      const missed = await message("missed", trialEnd + 2 * dayMillis,
        "missed");
      for (const read of [inTrial, early]) {
        assert.deepEqual([(await read()).outcome, (await read()).amountMicros,
          (await read()).eventId], ["priced", 115_000, eventId]);
      }
      assert.equal((await missed()).outcome, "waiting");
      await settleWaitingCharges(db, trialEnd + 3 * dayMillis);
      assert.equal((await missed()).outcome, "priced");

      // A sale after the trial: 5% of 1,000 rupees is 50 rupees. Three
      // messages at 11.5 paise are 34.5, billed as 34.
      await put(`guestPayments/${run}-sale`, {purpose: "publicEvent",
        organizerId, eventId, amountPaise: 100_000, refundedAmountPaise: 0,
        capturedAt: Timestamp.fromMillis(trialEnd + dayMillis),
        routing: {selection: {route: "razorpayOAuth"}}});
      refs.push(db.doc(`organizerBillingCycles/${organizerId}`),
        db.doc(`organizerBills/${organizerId}_c2026-11-09`));
      const billsAt = {db: () => db, now: () => trialEnd + cycle + 1};
      await generateCycleBills(billsAt, null);
      await generateCycleBills(billsAt, null);
      const bill = (await db.doc(`organizerBills/${organizerId}_c2026-11-09`)
        .get()).data() as OrganizerBillDocument;
      assert.deepEqual([bill.commission.amountMinor, bill.messages?.count,
        bill.messages?.amountMinor, bill.totalMinor], [5_000, 3, 34, 5_034]);

      const seen = await getOrganizerMessageChargesHandler({
        data: {organizerId, period: "last"},
        auth: {uid: `${run}-owner`, token: {}},
      } as unknown as CallableRequest<unknown>, {db: () => db,
        now: () => trialEnd + cycle + 2,
        checkRateLimit: async () => undefined});
      assert.deepEqual([seen.billing, seen.count, seen.amountMinor,
        seen.byEvent[0].name], ["billed", 3, 34, "River Walk Social"]);
      // Other runs share the month, so only a floor is certain.
      const costs = await listMonthCosts(db, "2026-10");
      assert.ok((costs.whatsapp.recordedCount ?? 0) >= 1);
      assert.ok((await monthLedgerRows(db, "2026-10")).some((row) =>
        row.reference === "2026-10_whatsapp" && row.status === "recorded"));
    } finally {
      await Promise.all(refs.map((ref) => ref.delete()));
      await deleteApp(app);
    }
  });
