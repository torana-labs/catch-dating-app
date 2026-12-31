import {describe, expect, it} from "vitest";
import {assigneeLabel, followUpMoment, usualReplyLabel, whatsappUrl, workingTimeLabel} from "./leadReply";

describe("answering a lead", () => {
  it("opens WhatsApp on their number with the message typed in", () => {
    expect(whatsappUrl("+919812345678", "Hi Kavya & co?\nWhen suits?")).toBe(
      "https://wa.me/919812345678?text=Hi%20Kavya%20%26%20co%3F%0AWhen%20suits%3F");
  });

  it("says working time as people do", () => {
    expect([20, 60, 130, 840, 850].map(workingTimeLabel)).toEqual(["20 min", "1 hr", "2 hr 10 min", "14 hr", "14 hr"]);
    expect(usualReplyLabel({overdue: 0, weekCount: 3, weekMedianMinutes: 130})).toBe("usual reply 2 hr 10 min this week");
    expect(usualReplyLabel({overdue: 0, weekCount: 0, weekMedianMinutes: null})).toBeNull();
    expect(usualReplyLabel(null)).toBeNull();
  });

  it("follows up in the morning, or this evening when today's morning has gone", () => {
    const now = Date.parse("2026-11-02T10:00:00.000Z");
    expect(followUpMoment("2026-11-05", now)).toBe("2026-11-05T04:30:00.000Z");
    expect(followUpMoment("2026-11-02", now)).toBe("2026-11-02T12:30:00.000Z");
    expect(followUpMoment("2026-11-01", now)).toBeNull();
    expect(followUpMoment("", now)).toBeNull();
  });

  it("names who has it, never an account id", () => {
    expect(assigneeLabel({assigneeUid: null}, "me")).toBeNull();
    expect(assigneeLabel({assigneeUid: "me", assigneeName: "Riya Sharma"}, "me")).toBe("You");
    expect(assigneeLabel({assigneeUid: "x1", assigneeName: "Riya Sharma"}, "me")).toBe("Riya Sharma");
    expect(assigneeLabel({assigneeUid: "x1", assigneeName: null}, "me")).toBe("A teammate");
  });
});
