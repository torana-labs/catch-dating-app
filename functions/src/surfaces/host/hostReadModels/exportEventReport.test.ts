import assert from "node:assert/strict";
import {test} from "node:test";
import {Timestamp} from "firebase-admin/firestore";
import type {CallableRequest} from "firebase-functions/v2/https";
import {AFTER_END, attendee, BEFORE_END, checkedIn, EVENT, eventWithGuests,
  MANAGER, ORGANIZER, OWNER, recordNoShow, STARTS} from
  "../../../domain/live/eventGuestReportTestFixtures";
import {contractFixture} from "../../../platform/testing/contractFixtures";
import {contractValidator} from "../../../platform/testing/contractTestValidators";
import type {FakeData, FakeFirestore} from "../../../platform/testing/fakeFirestore";
import {exportEventReportHandler} from "./exportEventReport";

const validResponse = contractValidator("ExportEventReportCallableResponse");

type Report = "guests" | "sales";

async function run(db: FakeFirestore, report: Report, {uid = OWNER,
  now = AFTER_END, eventId = EVENT, limits = [] as string[]} = {}) {
  const result = await exportEventReportHandler({auth: {uid},
    data: {organizerId: ORGANIZER, eventId, report}} as unknown as
      CallableRequest<unknown>, {db: () => db.asFirestore(), now: () => now,
    checkRateLimit: async (_db, _uid, action) => {
      limits.push(action);
    }});
  assert.ok(validResponse(result));
  // Each file starts with the mark Excel needs and ends its last line.
  assert.equal(result.csv[0], "\ufeff");
  assert.ok(result.csv.endsWith("\r\n"));
  const lines = result.csv.slice(1, -2).split("\r\n");
  return {...result, header: lines[0], lines: lines.slice(1)};
}

const sale = (changes: FakeData = {}): FakeData => ({organizerId: ORGANIZER,
  purpose: "publicEvent", month: "2026-12", capturedAtMillis: STARTS,
  currency: "INR", amountMinor: 100_000, refundedMinor: 0,
  providerFeeMinor: 2_360, netMinor: 97_640, placeCount: 2, status: "paid",
  eventId: EVENT, itemName: "Harbor Lane Run", guestName: "Asha Example",
  providerPaymentId: "pay_sample_1", ...changes});

const booking = (changes: FakeData = {}): FakeData => ({purpose: "booking",
  userId: "guest-uid", eventId: EVENT, orderId: "order_one",
  paymentId: "one", amount: 50_000, currency: "INR", provider: "razorpay",
  providerPaymentId: "pay_sample_9", status: "completed",
  signUpFailed: false, createdAt: Timestamp.fromMillis(STARTS - 60_000),
  ...changes});

test("a guest nobody marked is never a no-show, before or after the end",
  async () => {
    const db = eventWithGuests({
      came: checkedIn({displayName: "Ravi Sample", partySize: 2,
        guestNames: ["Tara Sample"]}),
      left: attendee({displayName: "Bina Example"}),
      unmarked: attendee({displayName: "Chet Example"}),
      waiting: attendee({displayName: "Devi Example", status: "waitlisted"}),
    }, {eventTimezone: "Asia/Kolkata"});
    const statuses = async (now: number) => (await run(db, "guests", {now}))
      .lines.map((line) => line.split(",").slice(0, 3).join(","));
    const unmarked = ["Ravi Sample,Checked in,2",
      "Bina Example,Not checked in,1", "Chet Example,Not checked in,1",
      "Devi Example,Waitlisted,1"];
    assert.deepEqual(await statuses(BEFORE_END), unmarked);
    assert.deepEqual(await statuses(AFTER_END), unmarked);
    await recordNoShow(db, "left");
    assert.deepEqual(await statuses(AFTER_END + 1), [unmarked[0],
      "Chet Example,Not checked in,1", "Bina Example,No-show,1",
      unmarked[3]]);
  });

test("a guest row says where they came from, on the event's own clock",
  async () => {
    const db = eventWithGuests({
      came: checkedIn({displayName: "Ravi Sample", source: "catchBooking",
        linkedUid: "guest-uid", ticketType: "Early", partySize: 2,
        guestNames: ["Tara Sample"]}),
    }, {eventTimezone: "Asia/Kolkata"});
    db.put(`eventBookings/${EVENT}_guest-uid`, {eventId: EVENT,
      uid: "guest-uid", attendeeId: "came", hostApprovalStatus: "approved",
      waitlistOfferStatus: null, inviteSource: "Newsletter"});
    const {header, lines, fileName, rowCount} = await run(db, "guests",
      {uid: MANAGER});
    assert.equal(header, "Guest,Status,Places,Arriving with,Ticket," +
      "Added from,Invite source,Join request,Waitlist offer," +
      "Offer ends (Asia/Kolkata),Booked (Asia/Kolkata)," +
      "Joined waitlist (Asia/Kolkata),Checked in (Asia/Kolkata)," +
      "Cancelled (Asia/Kolkata)");
    assert.equal(lines.length, 1);
    assert.match(lines[0], new RegExp("^Ravi Sample,Checked in,2," +
      "Tara Sample,Early,Booked in [^,]+,Newsletter,Approved,,," +
      "2026-12-20 06:59,,2026-12-20 07:00,$", "u"));
    assert.equal(fileName, "harbor-lane-run-2026-12-20-guests.csv");
    assert.equal(rowCount, 1);
    assert.doesNotMatch(lines[0], /guest-uid|came/u);
  });

test("a cancelled event has no no-shows, and an event without guests a header",
  async () => {
    const cancelled = await run(eventWithGuests({one: attendee()},
      {status: "cancelled"}), "guests");
    assert.match(cancelled.lines[0], /^Asha Example,Cancelled,/u);
    const empty = await run(eventWithGuests({}), "guests");
    assert.deepEqual([empty.lines, empty.rowCount], [[], 0]);
  });

