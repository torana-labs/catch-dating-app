import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {createQueryHarness} from "../../../shared/test/queryHarness";
import type {PartnerWordingGrant} from "../api/partnerRepository";
import {PartnerWordingWorkspace} from "./PartnerWordingWorkspace";

const api = vi.hoisted(() => ({readPartnerWording: vi.fn()}));
vi.mock("../api/partnerWording", () => api);
const grant: PartnerWordingGrant = {grantId: "grant-one", revision: 1, organizerId: "host", campaignId: "spring-launch",
  channel: "whatsapp", expiresAt: new Date(Date.now() + 86_400_000).toISOString()};
const writeText = vi.fn();
afterEach(cleanup);
beforeEach(() => {
  writeText.mockReset(); writeText.mockResolvedValue(undefined);
  Object.defineProperty(navigator, "clipboard", {configurable: true, value: {writeText}});
  api.readPartnerWording.mockReset();
  api.readPartnerWording.mockResolvedValue({...grant, assets: [{assetId: "words", kind: "cta", text: "Shall we talk?", validUntil: grant.expiresAt}]});
});
const show = (grants: PartnerWordingGrant[]) => render(<PartnerWordingWorkspace actorUid="partner" grants={grants} leads={[]}
  isCurrentSession={() => true} />, createQueryHarness());

it("opens a campaign's words and copies them exactly", async () => {
  show([grant]);
  expect(screen.getByText("Spring launch")).toBeTruthy();
  expect(screen.queryByText("Shall we talk?")).toBeNull();
  fireEvent.click(screen.getByRole("button", {name: "Read"}));
  await screen.findByText("Shall we talk?");
  fireEvent.click(screen.getByRole("button", {name: "Copy"}));
  await screen.findByRole("button", {name: "Copied"});
  expect(writeText).toHaveBeenCalledWith("Shall we talk?");
  fireEvent.click(screen.getByRole("button", {name: "Close"}));
  expect(screen.queryByText("Shall we talk?")).toBeNull();
});

it("says when copying is not allowed or the words could not load", async () => {
  writeText.mockRejectedValue(new Error("blocked"));
  show([grant]);
  fireEvent.click(screen.getByRole("button", {name: "Read"}));
  fireEvent.click(await screen.findByRole("button", {name: "Copy"}));
  expect(await screen.findByText(/Copying didn't work/u)).toBeTruthy();
  cleanup();
  api.readPartnerWording.mockRejectedValueOnce(new Error("offline"));
  show([grant]);
  fireEvent.click(screen.getByRole("button", {name: "Read"}));
  fireEvent.click(await screen.findByRole("button", {name: "Try again"}));
  await waitFor(() => expect(screen.getByText("Shall we talk?")).toBeTruthy());
});

it("takes no room when the partner has no wording", () => {
  expect(show([]).container.textContent).toBe("");
});
