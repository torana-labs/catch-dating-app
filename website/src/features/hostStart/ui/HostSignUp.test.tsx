import {cleanup, fireEvent, render, screen, waitFor, within} from "@testing-library/react";
import {CatchRoot} from "@catch/web-ui";
import {afterEach, beforeEach, describe, expect, it, vi} from "vitest";
import {hostStartCopy as copy} from "@content/hostStart";
import {WebsiteQueryProvider} from "../../../shared/query/queryClient";
import {provideSignInClient} from "../../account/model/signInClientContext";
import {signedInHintKey} from "../../account/model/signInModel";
import {hostedRunners, hostedSupper, hostStartSignIn, planResponse, razorpayFixtureLink, scriptedHostStart} from "../../../stories/fixtures/hostStart";
import {fixtureEventId, fixtureOrganizerId} from "../../../stories/fixtures/tryItCommands";
import {provideHostStartClient} from "../model/hostStartClientContext";
import {HostSignUp} from "./HostSignUp";

beforeEach(() => {
  window.localStorage.clear();
  vi.useFakeTimers({now: new Date("2026-12-31T10:00:00+05:30"), toFake: ["Date"]});
});
afterEach(() => {
  cleanup();
  vi.useRealTimers();
  vi.unstubAllGlobals();
});

function open(options: Parameters<typeof scriptedHostStart>[0] = {}, size: "compact" | "expanded" = "expanded") {
  const script = scriptedHostStart(options);
  render(<WebsiteQueryProvider><CatchRoot size={size} theme="day">
    {provideSignInClient(hostStartSignIn(), provideHostStartClient(script.client, <HostSignUp />))}
  </CatchRoot></WebsiteQueryProvider>);
  return script;
}
const type = (name: RegExp | string, value: string) => fireEvent.change(screen.getByLabelText(name), {target: {value}});
const press = (name: string) => fireEvent.click(screen.getByRole("button", {name}));

async function signIn() {
  type(new RegExp(copy.contact.phone, "u"), "98123 45678");
  press(copy.contact.send);
  fireEvent.change(await screen.findByLabelText(/Six-digit code sent to/u), {target: {value: "123456"}});
  press(copy.contact.verify);
}
async function pickFormat(label = "Social run") {
  const field = await screen.findByLabelText(new RegExp(`^${copy.details.format}`, "u"));
  const option = within(field).getByRole("option", {name: label}) as HTMLOptionElement;
  fireEvent.change(field, {target: {value: option.value}});
}