test("a name can't run as a spreadsheet formula", async () => {
  const db = eventWithGuests({one: attendee({
    displayName: "=HYPERLINK(\"https://trap.example\",\"Hi\")"})});
  db.put("hostSaleViews/one", sale({guestName: "@example(A1)"}));
  assert.match((await run(db, "guests")).lines[0],
    /^"'=HYPERLINK\(""https/u);
  assert.match((await run(db, "sales")).lines[0], /^'@example\(A1\),/u);
});

test("each payment is listed, and totals never mix currencies or checkouts",
  async () => {
    const db = eventWithGuests({
      booked: attendee({displayName: "Ravi Sample",
        source: "catchBooking", linkedUid: "guest-uid"}),
    }, {eventTimezone: "Asia/Kolkata"});
    db.put("hostSaleViews/a", sale());
    db.put("hostSaleViews/b", sale({purpose: "offer", placeCount: 1,
      guestName: null, capturedAtMillis: STARTS + 60_000,
      refundedMinor: 40_000, status: "partRefunded",
      providerPaymentId: null}));
    db.put("hostSaleViews/c", sale({currency: "NPR", amountMinor: 5_000,
      providerFeeMinor: 0, capturedAtMillis: STARTS + 120_000}));
    db.put("hostSaleViews/other", sale({eventId: "event-two"}));
    db.put("guestPayments/one", booking());
    // How much of this one went back was never recorded.
    db.put("guestPayments/two", booking({userId: "gone-uid",
      status: "refunded", providerPaymentId: null,
      createdAt: Timestamp.fromMillis(STARTS + 180_000)}));
    db.put("guestPayments/three", booking({status: "pending"}));
    const {header, lines, rowCount, csv} = await run(db, "sales");
    assert.equal(header, "Guest,Bought,Places,Paid (Asia/Kolkata),Status," +
      "Currency,Amount,Refunded,Payment fees,Net,Payment reference");
    const brandless = lines.map((line) =>
      line.replace(/in the \w+ app/u, "in the app"));
    assert.deepEqual(brandless, [
      "Ravi Sample,Booking in the app,1,2026-12-20 06:59,Paid,INR,500.00," +
        "0.00,,,pay_sample_9",
      "Asha Example,Website ticket,2,2026-12-20 07:00,Paid,INR,1000.00," +
        "0.00,23.60,976.40,pay_sample_1",
      ",Offer,1,2026-12-20 07:01,Partly refunded,INR,1000.00,400.00,23.60," +
        "576.40,",
      "Asha Example,Website ticket,2,2026-12-20 07:02,Paid,NPR,50.00,0.00," +
        "0.00,50.00,pay_sample_1",
      ",Booking in the app,1,2026-12-20 07:03," +
        "\"Refunded, amount not known\",,,,,,",
      "Total,2 payments,,,,INR,2000.00,400.00,47.20,1552.80,",
      "Total,1 payment,,,,NPR,50.00,0.00,0.00,50.00,",
      "Total booked in the app,1 payment,,,,INR,500.00,0.00,,,",
      "Not in any total: refund not known,1 payment,,,,,,,,,",
    ]);
    assert.equal(rowCount, 5);
    assert.doesNotMatch(csv, /guest-uid|gone-uid/u);
  });

test("the team gets the guest list, the owner alone gets the payments",
  async () => {
    const db = eventWithGuests({one: attendee()});
    db.put("hostSaleViews/one", sale());
    assert.equal((await run(db, "guests", {uid: MANAGER})).rowCount, 1);
    assert.equal((await run(db, "sales", {uid: OWNER})).rowCount, 1);
    const limits: string[] = [];
    await assert.rejects(run(db, "sales", {uid: MANAGER, limits}),
      {code: "permission-denied", message: /owner to let you see sales/u});
    for (const report of ["guests", "sales"] as const) {
      await assert.rejects(run(db, report, {uid: "stranger-uid", limits}),
        {code: "permission-denied"});
    }
    assert.deepEqual(limits, []);
  });

test("a door host can't take the guest list away", async () => {
  const db = eventWithGuests({one: attendee()});
  for (const [can, allowed] of [[["door"], false], [["guests"], true]]) {
    db.put(`organizers/${ORGANIZER}`,
      {...contractFixture("organizer_doc"), hostUserId: OWNER,
        ownerUserId: OWNER, hostUserIds: [OWNER, MANAGER],
        hostPermissions: {[MANAGER]: can}});
    const read = run(db, "guests", {uid: MANAGER});
    if (allowed) assert.equal((await read).rowCount, 1);
    else await assert.rejects(read, {code: "permission-denied"});
  }
});

test("another organizer's event isn't found", async () => {
  const db = eventWithGuests({});
  db.put("events/event-two", {...db.get(`events/${EVENT}`),
    organizerId: "org-two"});
  db.put("hostSaleViews/one", sale({organizerId: "org-two",
    eventId: "event-two"}));
  for (const report of ["guests", "sales"] as const) {
    for (const eventId of ["event-two", "event-none"]) {
      await assert.rejects(run(db, report, {eventId}), {code: "not-found"});
    }
  }
});

test("a guest list past the limit says so instead of leaving guests out",
  async () => {
    const db = eventWithGuests(Object.fromEntries(Array.from({length: 1001},
      (_, i) => [`guest-${i}`, attendee()])));
    await assert.rejects(run(db, "guests"), {code: "resource-exhausted",
      message: /too long for one file.*1,000 guests/u,
      details: {reason: "event-report-too-large"}});
  });
