import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render as renderInto, screen, waitFor} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {interpolateContent as fill} from "@content/interpolate";
import {tryItComeBackCopy as copy} from "@content/tryItDrafts";
import {fixtureCaller} from "../../../stories/fixtures/tryItCommands";
import {fixtureDrafts, scriptedDraftsClient} from "../../../stories/fixtures/tryItDrafts";
import {provideTryItDraftsClient} from "../controllers/useTryItDrafts";
import {draftsUrl, isUpcoming, keepDate, selfSendHref} from "../model/tryItDrafts";
import {TryItComeBack} from "./TryItFrame";

vi.mock("../../../shared/firebase/firebase", () => ({}));
afterEach(cleanup);

const phone = fixtureCaller.phoneNumber!;
const messageOn = {...fixtureDrafts, whatsapp: {link: true, reminder: true}};
function render(client: ReturnType<typeof scriptedDraftsClient>, caller: typeof fixtureCaller | null = fixtureCaller) {
  renderInto(<QueryClientProvider client={new QueryClient()}>{provideTryItDraftsClient(client, <TryItComeBack caller={caller} />)}</QueryClientProvider>);
}

describe("coming back to a try-it result", () => {
  it("says until when it is kept and, while our message is off, opens the visitor's own WhatsApp chat with the link", async () => {
    const client = scriptedDraftsClient();
    render(client);
    expect(await screen.findByText(fill(copy.keptUntil, {date: "30 January"}))).toBeTruthy();
    const link = screen.getByRole("link", {name: copy.send});
    const target = new URL(link.getAttribute("href")!);
    expect(`${target.origin}${target.pathname}`).toBe(`https://wa.me/${phone.slice(1)}`);
    expect(target.searchParams.get("text")).toContain(draftsUrl);
    expect(screen.getByText(copy.selfSend)).toBeTruthy();
    expect(screen.getByRole("link", {name: copy.open}).getAttribute("href")).toBe("/host/drafts/");
    expect(client.asked()).toBe(0);
  });

  it("sends it from our number once that is on, and only then promises a reminder", async () => {
    const client = scriptedDraftsClient(messageOn);
    render(client);
    fireEvent.click(await screen.findByRole("button", {name: copy.send}));
    expect(await screen.findByText(fill(copy.sent, {phone}))).toBeTruthy();
    expect(screen.getByText(copy.reminder)).toBeTruthy();
    fireEvent.click(screen.getByRole("button", {name: copy.send}));
    expect(client.asked()).toBe(1);
  });

  it.each(["failed", "stopped", "unavailable", new Error("offline")] as const)("falls back to the visitor's own WhatsApp when ours answers %s", async (answer) => {
    render(scriptedDraftsClient(messageOn, answer));
    fireEvent.click(await screen.findByRole("button", {name: copy.send}));
    expect(await screen.findByText(copy.failed)).toBeTruthy();
    expect(screen.getByRole("link", {name: copy.send}).getAttribute("href")).toBe(selfSendHref(phone));
    expect(screen.queryByText(copy.reminder)).toBeNull();
  });

  it("says a kept draft is not deleted, and shows no date it could not read", async () => {
    render(scriptedDraftsClient({...fixtureDrafts, deletesAt: null}));
    expect(await screen.findByText(copy.kept)).toBeTruthy();
    cleanup();
    render(scriptedDraftsClient(new Error("offline")));
    await waitFor(() => expect(screen.getByRole("link", {name: copy.send})).toBeTruthy());
    expect(screen.queryByText(/We keep it until/u)).toBeNull();
  });

  it("offers nothing without a confirmed phone", () => {
    render(scriptedDraftsClient(), null);
    expect(screen.queryByText(copy.title)).toBeNull();
  });
});

it("reads dates in the market's day", () => {
  expect(keepDate("2027-01-30T20:00:00.000Z")).toBe("31 January");
  expect(isUpcoming("2026-12-31", new Date("2026-12-31T17:00:00.000Z"))).toBe(true);
  expect(isUpcoming("2026-12-31", new Date("2026-12-31T19:00:00.000Z"))).toBe(false);
});
