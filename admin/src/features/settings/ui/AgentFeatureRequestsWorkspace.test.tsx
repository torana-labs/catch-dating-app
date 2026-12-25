import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import type {AgentFeatureRequest} from "../api/agentFeatureRequestsRepository";
import {useAgentFeatureRequests} from "../controllers/useAgentFeatureRequests";
import {AgentFeatureRequestsWorkspace} from "./AgentFeatureRequestsWorkspace";

const repository = vi.hoisted(() => ({listAgentFeatureRequests: vi.fn()}));
vi.mock("../api/agentFeatureRequestsRepository", () => repository);

const ladder: AgentFeatureRequest = {featureRequestId: "a".repeat(64), organizerId: "org-one", organizerName: "Harbor Lane Runners",
  agentName: "Example Agent", request: "Run a chess ladder.", eventKind: "chess ladder", fit: "partly",
  offered: "A game night with scores.", at: "2026-12-22T09:30:00.000Z"};
const badges: AgentFeatureRequest = {...ladder, featureRequestId: "b".repeat(64), organizerName: null, request: "Print name badges.",
  eventKind: null, fit: "nothing", offered: null};

afterEach(cleanup);
beforeEach(() => vi.clearAllMocks());

function Harness({enabled}: {enabled: boolean}) {
  return <AgentFeatureRequestsWorkspace controller={useAgentFeatureRequests({enabled})} />;
}
const draw = (enabled = true) => render(
  <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}><Harness enabled={enabled} /></QueryClientProvider>,
);

it("shows each request with where it came from, then the next page", async () => {
  repository.listAgentFeatureRequests.mockResolvedValueOnce({requests: [ladder], nextCursor: ladder.featureRequestId})
    .mockResolvedValueOnce({requests: [badges], nextCursor: null});
  draw();
  expect(await screen.findByText("Run a chess ladder.")).toBeTruthy();
  expect(screen.getByText("Harbor Lane Runners · chess ladder")).toBeTruthy();
  expect(screen.getByText("Partly possible")).toBeTruthy();
  expect(screen.getByText("Offered instead: A game night with scores.")).toBeTruthy();
  expect(screen.getByText("Example Agent · 22 Dec")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Show more"}));
  expect(await screen.findByText("Print name badges.")).toBeTruthy();
  expect(screen.getByText("Organizer no longer listed")).toBeTruthy();
  expect(repository.listAgentFeatureRequests).toHaveBeenLastCalledWith(ladder.featureRequestId);
  expect(screen.queryByRole("button", {name: "Show more"})).toBeNull();
});

it("says when there are none and when the list fails", async () => {
  repository.listAgentFeatureRequests.mockResolvedValue({requests: [], nextCursor: null});
  draw();
  expect(await screen.findByText("No agent has reported anything yet.")).toBeTruthy();
  cleanup();
  repository.listAgentFeatureRequests.mockRejectedValue(new Error("offline"));
  draw();
  expect(await screen.findByText("Requests couldn't be loaded")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Try again"}));
  await waitFor(() => expect(repository.listAgentFeatureRequests).toHaveBeenCalledTimes(3));
});

it("asks for nothing when the person isn't the Owner", () => {
  draw(false);
  expect(repository.listAgentFeatureRequests).not.toHaveBeenCalled();
});
