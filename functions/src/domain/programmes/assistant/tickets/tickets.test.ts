import assert from "node:assert/strict";
import test from "node:test";
import * as admin from "firebase-admin";
import {FakeFirestore, type FakeData} from
  "../../../../platform/testing/programFirestore";
import {baseSeed, now} from "../../../../platform/testing/programFixtures";
import {contractValidator} from
  "../../../../platform/testing/contractTestValidators";
import {FakeFirestore as LedgerFirestore} from
  "../../../../platform/operations/testFirestore";
import {packagedModelModules, type AiFallbackDeps} from
  "../../../../platform/commands/aiFallback/runner";
import {AI_FALLBACK_POLICY, type ReadyAiFallbackPolicy} from
  "../../../../platform/commands/aiFallback/policy";
import {persistProgramInboundMessage} from "../../programWhatsapp/threads";
import {inboundEvent} from "../../programWhatsapp/testFixtures";
import {handleProgramWhatsappInbound, type ProgramAssistantDeps,
  type ServiceReplyInput} from "../decide";
import {assistantRunId} from "../runs";
import {UNKNOWN_DESTINATION} from "./ticketAsks";
import {fetchTicketFile} from "./ticketFile";
import type {TicketDeps} from "./ticketFlow";
import {localMillis, planTicket, type TicketHousehold, type TicketReading} from
  "./ticketPlan";
import {readTicket, type TicketReadResult} from "./ticketReader";
import {ticketAnswer, ticketQuestion} from "./ticketWords";

// Every name, flight and file below is fictional; nothing is sent or paid.

const NOW = now.toMillis(); // 15 Jan 2027, 13:30 in India.
const THREAD = "program-1_hh-1";
const ZONE = "Asia/Kolkata";
const ist = (date: string, time: string) => localMillis(date, time, ZONE)!;

const flight = (flightNumber: string, fromIata: string, toIata: string,
  date: string, departureTime: string, arrivalTime: string) => ({flightNumber,
  fromIata, toIata, departureDate: date, departureTime, arrivalDate: date,
  arrivalTime});

const there = flight("6E 2041", "BOM", "DEL", "2027-01-16", "09:00", "11:10");
const back = flight("AI-471", "DEL", "BOM", "2027-01-19", "18:00", "20:15");

const reading = (overrides: Partial<TicketReading> = {}): TicketReading => ({
  document: "flightTicket", booking: "confirmed", flights: [there],
  passengers: ["SHARMA/ASHA MRS"], ...overrides});

const household = (overrides: Partial<TicketHousehold> = {}):
  TicketHousehold => ({timezone: ZONE, startsAtMillis: NOW,
  endsAtMillis: NOW + 300_000_000, airports: ["DEL"],
  members: [{guestId: "guest-1", displayName: "Asha Sharma"},
    {guestId: "guest-2", displayName: "Rohan Sharma"}], ...overrides});

test("local times convert in the wedding's zone, across a clock change", () => {
  assert.equal(ist("2027-01-16", "11:10"), Date.parse("2027-01-16T05:40:00Z"));
  assert.equal(localMillis("2027-03-28", "03:30", "Europe/London"),
    Date.parse("2027-03-28T02:30:00Z"));
  for (const [date, time] of [["2027-02-30", "10:00"], ["", ""],
    ["2027-01-16", "25:00"], ["16/01/2027", "10:00"]]) {
    assert.equal(localMillis(date, time, ZONE), null);
  }
});

test("a return ticket becomes an arrival and a departure for each guest", () => {
  const plan = planTicket(reading({flights: [there, back],
    passengers: ["SHARMA/ASHA MRS", "Mr Rohan Sharma"]}), household(), NOW);
  assert.ok(plan.kind === "ask");
  assert.deepEqual(plan.flights.map((item) => [item.guestId, item.kind,
    item.flightNumber]), [["guest-1", "inbound", "6E2041"],
    ["guest-2", "inbound", "6E2041"], ["guest-1", "outbound", "AI471"],
    ["guest-2", "outbound", "AI471"]]);
  // An arrival keeps its landing time, a departure its take-off.
  assert.equal(plan.flights[0].scheduledAtMillis, ist("2027-01-16", "11:10"));
  assert.equal(plan.flights[2].scheduledAtMillis, ist("2027-01-19", "18:00"));
});

