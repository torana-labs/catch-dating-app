import {describe, expect, it} from "vitest";
import {hostResponseDueAt, replyDeadline} from "./replyDeadline";

const at = (local: string) => Date.parse(`${local}+05:30`);

describe("the reply deadline: nine working hours, Monday to Saturday, 9:00 to 18:00 India time", () => {
  it.each([
    ["2026-10-19T08:00:00", "2026-10-19T18:00:00"],
    ["2026-10-19T09:00:00", "2026-10-19T18:00:00"],
    ["2026-10-19T12:30:00", "2026-10-20T12:30:00"],
    ["2026-10-19T18:00:00", "2026-10-20T18:00:00"],
    ["2026-10-19T23:00:00", "2026-10-20T18:00:00"],
    ["2026-10-23T17:00:00", "2026-10-24T17:00:00"],
    ["2026-10-24T17:00:00", "2026-10-26T17:00:00"],
    ["2026-10-24T18:00:00", "2026-10-26T18:00:00"],
    ["2026-10-25T09:00:00", "2026-10-26T18:00:00"],
    ["2026-10-25T23:59:59", "2026-10-26T18:00:00"],
    // Milliseconds, the year end, a leap day and a public holiday, which is an ordinary working day.
    ["2026-12-31T17:59:59.999", "2027-01-01T17:59:59.999"],
    ["2028-02-28T17:00:00", "2028-02-29T17:00:00"],
    ["2027-01-25T12:00:00", "2027-01-26T12:00:00"],
  ])("a lead received %s is due %s", (accepted, due) => {
    expect(hostResponseDueAt(at(accepted))).toBe(at(due));
  });

  it.each([NaN, Infinity, -1, 0.5, 8.64e15, Number.MAX_SAFE_INTEGER])("gives %s no deadline", (value) => {
    expect(hostResponseDueAt(value)).toBeNull();
  });
});

describe("which items owe a reply", () => {
  const lead = {type: "lead", sourceKind: "salesInboundIntent", status: "waiting", waitingSince: new Date(at("2026-10-19T12:30:00")).toISOString()};

  it("says when, then that it is late", () => {
    expect(replyDeadline(lead, at("2026-10-19T13:00:00"))).toMatchObject({overdue: false, soon: false});
    expect(replyDeadline(lead, at("2026-10-20T11:00:00"))).toMatchObject({overdue: false, soon: true});
    expect(replyDeadline(lead, at("2026-10-20T12:31:00"))).toMatchObject({overdue: true, soon: false});
    expect(replyDeadline(lead, at("2026-10-20T12:31:00"))?.text).toMatch(/20 Oct.*12:30/u);
  });

  it("keeps the deadline while a lead is snoozed, and drops it once answered", () => {
    expect(replyDeadline({...lead, status: "snoozed"}, at("2026-10-21T09:00:00"))?.overdue).toBe(true);
    expect(replyDeadline({...lead, status: "done"}, at("2026-10-21T09:00:00"))).toBeNull();
  });

  it("covers an enquiry not yet linked to a host, and not a booked walkthrough or a listing", () => {
    expect(replyDeadline({...lead, type: "enquiry"})).not.toBeNull();
    expect(replyDeadline({...lead, type: "enquiry", sourceKind: "walkthroughBooking"})).toBeNull();
    expect(replyDeadline({...lead, type: "listing", sourceKind: "supplyIntakeRequest"})).toBeNull();
  });
});
