import assert from "node:assert/strict";
import {createHmac} from "node:crypto";
import test from "node:test";
import * as admin from "firebase-admin";
import type {OrganizerMessagingWebhookEventDocument} from
  "../../../platform/generated/firestoreAdminTypes";
import {FakeFirestore, type FakeData} from
  "../../../platform/testing/programFirestore";
import {now} from "../../../platform/testing/programFixtures";
import {contractValidator} from
  "../../../platform/testing/contractTestValidators";
import {ingestMetaWhatsappWebhook, processOrganizerMessagingWebhookEvent} from
  "../../messaging/organizerWhatsappWebhook";
import {guestPhone, whatsappSeed} from "../programWhatsapp/testFixtures";
import {sendProgramServiceReply} from "../programWhatsapp/replies";
import {programWhatsappSteps} from "../whatsappSteps";
import {handleProgramWhatsappInbound} from "./decide";
import {fetchTicketFile} from "./tickets/ticketFile";

// A rehearsal of the first planner's number, from WhatsApp's signed webhook
// to the reply the guest gets, through every step that runs live. Only the
// outside is made up: WhatsApp's sends and files, and the model's answers.
// docs/programme_assistant.md, "Connecting the first number", says what this
// cannot prove.

const APP_SECRET = "fixture-app-secret";
const THREAD = "programWhatsappThreads/program-1_household-1";
const PDF = Buffer.from("%PDF-1.7 fixture");
const validateEvent =
  contractValidator("OrganizerMessagingWebhookEventDocument");

const TICKET = {document: "flightTicket" as const,
  booking: "confirmed" as const, passengers: ["MEHRA/NEHA MS"],
  flights: [{flightNumber: "6E 2041", fromIata: "BOM", toIata: "DEL",
    departureDate: "2027-01-16", departureTime: "09:00",
    arrivalDate: "2027-01-16", arrivalTime: "11:10"}]};

function rehearsal(connection: FakeData = {}) {
  const seed = whatsappSeed();
  const db = new FakeFirestore({
    ...Object.fromEntries(Object.entries(seed).filter(([path]) =>
      !path.startsWith("programTravelLegs/"))),
    "organizerSenderConnections/conn-1":
      {...seed["organizerSenderConnections/conn-1"], ...connection},
    "programGuests/guest-1": {...seed["programGuests/guest-1"],
      programId: "program-1", organizerId: "org-1",
      displayName: "Neha Mehra", householdId: "household-1"},
    "programAssistantSettings/program-1": {programId: "program-1",
      enabled: true, languages: ["en", "hi"], replyWithin: "sameDay",
      escalationStaffUids: ["manager-1"], tone: "warm",
      dailyTokenBudget: 100_000, attachmentReads: ["tickets"]}});
  const store = db as unknown as FirebaseFirestore.Firestore;
  const replies: Array<{toE164: string; body: string}> = [];
  let clock = now.toMillis();
  let messages = 0;
  const tokenStore = {accessBound: async () => "fixture-token"};

  /** One guest message, exactly as WhatsApp posts it. */
  const guestSends = async (content: Record<string, unknown>,
    from = guestPhone, secret = APP_SECRET) => {
    clock += 60_000;
    const rawBody = Buffer.from(JSON.stringify({entry: [{id: "1111",
      changes: [{value: {metadata: {phone_number_id: "2222"}, messages: [{
        id: `wamid.in.${++messages}`, from: from.slice(1),
        timestamp: String(clock / 1000), ...content}]}}]}]}));
    const at = admin.firestore.Timestamp.fromMillis(clock);
    await ingestMetaWhatsappWebhook({db: store, rawBody, appSecret: APP_SECRET,
      now: at, signatureHeader: "sha256=" +
        createHmac("sha256", secret).update(rawBody).digest("hex")});
    for (const [path, event] of [...db.docs]) {
      const [collection, eventId] = path.split("/");
      if (collection !== "organizerMessagingWebhookEvents" ||
          event?.processingStatus !== "pending") continue;
      assert.ok(validateEvent(event), JSON.stringify(validateEvent.errors));
      await processOrganizerMessagingWebhookEvent({db: store, eventId, now: at,
        event: event as unknown as OrganizerMessagingWebhookEventDocument,
        programs: programWhatsappSteps});
    }
    const [path, message] = [...db.docs].find(([key, row]) =>
      key.startsWith("programWhatsappMessages/") &&
      row?.providerMessageId === `wamid.in.${messages}`) ?? [];
    if (!path) return null;
    clock += 1000;
    const messageId = path.split("/")[1];
    return handleProgramWhatsappInbound({params: {messageId},
      data: {id: messageId, data: () => message}}, {
      firestore: () => store, nowMillis: () => clock,
      runtime: () => ({enabled: true, provider: async () => ({
        complete: async () => ({ok: true as const, inputTokens: 900,
          outputTokens: 20, attempts: 1, status: 200, text: JSON.stringify(
            {action: "answer", text: "The haldi is at 10 AM."})})})}),
      sendServiceReply: (input) => sendProgramServiceReply(input, {
        firestore: () => store, tokenStore,
        now: () => admin.firestore.Timestamp.fromMillis(clock),
        provider: () => ({sendText: async (params) => {
          replies.push(params);
          return {providerMessageId: `wamid.out.${replies.length}`};
        }})}),
      tickets: {enabled: () => true,
        fetchFile: (files, ref) => fetchTicketFile(files, ref, {tokenStore,
          graphVersion: () => "v23.0", fetchImpl: (async (url: string) =>
            url.includes("/4455?") ? Response.json(
              {url: "https://lookaside.fbsbx.com/m?mid=4455"}) :
              new Response(new Uint8Array(PDF))) as typeof fetch}),
        read: async ({file}) => {
          assert.deepEqual(file, {mediaType: "application/pdf",
            base64: PDF.toString("base64")});
          return {status: "read", reading: TICKET, inputTokens: 1,
            outputTokens: 1, modelId: "claude-haiku-5-5"};
        }}});
  };
  return {db, replies, guestSends};
}

