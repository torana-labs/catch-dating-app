import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {cleanup, fireEvent, render as renderInto, screen, waitFor, within} from "@testing-library/react";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {askOutmoreCopy, askOutmoreEnabled} from "@content/askOutmore";
import {publishedLegalContent} from "@content/legal";
import {askOutmoreFormats, askOutmorePanelCopy as copy} from "@content/askOutmorePanel";
import {websiteCities} from "@content/markets";
import {provideAskOutmoreClient, type AskOutmoreClient} from "../controllers/useAskOutmoreController";
import {AskOutmoreBand} from "./AskOutmoreBand";

vi.mock("../../../shared/firebase/firebase", () => ({getWebsiteAppCheckToken: vi.fn(async () => "site-token")}));
vi.mock("../../../shared/site/siteTracking", () => ({slugForTracking: (value: string) => value, trackSiteCtaClick: vi.fn()}));

beforeEach(() => {
  window.localStorage.clear();
  // jsdom has no modal dialogs.
  HTMLDialogElement.prototype.showModal = function showModal() { this.open = true; };
  HTMLDialogElement.prototype.close = function close() { this.open = false; };
});
afterEach(cleanup);

const answered = {status: "answered", answer: "The fee stops at ₹10,000 a month.", reason: null,
  sources: [{path: "/pricing/#cap", page: "Pricing", heading: "Sell more, pay a smaller share."}]} as const;
const handover = (reason: string) => ({status: "handover", answer: null, sources: [], reason}) as Awaited<ReturnType<AskOutmoreClient>>;

async function open(client: AskOutmoreClient, path = "/pricing/") {
  renderInto(<QueryClientProvider client={new QueryClient()}>{provideAskOutmoreClient(client, <AskOutmoreBand enabled path={path} />)}</QueryClientProvider>);
  fireEvent.click(screen.getByRole("button", {name: askOutmoreCopy.band.button}));
  return screen.findByRole("form", {name: askOutmoreCopy.band.sheet});
}
const type = (text: string) => fireEvent.change(screen.getByRole("textbox", {name: new RegExp(copy.panel.field, "u")}), {target: {value: text}});
const send = () => fireEvent.click(screen.getByRole("button", {name: copy.panel.send}));
const whatsapp = () => new URL(screen.getByRole("link", {name: new RegExp(copy.handover.action, "u")}).getAttribute("href")!).searchParams.get("text");

describe("askOutmore", () => {
  it("is on by the owner's decision, and switched off no page shows it", () => {
    expect(askOutmoreEnabled).toBe(true);
    const {container} = renderInto(<AskOutmoreBand enabled={false} path="/host/" />);
    expect(container.innerHTML).toBe("");
  });

  it("loads the conversation only on the first press, and keeps it when the sheet closes", async () => {
    // No query client: the conversation would throw if it mounted with the page.
    const {container} = renderInto(<AskOutmoreBand enabled path="/pricing/" />);
    await import("./AskOutmorePanel");
    await new Promise((resolve) => setTimeout(resolve, 0));
    expect(container.querySelector("textarea, form")).toBeNull();
    cleanup();
    const form = await open(vi.fn());
    type("Is there a cap?");
    fireEvent.click(screen.getByRole("button", {name: copy.panel.send}));
    fireEvent(form.closest("dialog")!, new Event("cancel", {cancelable: true}));
    expect(form.isConnected).toBe(true);
  });

  it("is named in the privacy policy, with what is taken out, who reads it and how long it is kept", () => {
    const policy = JSON.stringify(publishedLegalContent.pages.privacy);
    const line = /Questions you ask on our website\.[^"]*/u.exec(policy)![0];
    expect(line).toMatch(/take out phone numbers and email addresses/u);
    expect(line).toMatch(/Anthropic, our AI provider/u);
    expect(line).toMatch(/for 90 days/u);
  });

  it("says it is an AI and how long questions are kept before anyone types", async () => {
    await open(vi.fn());
    expect(screen.getByText(/You’re talking to an AI/u).textContent).toMatch(/keep questions for 90 days/u);
    expect(screen.getByRole("link", {name: copy.panel.privacy}).getAttribute("href")).toBe("/privacy/");
    expect(screen.getByRole("link", {name: new RegExp("Connect it to your events", "u")}).getAttribute("href")).toBe("/product/ai-assistants/");
    send();
    expect(screen.getByText(copy.panel.required)).toBeTruthy();
  });

  it("answers with a link to the page it used, and sends the earlier question with the next", async () => {
    const client = vi.fn<AskOutmoreClient>(async () => ({...answered, sources: [...answered.sources]}));
    await open(client);
    type("Is there a cap?");
    send();
    expect(await screen.findByText(answered.answer)).toBeTruthy();
    expect(screen.getByRole("link", {name: /Pricing: Sell more/u}).getAttribute("href")).toBe("/pricing/#cap");
    type("And for venues?");
    send();
    await waitFor(() => expect(client).toHaveBeenCalledTimes(2));
    const [first, second] = client.mock.calls.map(([payload]) => payload);
    expect(first).toMatchObject({question: "Is there a cap?", path: "/pricing/"});
    expect(first.earlierQuestions).toBeUndefined();
    expect(second).toMatchObject({question: "And for venues?", earlierQuestions: ["Is there a cap?"], conversationId: first.conversationId});
    expect(second.requestId).not.toBe(first.requestId);
  });

  it("hands over to WhatsApp with the conversation, the city and the format filled in", async () => {
    const city = websiteCities.find((item) => item.status !== "paused")!;
    window.localStorage.setItem("catch_city_choice_v1", JSON.stringify({slug: city.slug, source: "picked"}));
    await open(vi.fn<AskOutmoreClient>(async () => handover("not_in_pages")), "/host/quiz-nights/");
    type("Do you rent out buzzers?");
    send();
    expect(await screen.findByText(copy.handover.reasons.not_in_pages)).toBeTruthy();
    const quiz = askOutmoreFormats.find(({id}) => id === "quiz-nights")!;
    expect(whatsapp()).toBe([copy.message.opening, "I asked: Do you rent out buzzers?", `City: ${city.label}`, `I host: ${quiz.label}`].join("\n"));
  });

  it("has words for every reason, and offers a person while it is off", async () => {
    await open(vi.fn<AskOutmoreClient>(async () => ({status: "off", answer: null, sources: [], reason: null})));
    fireEvent.click(screen.getByRole("button", {name: copy.suggestions.pricing[0]}));
    expect(await screen.findByText(copy.handover.reasons.unavailable)).toBeTruthy();
  });

  it("retries a question that didn't go through with the same request", async () => {
    const client = vi.fn<AskOutmoreClient>().mockRejectedValueOnce(new Error("offline")).mockResolvedValue({...answered, sources: [...answered.sources]});
    await open(client);
    type("Is there a cap?");
    send();
    fireEvent.click(await screen.findByRole("button", {name: copy.panel.retry}));
    expect(await screen.findByText(answered.answer)).toBeTruthy();
    expect(client.mock.calls[1][0].requestId).toBe(client.mock.calls[0][0].requestId);
  });

  it("keeps the conversation when the sheet is closed and opened again", async () => {
    await open(vi.fn<AskOutmoreClient>(async () => ({...answered, sources: [...answered.sources]})));
    type("Is there a cap?");
    send();
    await screen.findByText(answered.answer);
    fireEvent.keyDown(document.activeElement ?? document.body, {key: "Escape"});
    fireEvent.click(screen.getByRole("button", {name: askOutmoreCopy.band.button, hidden: true}));
    expect(within(document.body).getByText(answered.answer)).toBeTruthy();
  });
});