test("a connection is one journey: the flight that reaches the wedding", () => {
  const plan = planTicket(reading({flights: [
    flight("AI 501", "BLR", "BOM", "2027-01-16", "05:00", "06:45"), there]}),
  household(), NOW);
  assert.ok(plan.kind === "ask");
  assert.equal(plan.flights.length, 1);
  assert.equal(plan.flights[0].flightNumber, "6E2041");
});

test("a next-day return is not read as a connection", () => {
  const plan = planTicket(reading({flights: [there,
    flight("AI 471", "DEL", "BOM", "2027-01-17", "08:00", "10:00")]}),
  household(), NOW);
  assert.ok(plan.kind === "ask");
  assert.deepEqual(plan.flights.map((item) => item.kind),
    ["inbound", "outbound"]);
});

test("anything unclear goes to a person", () => {
  for (const unclear of [
    reading({document: "other", flights: [], passengers: []}),
    reading({booking: "cancelled"}), reading({booking: "unclear"}),
    reading({flights: []}),
    reading({flights: [{...there, arrivalTime: ""}]}),
    reading({flights: [{...there, flightNumber: "12951"}]}),
    reading({flights: [{...there, toIata: "Delhi"}]}),
    // Nobody in this household, or a name that fits two of them.
    reading({passengers: ["IYER/RAVI MR"]}),
    reading({passengers: ["SHARMA"]}), reading({passengers: []}),
    // Last month's trip, and two different ways to arrive.
    reading({flights: [flight("6E 2041", "BOM", "DEL", "2026-11-01", "09:00",
      "11:10")]}),
    reading({flights: [there, flight("6E 11", "MAA", "DEL", "2027-01-16",
      "20:00", "22:30")]}),
  ]) {
    assert.deepEqual(planTicket(unclear, household(), NOW), {kind: "pass"},
      JSON.stringify(unclear));
  }
});

