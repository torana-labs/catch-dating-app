import {beforeEach, expect, it} from "vitest";
import {eventEntryLink, invitedEntryId} from "./eventEntryLink";

const entry = "0123456789abcdef0123456789abcdef";
const other = "fedcba9876543210fedcba9876543210";
beforeEach(() => {
  window.sessionStorage.clear();
  window.history.replaceState(null, "", "/events/event/");
});

it("a link is remembered while the guest books, for that event only", () => {
  expect(invitedEntryId("event")).toBeNull();
  const link = new URL(eventEntryLink("event", entry));
  expect(link.pathname).toBe("/events/event/");
  window.history.replaceState(null, "", link.pathname + link.search);
  expect(invitedEntryId("event")).toBe(entry);
  window.history.replaceState(null, "", "/events/event/");
  expect(invitedEntryId("event")).toBe(entry);
  expect(invitedEntryId("another")).toBeNull();
});

it("a newer link wins, and a broken one changes nothing", () => {
  window.history.replaceState(null, "", `/events/event/?team=${entry}`);
  invitedEntryId("event");
  window.history.replaceState(null, "", "/events/event/?team=../../x");
  expect(invitedEntryId("event")).toBe(entry);
  window.history.replaceState(null, "", `/events/event/?team=${other}`);
  expect(invitedEntryId("event")).toBe(other);
});
