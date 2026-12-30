import assert from "node:assert/strict";
import {createHmac} from "node:crypto";
import test from "node:test";
import {Timestamp, type Firestore} from "firebase-admin/firestore";
import type {CatchTemplateName} from "../catchMessaging/catchTemplates";
import {CATCH_TEMPLATES} from "../catchMessaging/catchTemplates";
import type {EmailSubmission, TransactionalEmail} from
  "../../../platform/email/emailProvider";
import {FakeFirestore} from "../../../platform/operations/testFirestore";
import {eventOfferId} from "../../forms/organizerEventOffers/eventOfferDomain";
import {organizerContactChannelStateId} from
  "../../audience/contactChannelState";
import {hashEndpoint} from "../../../platform/delivery/endpointHash";
import {BRAND} from "../../../platform/generated/brand";
import {whatsappStopId} from "../../../platform/contact/organizerWhatsappStops";
import {ingestMetaWhatsappWebhook} from "../organizerWhatsappWebhook";
import type {BridgeConfig} from "../transactional/config";
import {prepareTransactionalMessages} from "../transactional/enqueue";
import {messages, parseMessage} from "../transactional/model";
import {TransactionalMessageWorker} from "../transactional/worker";
import {howToPay, parsePaymentRequestSubject, paymentRequestSubject} from
  "./paymentRequestMessage";
import {seededRecord, seededRecords} from
  "../../../platform/testing/storedRecord";

const at = Date.UTC(2026, 11, 22, 5, 0, 0);
const hour = 3_600_000;
const ids = {organizerId: "organizer-1", eventId: "event-1",
  contactId: "contact-1"};
const offerId = eventOfferId(ids);
const phone = "+919800000001";
const link = "https://pay.example.com/lantern-walks";
const subjectId = paymentRequestSubject({offerId, generation: 2});

type Row = Record<string, unknown>;
const snapshot = (patch: Row = {}): Row => ({eventPaymentRevision: 1,
  eventPaymentHash: "a".repeat(64), expectedAmountMinor: 50_000,
  currency: "INR", reusablePaymentPageUrl: link, paymentInstructions: null,
  messageTemplate: null, expiresAtMillis: at + 24 * hour,
  collectionMode: "reusablePage", collectionMethod: "paymentLink",
  personalPaymentLink: null, ...patch});
const instructions = snapshot({collectionMode: "manualInstructions",
  collectionMethod: "localTransfer", reusablePaymentPageUrl: null,
  paymentInstructions: "Transfer to Lantern Walks\nQuote your name"});
const manual = (status: string): Row => ({status,
  evidenceReference: status === "none" ? null : "412345678901",
  evidenceRecordedAtMillis: status === "none" ? null : at - hour,
  reviewedByUid: null, reviewedAtMillis: null, reviewNote: null,
  bankReceiptChecked: false, attestedAmountMinor: null,
  attestedCurrency: null, attestedEventPaymentRevision: null,
  attestedEventPaymentHash: null});
const offer = (patch: Row = {}): Row => ({...ids, offerId,
  applicationId: "response-1", sourceKind: "formResponse",
  status: "offered", generation: 2, revision: 3,
  expiresAtMillis: at + 24 * hour, organizerPaymentLink: null,
  paymentSnapshot: snapshot(), offeredAtMillis: at - hour,
  manualPayment: manual("none"), createdAtMillis: at - 2 * hour,
  updatedAtMillis: at - hour, ...patch});