describe("signing up to host in the browser", () => {
  it("goes from the phone code to a page, Razorpay and a first private draft", async () => {
    const {commands, planned} = open();
    await signIn();
    await screen.findByText(copy.details.lead);
    // Nothing is sent until everything is filled in.
    press(copy.details.submit);
    expect(screen.getByText(copy.details.brandRequired)).toBeTruthy();
    expect(screen.getByText(copy.details.cityRequired)).toBeTruthy();
    expect(screen.getByText(copy.details.formatRequired)).toBeTruthy();
    expect(commands.calls).toHaveLength(0);

    type(new RegExp(copy.details.brand, "u"), "  Driftwood  Bay Runners ");
    type(/^City/u, "in-mh-mumbai");
    await pickFormat();
    press(copy.details.submit);
    await screen.findByText(copy.payments.lead);
    expect(commands.calls.map(({commandId, mode, input}) => ({commandId, mode, input}))).toEqual([
      {commandId: "workspace.ensure", mode: "preview", input: {organizerName: "Driftwood Bay Runners", marketId: "in-mh-mumbai"}},
      {commandId: "workspace.ensure", mode: "apply", input: {organizerName: "Driftwood Bay Runners", marketId: "in-mh-mumbai"}},
    ]);
    expect(commands.calls[1]!.idempotencyKey).toBe(commands.calls[0]!.idempotencyKey);

    fireEvent.click(await screen.findByRole("button", {name: copy.payments.skip}));
    type(new RegExp(copy.event.name, "u"), "Sunday Social Run");
    type(new RegExp(copy.event.date, "u"), "2027-01-03");
    type(new RegExp(copy.event.time, "u"), "06:30");
    press(copy.event.submit);
    await screen.findByText(copy.done.title);
    const input = {organizerId: fixtureOrganizerId, name: "Sunday Social Run", localDate: "2027-01-03", localStartTime: "06:30", activity: "socialRun"};
    expect(planned.map(({call, input: sent}) => ({call, input: sent}))).toEqual([{call: "preview", input}, {call: "save", input}]);
    expect(screen.getByRole("link", {name: copy.done.review}).getAttribute("href")).toBe(`/host/events/review/?eventId=${fixtureEventId}`);
    expect(screen.getByRole("link", {name: copy.done.home}).getAttribute("href")).toBe(`/host/home/?organizerId=${fixtureOrganizerId}`);
    expect(screen.getByRole("link", {name: "Download on the App Store"})).toBeTruthy();
    // The Host app in a browser stays hidden until its address is confirmed.
    expect(screen.queryByText(copy.app.open)).toBeNull();
  });

  it("opens Razorpay in a new tab from the first step, and keeps the page", async () => {
    const tab = {closed: false, opener: {}, close: vi.fn(), location: {replace: vi.fn()}};
    vi.stubGlobal("open", vi.fn(() => tab));
    window.localStorage.setItem(signedInHintKey, "1");
    open({organizers: [hostedRunners]});
    await pickFormat();
    press(copy.details.next);
    fireEvent.click(await screen.findByRole("button", {name: copy.payments.connect}));
    await screen.findByText(copy.payments.opened);
    expect(tab.location.replace).toHaveBeenCalledWith(razorpayFixtureLink);
    expect(tab.opener).toBeNull();
    expect(screen.getByRole("button", {name: copy.payments.next})).toBeTruthy();
  });

  it("leaves a link when the browser keeps the new tab closed", async () => {
    vi.stubGlobal("open", vi.fn(() => null));
    window.localStorage.setItem(signedInHintKey, "1");
    open({organizers: [hostedRunners]});
    await pickFormat();
    press(copy.details.next);
    fireEvent.click(await screen.findByRole("button", {name: copy.payments.connect}));
    expect((await screen.findByRole("link", {name: new RegExp(copy.payments.open, "u")})).getAttribute("href")).toBe(razorpayFixtureLink);
  });

  it("keeps the page an account already has, and makes no second one", async () => {
    window.localStorage.setItem(signedInHintKey, "1");
    const {commands} = open({organizers: [hostedRunners], payments: "ready"});
    await screen.findByText("Your page is Driftwood Bay Runners. What will you host next?");
    expect(screen.queryByLabelText(new RegExp(copy.details.brand, "u"))).toBeNull();
    await pickFormat("Dinner");
    press(copy.details.next);
    expect(await screen.findByText(copy.payments.ready)).toBeTruthy();
    expect(screen.queryByRole("button", {name: copy.payments.connect})).toBeNull();
    expect(commands.calls).toHaveLength(0);
  });

  it("asks which organizer when the account runs several, and doesn't offer a link to read", async () => {
    window.localStorage.setItem(signedInHintKey, "1");
    open({organizers: [hostedRunners, hostedSupper]});
    fireEvent.click(await screen.findByRole("button", {name: /Lantern Lane Supper Club/u}));
    fireEvent.click(await screen.findByRole("button", {name: copy.payments.skip}));
    await screen.findByText(copy.event.lead);
    expect(screen.queryByRole("button", {name: copy.event.useLink})).toBeNull();
    // The format was never asked for, so the event form does.
    expect(screen.getByLabelText(/^Format/u)).toBeTruthy();
  });

  it("reads the first event from a link, with the picked format put on the draft", async () => {
    window.localStorage.setItem(signedInHintKey, "1");
    const {commands, planned} = open({organizers: [hostedRunners]});
    await pickFormat();
    press(copy.details.next);
    fireEvent.click(await screen.findByRole("button", {name: copy.payments.skip}));
    press(copy.event.useLink);
    type(new RegExp(copy.event.link, "u"), "events.example/salt-air-social-run");
    press(copy.event.linkSubmit);
    fireEvent.click(await screen.findByRole("button", {name: /Salt Air Social Run/u}));
    fireEvent.click(await screen.findByRole("button", {name: copy.event.submit}));
    expect(await screen.findByText(copy.done.keep)).toBeTruthy();
    expect(commands.calls.at(-1)).toMatchObject({commandId: "event.import-from-link", mode: "apply"});
    expect(planned.at(-1)).toMatchObject({call: "save", input: {organizerId: fixtureOrganizerId, eventId: fixtureEventId, activity: "socialRun"}});
  });

  it("says why a draft was refused in the command's words, and sends the same key again", async () => {
    window.localStorage.setItem(signedInHintKey, "1");
    let tries = 0;
    const {planned} = open({organizers: [hostedRunners], plan: {previewEventPlan: async () => {
      tries += 1;
      return tries === 1 ? planResponse("refused", {reasons: ["start_in_past"], problems: [{reason: "start_in_past", fixes: [],
        message: "That start time has passed. Choose a later one."}]}) : planResponse("previewed");
    }}});
    await pickFormat();
    press(copy.details.next);
    fireEvent.click(await screen.findByRole("button", {name: copy.payments.skip}));
    type(new RegExp(copy.event.name, "u"), "Sunday Social Run");
    type(new RegExp(copy.event.date, "u"), "2026-12-30");
    type(new RegExp(copy.event.time, "u"), "06:30");
    press(copy.event.submit);
    // A passed day never leaves the page.
    expect(screen.getByText(copy.event.datePast)).toBeTruthy();
    expect(planned).toHaveLength(0);
    type(new RegExp(copy.event.date, "u"), "2026-12-31");
    press(copy.event.submit);
    expect(await screen.findByText("That start time has passed. Choose a later one.")).toBeTruthy();
    press(copy.event.submit);
    await screen.findByText(copy.done.title);
    expect(new Set(planned.map(({key}) => key)).size).toBe(1);
  });

  it("waits behind one button on a phone, where the store buttons come first", async () => {
    open({}, "compact");
    expect(screen.queryByLabelText(new RegExp(copy.contact.phone, "u"))).toBeNull();
    press(copy.card.open);
    expect(screen.getByLabelText(new RegExp(copy.contact.phone, "u"))).toBeTruthy();
    expect(screen.getByRole("link", {name: copy.card.homeLink}).getAttribute("href")).toBe("/host/home/");
  });

  it("offers to try again when the account can't be read", async () => {
    window.localStorage.setItem(signedInHintKey, "1");
    let tries = 0;
    const {client} = scriptedHostStart();
    render(<WebsiteQueryProvider><CatchRoot size="expanded" theme="day">{provideHostStartClient({...client, organizers: async () => {
      tries += 1;
      if (tries === 1) throw Object.assign(new Error("unavailable"), {code: "unavailable"});
      return [];
    }}, <HostSignUp />)}</CatchRoot></WebsiteQueryProvider>);
    expect((await screen.findByRole("alert")).textContent).toBe(copy.problems.offline);
    press(copy.problem.retry);
    await waitFor(() => expect(screen.getByText(copy.details.lead)).toBeTruthy());
  });
});
