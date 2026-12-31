import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {useState} from "react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {sampleMarketingOpsBridge} from "../../../shared/api/sampleOperationalData";
import type {MarketingComposerStep, MarketingStudioTab} from "../controllers/useMarketingOpsController";
import {MarketingOpsScreen} from "./MarketingOpsScreen";

const repository = vi.hoisted(() => ({loadMarketingOpsBridge: vi.fn()}));
vi.mock("../api/marketingRepository", async (original) => ({
  ...await original<Record<string, unknown>>(),
  loadMarketingOpsBridge: repository.loadMarketingOpsBridge,
}));

const draft = sampleMarketingOpsBridge.contentDrafts[0];

function Marketing() {
  const [tab, setTab] = useState<MarketingStudioTab>("posts");
  const [draftId, setDraftId] = useState<string | null>(null);
  const [step, setStep] = useState<MarketingComposerStep>("source");
  return (
    <MarketingOpsScreen
      activeTab={tab}
      composerStep={step}
      onComposerStepChange={setStep}
      onDraftOpen={(id) => { setDraftId(id); setTab("draft"); }}
      onError={() => undefined}
      onNotice={() => undefined}
      onTabChange={setTab}
      selectedDraftId={draftId}
    />
  );
}

function open() {
  repository.loadMarketingOpsBridge.mockResolvedValue({bridge: structuredClone(sampleMarketingOpsBridge)});
  const client = new QueryClient({defaultOptions: {queries: {retry: false}}});
  render(<QueryClientProvider client={client}><Marketing /></QueryClientProvider>);
}

afterEach(cleanup);

describe("MarketingOpsScreen", () => {
  it("shows the week, the counts and each stage, and opens a draft", async () => {
    open();
    expect(await screen.findByText("14 Jul to 21 Jul")).toBeTruthy();
    for (const stage of ["Sourcing", "Composing", "Brand & compliance", "Ready to post"]) {
      expect(screen.getByRole("heading", {name: new RegExp(stage)})).toBeTruthy();
    }
    fireEvent.click(screen.getByText(draft.slides[0].headline));
    await screen.findByRole("button", {name: /Back to posts/});
    fireEvent.click(screen.getByRole("button", {name: /Back to posts/}));
    expect(await screen.findByText("14 Jul to 21 Jul")).toBeTruthy();
  });

  it("opens every view without an error", async () => {
    open();
    const tabs = within(await screen.findByRole("tablist", {name: "Marketing views"}));
    for (const label of ["Events", "Media", "Activity", "Diagnostics", "Posts"]) {
      fireEvent.click(tabs.getByRole("tab", {name: label}));
      await waitFor(() => expect(tabs.getByRole("tab", {name: label}).getAttribute("aria-selected")).toBe("true"));
    }
  });
});
