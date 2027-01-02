import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, render, screen, within} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import type {SalesFunnelReport, SalesOutreachReport} from "../api/salesFunnelRepository";
import {replyRate} from "../model/salesReplyRates";

const report = vi.hoisted(() => ({current: null as unknown}));
vi.mock("../api/salesFunnelRepository", () => ({getSalesFunnelReport: async () => report.current}));
vi.mock("../../../shared/api/dataMode", () => ({dataMode: () => "live"}));
const {renderSalesFunnelWorkspace} = await import("./SalesFunnelWorkspace");

const since = "2026-12-01T00:00:00.000Z";
const outreach: SalesOutreachReport = {attribution: "reply_before_next_send", sends: 12, replied: 4, sendsWithoutDraft: 1,
  byChannel: [{key: "instagram_dm", sends: 10, replied: 4}, {key: "email", sends: 2, replied: 0}],
  byRecipientType: [{key: "organizer_account", sends: 12, replied: 4}],
  byCopyFeature: [
    {slot: "capability", templateId: "tpl-forms", templateText: "Forms that sort applicants for you.", sends: 9, replied: 3},
    {slot: "reference", templateId: null, templateText: null, sends: 3, replied: 1}]};
const base: SalesFunnelReport = {schemaVersion: 1, asOf: "2026-12-20T00:00:00.000Z", since,
  coverage: "complete_bounded_snapshot", activeHosts: 3, opportunities: 2, hostsWithOpportunities: 2, stages: [],
  overdueOpportunities: 0, hostsWithOverdueOpportunities: 0, opportunitiesMissingNextStep: 0, openObligations: 0,
  overdueObligations: 0, heldHosts: 0, duplicateReviewHosts: 0, excludedArchivedOrRestrictedHosts: 0, movementEvents: 0,
  revenueStatus: "not_calculated", lifecycle: [{stage: "claimed", hosts: 1}], outreach};

function show(value: SalesFunnelReport) {
  report.current = value;
  render(<QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}>
    {renderSalesFunnelWorkspace("staff-1")}
  </QueryClientProvider>);
}

describe("reply rates in the company pipeline", () => {
  afterEach(cleanup);

  it("shows a rate only from enough sends", () => {
    expect(replyRate(10, 4)).toBe("40%");
    expect(replyRate(4, 4)).toBe("Too few");
  });

  it("lists replies by channel, recipient and copy feature", async () => {
    show(base);
    expect(await screen.findByText(/12 messages sent since .* · 4 replied \(33%\)/u)).toBeTruthy();
    const channels = screen.getByRole("table", {name: "Replies by channel"});
    expect(within(channels).getByText("Instagram DM")).toBeTruthy();
    expect(within(channels).getByText("40%")).toBeTruthy();
    expect(within(channels).getByText("Too few")).toBeTruthy();
    const copy = screen.getByRole("table", {name: "Replies by line in the message"});
    expect(within(copy).getByText(/Forms that sort applicants for you\./u)).toBeTruthy();
    expect(within(copy).getByText("Reference: written for each host")).toBeTruthy();
    expect(screen.getByText(/1 message has no readable draft/u)).toBeTruthy();
  });

  it("says plainly when nothing was sent, and older reports show no reply section", async () => {
    show({...base, outreach: {...outreach, sends: 0, replied: 0, byChannel: [], byRecipientType: [], byCopyFeature: []}});
    expect(await screen.findByText(/No messages marked as sent since/u)).toBeTruthy();
    cleanup();
    const {outreach: _omitted, ...older} = base;
    void _omitted;
    show(older);
    await screen.findByRole("table", {name: /Hosts on/u});
    expect(screen.queryByText(/messages sent since/u)).toBeNull();
  });
});
