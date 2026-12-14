import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import type {PropsWithChildren} from "react";
import {afterEach, expect, it, vi} from "vitest";
const api = vi.hoisted(() => ({get: vi.fn(), withdraw: vi.fn(), guestGet: vi.fn()}));
vi.mock("../../firebase", () => ({getEventWhatsappWithdrawal: api.get,
  withdrawEventWhatsapp: api.withdraw,
  getEventAssistanceGuestView: api.guestGet,
  submitEventAssistanceGuestChoice: vi.fn()}));
import {EventAssistancePage} from "./EventAssistancePage";
import {eventWhatsappMessagingCopy as copy} from "../../content/eventMessaging";
const credential = {linkId: "a".repeat(32), secret: "b".repeat(43)};
function setup() {
  api.guestGet.mockResolvedValue({status: "unavailable", reason: "eventClosed", serverTime: 1000});
  const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
  const wrapper = ({children}: PropsWithChildren) =>
    <QueryClientProvider client={client}>{children}</QueryClientProvider>;
  api.get.mockResolvedValue({outcome: "read", view: {serverTime: 1000,
    expiresAt: 100_000, revision: 1, preference: "enabled"}});
  api.withdraw.mockResolvedValue({outcome: "applied", view: {serverTime: 1001,
    expiresAt: 100_000, revision: 2, preference: "disabled"}});
  return {wrapper};
}
afterEach(() => { cleanup(); vi.clearAllMocks(); });

it("the closed event page retains WhatsApp withdrawal without granting new consent", async () => {
  const h = setup();
  render(<EventAssistancePage credential={credential} />, h);
  await screen.findByText("This update is unavailable");
  fireEvent.click(await screen.findByRole("button", {name: copy.turnOff}));
  await screen.findByText(copy.withdrawalSaved);
  expect(api.withdraw).toHaveBeenCalledExactlyOnceWith({...credential,
    expectedRevision: 1, requestId: expect.any(String)});
  expect(screen.queryByRole("button", {name: copy.turnOn})).toBeNull();
});

it("an unissued WhatsApp withdrawal grant hides the preference on the closed page", async () => {
  const h = setup();
  api.get.mockRejectedValue(Object.assign(new Error("Unavailable"), {code: "functions/not-found"}));
  render(<EventAssistancePage credential={credential} />, h);
  await screen.findByText("This update is unavailable");
  await waitFor(() => expect(api.get).toHaveBeenCalledWith(credential));
  await waitFor(() => expect(screen.queryByText(copy.title)).toBeNull());
  expect(screen.queryByRole("button", {name: copy.turnOff})).toBeNull();
  expect(screen.queryByRole("button", {name: copy.turnOn})).toBeNull();
  expect(api.withdraw).not.toHaveBeenCalled();
});