function harness(patches: Record<string, Row> = {}) {
  const db = new FakeFirestore();
  const rows: Record<string, Row> = seededRecords({
    [`organizerEventOffers/${offerId}`]: offer(),
    [`events/${ids.eventId}`]: {organizerId: ids.organizerId,
      name: "Lantern Evening", status: "active",
      eventTimezone: "Asia/Kolkata",
      startTime: Timestamp.fromMillis(at + 48 * hour)},
    [`organizerContacts/${ids.contactId}`]: {organizerId: ids.organizerId,
      displayName: "Asha Rao", linkedUid: null, phoneE164: phone,
      email: "asha@example.com", identityState: "unlinked",
      whatsappStatus: "unknown"},
    [`organizers/${ids.organizerId}`]: {name: "Lantern Walks"},
    "billingNoticeSettings/platform": {schemaVersion: 1,
      email: {provider: "resend", accountId: "acct-1",
        from: "requests@example.com",
        credentialVersion: "projects/p/secrets/email/versions/1"},
      updatedAtMillis: 5},
  });
  for (const [path, patch] of Object.entries(patches)) {
    rows[path] = seededRecord(path, {...rows[path], ...patch});
  }
  for (const [path, row] of Object.entries(rows)) db.write(path, row);
  const emails: TransactionalEmail[] = [];
  const whatsapps: Array<{to: string; template: CatchTemplateName;
    variables: Record<string, string>}> = [];
  const config: BridgeConfig = {
    lanes: {guestPaymentReceipt: {email: false, whatsapp: false},
      hostMembershipRenewalReminder: {email: false, whatsapp: false},
      paymentRequest: {email: true, whatsapp: true},
      eventRunUpdate: {email: false, whatsapp: false}},
    catchWhatsapp: {wabaId: "100", phoneNumberId: "200"},
  };
  const worker = new TransactionalMessageWorker(db as unknown as Firestore, {
    config: () => config, now: () => at, account: async () => null,
    channels: {
      email: async () => async (message) => {
        emails.push(message);
        return {kind: "accepted", providerMessageId: "email-1"} as
          EmailSubmission;
      },
      whatsapp: async () => async (to, template, variables) => {
        whatsapps.push({to, template, variables});
        return "wamid-1";
      },
    }});
  /** Queues both lanes and sends them; the reasons each lane ended on. */
  const send = async (subject = subjectId) => {
    const firestore = db as unknown as Firestore;
    await firestore.runTransaction(async (tx) => {
      const prepared = await prepareTransactionalMessages(firestore, tx, {
        context: {mode: "live", messageType: "paymentRequest",
          subjectId: subject, uid: null},
        lanes: ["email", "whatsapp"], createdAt: at, now: at});
      prepared.commit();
    });
    const queued = db.entries()
      .filter(([path]) => path.startsWith(messages + "/"))
      .map(([, value]) => parseMessage(value).messageId);
    const reasons = new Set<string | null>();
    for (const id of queued) reasons.add((await worker.process(id)).reason);
    return [...reasons];
  };
  return {db, send, emails, whatsapps};
}

test("a subject names one offer generation", () => {
  assert.equal(subjectId, `${offerId}:2`);
  assert.deepEqual(parsePaymentRequestSubject(subjectId),
    {offerId, generation: 2});
  for (const bad of ["offer-1", "offer-1:0", "offer-1:2:3", ":2"]) {
    assert.equal(parsePaymentRequestSubject(bad), null);
  }
});

test("a payment link goes out by email and WhatsApp for the organizer",
  async () => {
    const {send, emails, whatsapps} = harness();
    assert.deepEqual(await send(), ["providerAccepted"]);
    assert.equal(emails.length, 1);
    assert.equal(emails[0].subject, "Pay for your spot at Lantern Evening");
    assert.match(emails[0].text, /^Hi Asha,/u);
    assert.match(emails[0].text, /Amount: ₹500/u);
    assert.equal(emails[0].text.split("\n")
      .find((line) => line.startsWith("Pay here: ")), `Pay here: ${link}`);
    assert.match(emails[0].text, /You pay Lantern Walks directly/u);
    assert.match(emails[0].text, /on behalf of Lantern Walks/u);
    assert.equal(whatsapps[0].to, phone);
    assert.equal(whatsapps[0].template, "event_payment_request");
    const template = CATCH_TEMPLATES.event_payment_request;
    assert.deepEqual(Object.keys(whatsapps[0].variables),
      template.snapshot.variableNames);
    assert.equal(template.text(whatsapps[0].variables),
      "Hi Asha, Lantern Walks is offering you a spot at Lantern " +
      "Evening. To take it, pay them ₹500 by " +
      `${whatsapps[0].variables.pay_by}: ${link}. ${BRAND.name} sends this ` +
      "request on their behalf.");
  });

test("written instructions go by email only", async () => {
  const {send, emails, whatsapps} = harness({
    [`organizerEventOffers/${offerId}`]: {paymentSnapshot: instructions}});
  await send();
  assert.match(emails[0].text,
    /How to pay:\nTransfer to Lantern Walks\nQuote your name/u);
  assert.equal(whatsapps.length, 0);
});

