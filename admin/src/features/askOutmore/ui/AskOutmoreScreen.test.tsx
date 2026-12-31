import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render, screen, waitFor} from "@testing-library/react";
import {afterEach, beforeEach, expect, it, vi} from "vitest";
import {sampleAskOutmorePage} from "../api/askOutmoreRepository";
import {useAskOutmoreController} from "../controllers/useAskOutmoreController";
import {AskOutmoreScreen} from "./AskOutmoreScreen";

const repository = vi.hoisted(() => ({listAskOutmoreQuestions: vi.fn()}));
vi.mock("../api/askOutmoreRepository", async (original) => ({...await original<object>(), ...repository}));

beforeEach(() => vi.clearAllMocks());
afterEach(cleanup);

const Harness = () => <AskOutmoreScreen controller={useAskOutmoreController()} />;
const draw = () => render(
  <QueryClientProvider client={new QueryClient({defaultOptions: {queries: {retry: false}}})}><Harness /></QueryClientProvider>);

it("opens on the questions no page answered, with the month's cost", async () => {
  repository.listAskOutmoreQuestions.mockImplementation(async (show) => sampleAskOutmorePage(show));
  draw();
  expect(await screen.findByText("Do you rent out buzzers for a quiz?")).toBeTruthy();
  expect(screen.getByText(/No page answers it/u)).toBeTruthy();
  expect(screen.queryByText("Is there a cap on the fee?")).toBeNull();
  expect(screen.getByText(/US\$0\.41 of US\$20\.00 spent this month/u)).toBeTruthy();
  fireEvent.click(screen.getByText("Answered"));
  expect(await screen.findByText("Is there a cap on the fee?")).toBeTruthy();
  expect(screen.getByText("Yes. The fee stops at ₹10,000 a month.")).toBeTruthy();
  expect(repository.listAskOutmoreQuestions).toHaveBeenLastCalledWith("answered", null);
});

it("loads the next page after the last one", async () => {
  const [first, second] = sampleAskOutmorePage("unanswered").questions;
  const page = sampleAskOutmorePage("unanswered");
  repository.listAskOutmoreQuestions.mockResolvedValueOnce({...page, questions: [first], nextCursor: first.questionId})
    .mockResolvedValueOnce({...page, questions: [second]});
  draw();
  fireEvent.click(await screen.findByRole("button", {name: "Show more"}));
  expect(await screen.findByText(second.question)).toBeTruthy();
  expect(repository.listAskOutmoreQuestions).toHaveBeenLastCalledWith("unanswered", first.questionId);
  expect(screen.queryByRole("button", {name: "Show more"})).toBeNull();
});

it("says when there is nothing, and when it could not load", async () => {
  repository.listAskOutmoreQuestions.mockResolvedValue({...sampleAskOutmorePage("all"), questions: []});
  draw();
  expect(await screen.findByText("Every question so far was answered from our pages.")).toBeTruthy();
  cleanup();
  repository.listAskOutmoreQuestions.mockRejectedValue(new Error("offline"));
  draw();
  expect(await screen.findByText("Questions could not be loaded")).toBeTruthy();
  fireEvent.click(screen.getByRole("button", {name: "Try again"}));
  await waitFor(() => expect(repository.listAskOutmoreQuestions).toHaveBeenCalledTimes(3));
});