test("a name not on the invitation is left out and counted", () => {
  const plan = planTicket(reading({passengers:
    ["SHARMA/ASHA MRS", "IYER/RAVI MR"]}), household(), NOW);
  assert.ok(plan.kind === "ask");
  assert.equal(plan.unmatched, 1);
  assert.deepEqual(plan.flights.map((item) => item.guestId), ["guest-1"]);
  const text = ticketQuestion("en", plan.flights,
    new Map([["guest-1", "Asha Sharma"]]), ZONE, plan.unmatched);
  assert.match(text, /Arriving: 6E2041, BOM → DEL, lands .*16 Jan.*11:10/u);
  assert.match(text, /For Asha Sharma\./u);
  assert.match(text, /couldn't match 1 other name/u);
  assert.match(text, /Reply YES/u);
  assert.ok(!text.includes("IYER"));
});

test("only a bare yes or no answers the question", () => {
  for (const yes of ["YES", " yes. ", "Haan ji", "हाँ", "👍🏽", "Ok!"]) {
    assert.equal(ticketAnswer(yes), "yes", yes);
  }
  for (const no of ["No", "nahi", "नहीं"]) assert.equal(ticketAnswer(no), "no");
  for (const other of ["yes but my flight is at 6", "no idea", "", null,
    "Yes, what time is the haldi?"]) assert.equal(ticketAnswer(other), null);
});

// ---------------------------------------------------------------------------
// The whole conversation.

const validateThread = contractValidator("ProgramWhatsappThreadDocument");
const validateRun = contractValidator("ProgramAssistantRunDocument");
const validateLeg = contractValidator("ProgramTravelLegDocument");

function setup(options: {reads?: string[]; on?: boolean;
  result?: TicketReadResult; seed?: Record<string, FakeData>;
  language?: string | null} = {}) {
  // Nobody in this household has a journey yet.
  const base = Object.fromEntries(Object.entries(baseSeed())
    .filter(([path]) => !path.startsWith("programTravelLegs/")));
  const db = new FakeFirestore({...base,
    "programHouseholds/hh-1": {programId: "program-1", organizerId: "org-1",
      label: "The Sharma family", memberGuestIds: ["guest-1", "guest-2"],
      createdAt: now, updatedAt: now, revision: 1},
    "programGuests/guest-1": {...base["programGuests/guest-1"],
      programId: "program-1", organizerId: "org-1",
      householdId: "hh-1", displayName: "Asha Sharma"},
    "programGuests/guest-2": {...base["programGuests/guest-1"],
      programId: "program-1", organizerId: "org-1",
      householdId: "hh-1", displayName: "Rohan Sharma"},
    "programAssistantSettings/program-1": {enabled: true,
      languages: ["en", "hi"], replyWithin: "sameDay",
      escalationStaffUids: ["manager-1"], tone: "warm",
      dailyTokenBudget: 100_000, attachmentReads: options.reads ?? ["tickets"]},
    ...options.seed} as Record<string, FakeData>);
  let clock = NOW;
  let reads = 0;
  const sent: string[] = [];
  const tickets: TicketDeps = {enabled: () => options.on ?? true,
    fetchFile: async (_db, ref) => {
      assert.deepEqual(ref, {organizerId: "org-1", connectionId: "conn-1",
        mediaId: "777", mimeType: "image/jpeg"});
      return {mediaType: ref.mimeType, base64: "AAAA"};
    },
    read: async () => {
      reads++;
      return options.result ?? {status: "read", reading: reading(),
        inputTokens: 1500, outputTokens: 90, modelId: "claude-haiku-5-5"};
    }};
  const deps: ProgramAssistantDeps = {
    firestore: () => db as unknown as FirebaseFirestore.Firestore,
    nowMillis: () => clock, tickets,
    runtime: () => ({enabled: true, provider: async () => ({
      complete: async () => ({ok: true as const, text:
        JSON.stringify({action: "answer", text: "At ten."}), inputTokens: 1,
      outputTokens: 1, attempts: 1, status: 200})})}),
    // As the reply service does: a stored message and an answered thread.
    sendServiceReply: async (input: ServiceReplyInput) => {
      sent.push(input.text);
      clock += 1000;
      db.setDoc(`programWhatsappMessages/out-${sent.length}`, {
        threadId: THREAD, direction: "outbound", kind: "text",
        text: input.text, author: "assistant", runId: input.runId,
        createdAtMillis: clock});
      db.updateDoc(`programWhatsappThreads/${THREAD}`, {state: "handled"});
    }};
  const receive = async (id: string, body: string | null,
    file?: {mediaId: string; mimeType: string}) => {
    clock += 60_000;
    const event = inboundEvent({id: `wamid.${id}`, body, atMillis: clock});
    const messageId = (await persistProgramInboundMessage({
      db: db as unknown as FirebaseFirestore.Firestore,
      target: {threadId: THREAD, programId: "program-1", organizerId: "org-1",
        householdId: "hh-1", guestId: "guest-1", unknownSender: false},
      event: {...event, inboundMedia: file ?
        {kind: "photo", caption: null, ...file} : null}, nowMillis: clock}))!;
    const data = () => db.getDoc(`programWhatsappMessages/${messageId}`);
    const handle = () => handleProgramWhatsappInbound(
      {params: {messageId}, data: {id: messageId, data}}, deps);
    return {messageId, handle, result: await handle()};
  };
  return {db, sent, receive, reads: () => reads,
    thread: () => db.getDoc(`programWhatsappThreads/${THREAD}`)!,
    leg: (guest = "guest-1") =>
      db.getDoc(`programTravelLegs/rsvp_hh-1_${guest}_inbound`)};
}

const photo = {mediaId: "777", mimeType: "image/jpeg"};

test("a ticket is read, asked about, and saved only after the guest's yes",
  async () => {
    const f = setup();
    const ticket = await f.receive("t1", null, photo);
    assert.equal(ticket.result.status, "answered");
    assert.match(f.sent[0], /6E2041/u);
    assert.equal(f.leg(), undefined, "nothing is saved before the yes");
    assert.ok(validateThread(f.thread()), JSON.stringify(validateThread.errors));
    const run = f.db.getDoc(
      `programAssistantRuns/${assistantRunId("live", ticket.messageId)}`)!;
    assert.ok(validateRun(run), JSON.stringify(validateRun.errors));
    assert.equal(run.inputTokens, 1500);
    // The names printed on the ticket are kept nowhere.
    assert.ok(!JSON.stringify([...f.db.docs.values()]).includes("SHARMA/ASHA"));

    const yes = await f.receive("t2", "Yes");
    assert.equal(yes.result.status, "answered");
    const leg = f.leg()!;
    assert.ok(validateLeg(leg), JSON.stringify(validateLeg.errors));
    assert.equal(leg.flightNumber, "6E2041");
    assert.equal(leg.source, "formResponse");
    assert.equal(leg.destinationLabel, UNKNOWN_DESTINATION);
    assert.equal((leg.scheduledArrivalAt as admin.firestore.Timestamp)
      .toMillis(), ist("2027-01-16", "11:10"));
    assert.deepEqual(f.thread().ticketAsks, []);
    assert.equal(f.sent.length, 2);
    // Neither message is handled twice when its trigger runs again.
    assert.equal((await ticket.handle()).status, "duplicate");
    assert.equal((await yes.handle()).status, "duplicate");
    assert.equal(f.reads(), 1);
    assert.equal(f.leg()!.revision, leg.revision);
  });

test("a no saves nothing and brings in the planner", async () => {
  const f = setup();
  await f.receive("t1", null, photo);
  const no = await f.receive("t2", "No");
  assert.deepEqual([no.result.status, f.leg(), f.thread().state],
    ["escalated", undefined, "needsYou"]);
  assert.deepEqual(f.thread().ticketAsks, []);
});

test("a yes to something asked later never saves the flight", async () => {
  const f = setup();
  await f.receive("t1", null, photo);
  await f.receive("t2", "What time is the haldi?");
  await f.receive("t3", "Yes");
  assert.equal(f.leg(), undefined);
});

test("one yes answers two tickets sent together", async () => {
  const f = setup();
  await f.receive("t1", null, photo);
  await f.receive("t2", null, photo);
  await f.receive("t3", "yes");
  assert.ok(f.leg());
  assert.deepEqual(f.thread().ticketAsks, []);
});

test("the guest's hotel and the planner's own entry are kept", async () => {
  const stay = {programId: "program-1", organizerId: "org-1",
    guestId: "guest-1", hotelId: "hotel-1", status: "confirmed"};
  const f = setup({seed: {"programStays/stay-1": stay}});
  await f.receive("t1", null, photo);
  await f.receive("t2", "yes");
  assert.equal(f.leg()!.destinationHotelId, "hotel-1");
  assert.equal(f.leg()!.destinationLabel, null);

  // A journey the planner typed in is updated, never doubled.
  const planned = setup({seed: {"programStays/stay-1": stay,
    "programTravelLegs/planner-leg": {...f.leg()!, source: "planner",
      flightNumber: null, destinationHotelId: null,
      destinationLabel: "Aunt's house", passengers: 3}}});
  await planned.receive("t1", null, photo);
  await planned.receive("t2", "yes");
  assert.equal(planned.leg(), undefined);
  const kept = planned.db.getDoc("programTravelLegs/planner-leg")!;
  assert.deepEqual([kept.flightNumber, kept.destinationLabel, kept.passengers],
    ["6E2041", "Aunt's house", 3]);
});

test("a journey that already left is the planner's to change", async () => {
  const f = setup();
  await f.receive("t1", null, photo);
  await f.receive("t2", "yes");
  f.db.updateDoc("programTravelLegs/rsvp_hh-1_guest-1_inbound",
    {readiness: "dispatched"});
  await f.receive("t3", null, photo);
  const again = await f.receive("t4", "yes");
  assert.equal(again.result.status, "escalated");
  assert.equal(f.thread().state, "needsYou");
});

test("with either switch off a photo goes to the planner, unread", async () => {
  for (const options of [{on: false}, {reads: []}, {reads: ["ids"]}]) {
    const f = setup(options);
    const {result} = await f.receive("t1", null, photo);
    assert.deepEqual([result.status, f.reads()], ["escalated", 0]);
  }
});

test("a refused, unreadable or unrelated photo goes to the planner",
  async () => {
    const used = {inputTokens: 0, outputTokens: 0};
    for (const [result, reason] of [
      [{status: "off"}, "media"],
      [{status: "refused", budget: true, ...used}, "budgetExhausted"],
      [{status: "refused", budget: false, ...used}, "media"],
      [{status: "read", ...used, modelId: "m", reading: reading({
        document: "other", booking: "unclear", flights: [],
        passengers: []})}, "media"],
    ] as Array<[TicketReadResult, string]>) {
      const f = setup({result});
      const outcome = (await f.receive("t1", null, photo)).result;
      assert.ok(outcome.status === "escalated");
      assert.equal(outcome.reason, reason);
      assert.match(f.sent[0], /passed this to your planner/u);
    }
  });

test("a video or voice note is never fetched", async () => {
  const f = setup();
  const {result} = await f.receive("t1", null,
    {mediaId: "777", mimeType: "video/mp4"});
  assert.deepEqual([result.status, f.reads()], ["escalated", 0]);
});

// ---------------------------------------------------------------------------
// The file and the paid read.

const connection = {organizerId: "org-1", status: "active",
  phoneNumberId: "2222", secretVersionResource: "projects/p/secrets/s/versions/1"};

function mediaFixture(url: string, bytes: Buffer) {
  const seen: Array<{url: string; auth: string}> = [];
  const db = new FakeFirestore({"organizerSenderConnections/conn-1": connection});
  const run = (mimeType = "image/jpeg") => fetchTicketFile(
    db as unknown as FirebaseFirestore.Firestore, {organizerId: "org-1",
      connectionId: "conn-1", mediaId: "777", mimeType}, {
      graphVersion: () => "v23.0",
      tokenStore: {accessBound: async () => "fixture-token"},
      fetchImpl: (async (target: string, init: RequestInit) => {
        seen.push({url: String(target),
          auth: (init.headers as Record<string, string>).Authorization});
        return String(target).startsWith("https://graph.facebook.com/") ?
          Response.json({url, file_size: bytes.length}) :
          new Response(new Uint8Array(bytes));
      }) as typeof fetch});
  return {run, seen};
}

test("a file comes only from WhatsApp's media host and must be its type",
  async () => {
    const jpeg = Buffer.from("ffd8ffe000", "hex");
    const good = mediaFixture("https://lookaside.fbsbx.com/x?mid=777", jpeg);
    assert.deepEqual(await good.run(),
      {mediaType: "image/jpeg", base64: jpeg.toString("base64")});
    assert.equal(good.seen[0].url,
      "https://graph.facebook.com/v23.0/777?phone_number_id=2222");
    await assert.rejects(good.run("application/pdf"), /not the type/u);
    for (const url of ["https://example.test/x",
      "http://lookaside.fbsbx.com/x"]) {
      const bad = mediaFixture(url, jpeg);
      await assert.rejects(bad.run(), /not one readable file/u);
      assert.equal(bad.seen.length, 1, "the token goes nowhere else");
    }
    await assert.rejects(mediaFixture("https://lookaside.fbsbx.com/x",
      Buffer.alloc(4 * 1024 * 1024 + 1)).run(), /not one readable file/u);
  });

function readerFixture(policy: ReadyAiFallbackPolicy | null) {
  const db = new LedgerFirestore();
  const calls: Array<Record<string, unknown>> = [];
  const stamp = (millis: number) =>
    ({_seconds: Math.floor(millis / 1000), _nanoseconds: 0});
  const deps: AiFallbackDeps = {
    db: db as unknown as FirebaseFirestore.Firestore,
    now: () => new Date(NOW), modules: packagedModelModules,
    serverTimestamp: () =>
      stamp(NOW) as unknown as FirebaseFirestore.FieldValue,
    timestampFromMillis: (millis) =>
      stamp(millis) as unknown as FirebaseFirestore.Timestamp,
    policy: async () => policy, accessToken: async () => "fixture-token",
    transport: (async (_url: string, init: {body: string}) => {
      calls.push(JSON.parse(init.body));
      return Response.json({id: "msg_1", type: "message",
        model: "claude-haiku-5-5", role: "assistant", stop_reason: "end_turn",
        stop_details: null, stop_sequence: null,
        content: [{type: "text", text: JSON.stringify(reading())}],
        usage: {input_tokens: 2000, cache_read_input_tokens: 0,
          cache_creation_input_tokens: 0, output_tokens: 100}});
    }) as unknown as typeof fetch};
  const read = () => readTicket({programId: "program-1", householdId: "hh-1",
    today: "2027-01-15", file: {mediaType: "application/pdf",
      base64: Buffer.from("%PDF-1.7").toString("base64")}}, deps);
  const rows = (name: string) => db.entries()
    .filter(([path]) => path.startsWith(`${name}/`)).map(([, row]) => row);
  return {read, calls, rows};
}

test("a read goes through the shared ledger and keeps no reading", async () => {
  const ready = {...AI_FALLBACK_POLICY, enabled: true} as ReadyAiFallbackPolicy;
  const f = readerFixture(ready);
  const result = await f.read();
  assert.ok(result.status === "read");
  assert.deepEqual(result.reading, reading());
  const [{content}] = f.calls[0].messages as Array<{content: Array<
    {type: string; source?: unknown}>}>;
  assert.deepEqual(content.map((block) => block.type), ["document", "text"]);
  assert.deepEqual(content[0].source, {type: "base64",
    media_type: "application/pdf",
    data: Buffer.from("%PDF-1.7").toString("base64")});
  assert.equal(f.rows("aiFallbackResults").length, 0, "never cached");
  const kept = JSON.stringify([...f.rows("aiFallbackAudit"),
    ...f.rows("aiFallbackUsage")]);
  assert.match(kept, /programmes.read-ticket/u);
  for (const secret of ["SHARMA", "hh-1", "JVBER"]) {
    assert.ok(!kept.includes(secret), secret);
  }
  // 2,000 tokens in at $0.10/M and 100 out at $0.50/M.
  assert.match(kept, /"spentMicros":250/u);
});

test("the monthly cap and the reader's own off switch stop a read", async () => {
  const capped = readerFixture({...AI_FALLBACK_POLICY, enabled: true,
    monthlyCapMicros: 10} as ReadyAiFallbackPolicy);
  const refused = await capped.read();
  assert.ok(refused.status === "refused" && refused.budget);
  assert.equal(capped.calls.length, 0);
  const off = readerFixture(null);
  assert.deepEqual(await off.read(), {status: "off"});
  assert.equal(off.calls.length, 0);
});