const words = (body: string) => ({type: "text", text: {body}});
const ticket = {type: "document", document: {id: "4455",
  mime_type: "application/pdf", filename: "ticket.pdf"}};

test("a guest's question is answered from the wedding's own number",
  async () => {
    const f = rehearsal();
    const result = await f.guestSends(words("What time is the haldi?"));
    assert.equal(result?.status, "answered");
    assert.equal(f.replies[0].toE164, guestPhone);
    assert.equal(f.replies[0].body, "The haldi is at 10 AM.");
    assert.equal(f.db.getDoc(THREAD)!.state, "handled");
  });

test("a ticket sent as a PDF is asked about, then saved on a yes", async () => {
  const f = rehearsal();
  assert.equal((await f.guestSends(ticket))?.status, "answered");
  assert.match(f.replies[0].body, /6E2041, BOM → DEL/u);
  // Only the wedding's own message can still find the file.
  const holders = [...f.db.docs].filter(([, row]) =>
    JSON.stringify(row).includes("4455")).map(([path]) => path.split("/")[0]);
  assert.deepEqual(holders, ["programWhatsappMessages"]);
  const leg = () => f.db.getDoc(
    "programTravelLegs/rsvp_household-1_guest-1_inbound");
  assert.equal(leg(), undefined);
  assert.equal((await f.guestSends(words("Yes")))?.status, "answered");
  assert.equal(leg()!.flightNumber, "6E2041");
  assert.equal(f.replies[1].body, "Thank you. Your flight is saved.");
});

test("a message for a person reaches the planner and stays with them",
  async () => {
    const f = rehearsal();
    const result = await f.guestSends(words("Can I talk to a person?"));
    assert.equal(result?.status, "escalated");
    assert.match(f.replies[0].body, /passed this to your planner/u);
    // The holding reply must not mark it answered.
    assert.equal(f.db.getDoc(THREAD)!.state, "needsYou");
    assert.equal(f.db.getDoc(THREAD)!.escalationReason, "askedForPerson");
  });

test("what stops the number from working stops it quietly", async () => {
  // A stranger is never answered.
  const stranger = rehearsal();
  const ignored = await stranger.guestSends(words("Hello"), "+447700900123");
  assert.equal(ignored?.status, "ignored");
  assert.equal(stranger.replies.length, 0);
  // Until the test message is delivered the number is not active.
  const testing = rehearsal({status: "testing"});
  assert.equal((await testing.guestSends(words("What time is the haldi?")))
    ?.status, "escalated");
  assert.equal(testing.replies.length, 0);
  // A different number at WhatsApp is not this wedding's.
  const other = rehearsal({phoneNumberId: "9999"});
  assert.equal(await other.guestSends(words("Hello")), null);
  // A forged webhook is refused.
  await assert.rejects(rehearsal().guestSends(words("Hello"), guestPhone,
    "wrong-secret"), /signature/u);
});
