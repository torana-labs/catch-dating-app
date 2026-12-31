import {describe, expect, it} from "vitest";
import {replyDeadline} from "./replyDeadline";

const at = (local: string) => Date.parse(`${local}+05:30`);
const lead = {replyDueAt: new Date(at("2026-10-20T12:30:00")).toISOString()};

describe("a reply deadline", () => {
  it("says when, then that it is late", () => {
    expect(replyDeadline(lead, at("2026-10-19T13:00:00"))).toMatchObject({overdue: false, soon: false});
    expect(replyDeadline(lead, at("2026-10-20T11:00:00"))).toMatchObject({overdue: false, soon: true});
    expect(replyDeadline(lead, at("2026-10-20T12:31:00"))).toMatchObject({overdue: true, soon: false});
    expect(replyDeadline(lead, at("2026-10-20T12:31:00"))?.text).toMatch(/20 Oct.*12:30/u);
  });

  it("is absent once answered, or when nobody waits for a reply", () => {
    expect(replyDeadline({replyDueAt: null})).toBeNull();
    expect(replyDeadline({})).toBeNull();
  });
});