test("a guest who stopped this organizer's WhatsApp still gets the email",
  async () => {
    const contact = `organizerContacts/${ids.contactId}`;
    const channel = "organizerContactChannelStates/" +
      organizerContactChannelStateId(ids.organizerId, ids.contactId);
    const stop = "organizerWhatsappEndpointStops/" +
      whatsappStopId(ids.organizerId, hashEndpoint(phone));
    for (const patches of [{[contact]: {whatsappStatus: "optedOut"}},
      {[channel]: {suppressionStatus: "adminSuppressed"}},
      {[stop]: {organizerId: ids.organizerId}}]) {
      const {send, emails, whatsapps} = harness(patches);
      await send();
      assert.equal(emails.length, 1);
      assert.equal(whatsapps.length, 0);
    }
  });

test("a stop from a number nobody had yet holds once it is a guest's",
  async () => {
    const contact = `organizerContacts/${ids.contactId}`;
    const stopThenOffer = async (words: string) => {
      const {db, send, emails, whatsapps} = harness({
        [contact]: {phoneE164: null},
        "organizerSenderConnections/sender-1": {provider: "metaCloudApi",
          phoneNumberId: "123456", wabaId: "700123", channel: "whatsapp",
          status: "active", organizerId: ids.organizerId}});
      const firestore = db as unknown as Firestore;
      const rawBody = Buffer.from(JSON.stringify({entry: [{id: "700123",
        changes: [{value: {metadata: {phone_number_id: "123456"},
          messages: [{id: "wamid.in.1", from: phone.slice(1), type: "text",
            timestamp: String((at - hour) / 1000), text: {body: words}}],
        }}]}]}));
      await ingestMetaWhatsappWebhook({db: firestore, rawBody, appSecret: "s",
        signatureHeader: "sha256=" + createHmac("sha256", "s")
          .update(rawBody).digest("hex"), now: Timestamp.fromMillis(at)});
      db.write(contact, {...db.read(contact), phoneE164: phone});
      await send();
      return {emails: emails.length, whatsapps: whatsapps.length};
    };
    assert.deepEqual(await stopThenOffer("Is parking free?"),
      {emails: 1, whatsapps: 1});
    assert.deepEqual(await stopThenOffer("Stop"), {emails: 1, whatsapps: 0});
  });

test("nothing goes out once the offer, event or guest has moved on",
  async () => {
    const offerPath = `organizerEventOffers/${offerId}`;
    const eventPath = `events/${ids.eventId}`;
    const contactPath = `organizerContacts/${ids.contactId}`;
    const cases: Array<[string, Record<string, Row>]> = [
      ["offerClosed", {[offerPath]: {status: "withdrawn"}}],
      ["offerClosed", {[offerPath]: {generation: 3}}],
      ["offerClosed", {[offerPath]: {expiresAtMillis: at,
        paymentSnapshot: snapshot({expiresAtMillis: at})}}],
      ["alreadyPaid",
        {[offerPath]: {manualPayment: manual("evidenceSubmitted")}}],
      ["nothingToRequest", {[offerPath]: {paymentSnapshot: snapshot({
        collectionMode: "catchCheckout",
        collectionMethod: "providerCheckout",
        reusablePaymentPageUrl: null})}}],
      ["eventClosed", {[eventPath]: {status: "cancelled"}}],
      ["eventClosed", {[eventPath]: {startTime: Timestamp.fromMillis(at)}}],
      // An event with no time zone breaks its contract, so nothing is sent.
      ["workerError", {[eventPath]: {eventTimezone: null}}],
      ["subjectUnavailable", {[eventPath]: {organizerId: "organizer-2"}}],
      ["subjectUnavailable", {[contactPath]: {identityState: "merged"}}],
      ["subjectUnavailable", {[contactPath]: {linkedUid: "guest-2"}}],
    ];
    for (const [reason, patches] of cases) {
      const {send, emails, whatsapps} = harness(patches);
      assert.deepEqual(await send(), [reason], JSON.stringify(patches));
      assert.equal(emails.length + whatsapps.length, 0);
    }
  });

test("only an off-checkout price has something to request", () => {
  const how = (patch: Row) => howToPay(snapshot(patch) as unknown as
    Parameters<typeof howToPay>[0]);
  assert.deepEqual(how({}), {kind: "link", url: link});
  assert.deepEqual(how({collectionMode: "personalRequest",
    personalPaymentLink: `${link}/asha`}),
  {kind: "link", url: `${link}/asha`});
  assert.equal(how({expectedAmountMinor: 0}), null);
  assert.equal(how({currency: null}), null);
  assert.equal(how({reusablePaymentPageUrl: "http://pay.example.com"}), null);
  assert.equal(how({collectionMode: "manualInstructions",
    collectionMethod: "localTransfer", paymentInstructions: "  "}), null);
});
