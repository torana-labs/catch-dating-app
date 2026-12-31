import {phoneCodeCopy} from "@content/phoneField";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {useState} from "react";
import {expect, userEvent, waitFor, within} from "storybook/test";
import {walkthroughBookingCopy as copy} from "@content/walkthroughBooking";
import {signInCopy} from "../content/account";
import {provideSignInClient} from "../features/account/model/signInClientContext";
import walkthroughPage from "@content/playbook/pages/host/walkthrough.json";
import type {PlaybookLeadForm} from "@content/playbook/playbookContract";
import {walkthroughBookingNode} from "../features/walkthroughs/ui/WalkthroughBooking";
import {provideWalkthroughDeps, type WalkthroughDeps} from "../features/walkthroughs/model/walkthroughClientContext";
import {WalkthroughManagePage} from "../features/walkthroughs/ui/WalkthroughManagePage";
import {PageShell} from "../shared/site";
import {
  scriptedSignInClient,
  scriptedWalkthroughClient,
  walkthroughBookingClosed,
  walkthroughFixtureBookingId,
  walkthroughFixtureToken,
  walkthroughManagedFor,
  walkthroughNoSlots,
  walkthroughOpenSlots,
  walkthroughRefusal,
  walkthroughSlotsAfterTaken,
} from "./fixtures/walkthroughBooking";

const meta = {
  title: "Marketing Website/Walkthrough booking",
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

/** The walkthrough page's request form, as its JSON writes it; the picker takes its field labels and id. */
const form = walkthroughPage.sections.flatMap((section) => "leadForm" in section && section.leadForm ? [section.leadForm as PlaybookLeadForm] : [])[0]!;
const fallback = <p>The page’s request form stands here.</p>;

function BookingAt({width, deps}: {width: 360 | 560; deps: () => WalkthroughDeps}) {
  return (
    <div style={{container: "catch-site / inline-size", margin: "0 auto", width}}>
      <PageShell>
        {provideWalkthroughDeps(deps(), walkthroughBookingNode({form, pageId: "host_walkthrough", sectionId: "book", fallback}))}
      </PageShell>
    </div>
  );
}

async function pick(canvasElement: HTMLElement, day: string, time: string) {
  const canvas = within(canvasElement);
  await userEvent.click(within(await canvas.findByRole("radiogroup", {name: copy.day})).getByRole("radio", {name: day}));
  await userEvent.click(within(canvas.getByRole("radiogroup", {name: copy.time})).getByRole("radio", {name: time}));
}

async function details(canvasElement: HTMLElement) {
  const canvas = within(canvasElement);
  await userEvent.click(canvas.getByRole("button", {name: copy.continue}));
  await userEvent.type(await canvas.findByRole("textbox", {name: /Your name/u}), "Asha Rivera");
  await userEvent.type(canvas.getByRole("textbox", {name: /Organization/u}), "Harbour Lane Studio");
  await userEvent.type(canvas.getByRole("textbox", {name: /What you run/u}), "Pottery evenings");
}

/**
 * Signing in from the details step, in a real browser, to the booking. The
 * sign-in sheet's code form sits under the details form's button; a code
 * form nested in the page's form never reached React (the browser stops a
 * nested form's submit at the outer form) and "Text me a code" reloaded the
 * page instead. A failed send, a wrong code and an expired code each say so,
 * and the chosen time and the typed details survive them.
 */
function SignInAndBook() {
  const [{walkthrough, signIn}] = useState(() => {
    const scripted = scriptedWalkthroughClient({caller: null});
    const sheet = scriptedSignInClient({sends: ["fails", "ok"], onSignedIn: () => scripted.signIn()});
    (window as {walkthroughSignInStory?: unknown}).walkthroughSignInStory = {calls: scripted.calls, sent: sheet.sent};
    return {walkthrough: {client: scripted.client, timeZone: "Asia/Kolkata"}, signIn: sheet};
  });
  return (
    <div style={{container: "catch-site / inline-size", margin: "0 auto", width: 360}}>
      <PageShell>
        {provideSignInClient(signIn, provideWalkthroughDeps(walkthrough,
          walkthroughBookingNode({form, pageId: "host_walkthrough", sectionId: "book", fallback})))}
      </PageShell>
    </div>
  );
}

export const SignInAndBook360: Story = {
  name: "Sign in from the details step and book · 360",
  render: () => <SignInAndBook />,
  play: async ({canvasElement}) => {
    const page = within(canvasElement.ownerDocument.body);
    const marker = Symbol.for("walkthrough-sign-in-same-document");
    (window as unknown as Record<symbol, boolean>)[marker] = true;
    await pick(canvasElement, "Tue 24 Nov", "11:00 AM");
    await details(canvasElement);
    await userEvent.click(within(canvasElement).getByRole("button", {name: copy.phone.confirmAndBook}));
    const sheet = within(await page.findByRole("dialog", {name: signInCopy.title}));
    // The number field's country lane loads lazily behind a read-only stand-in; type once it has.
    const phoneName = new RegExp(signInCopy.phone, "u");
    await waitFor(() => expect(sheet.getByRole("textbox", {name: phoneName})).not.toHaveAttribute("readonly"));
    const number = sheet.getByRole("textbox", {name: phoneName});
    await userEvent.type(number, "9800000001");
    await expect(number).toHaveValue("9800000001");

    // A send that fails says so, and nothing typed is lost.
    await userEvent.click(sheet.getByRole("button", {name: signInCopy.sendCode}));
    await expect(await sheet.findByText(phoneCodeCopy.tooManyRequests)).toBeInTheDocument();
    await expect((window as unknown as Record<symbol, boolean>)[marker]).toBe(true);
    await expect(within(canvasElement).getByRole("textbox", {name: /Your name/u})).toHaveValue("Asha Rivera");

    // The next send opens the code step.
    await userEvent.click(sheet.getByRole("button", {name: signInCopy.sendCode}));
    const code = await sheet.findByRole("textbox", {name: signInCopy.code});
    await userEvent.type(code, "111111");
    await userEvent.click(sheet.getByRole("button", {name: signInCopy.verify}));
    await expect(await sheet.findByText(phoneCodeCopy.invalidCode)).toBeInTheDocument();

    // An expired code says so and asks for a new one.
    await userEvent.clear(sheet.getByRole("textbox", {name: signInCopy.code}));
    await userEvent.type(sheet.getByRole("textbox", {name: signInCopy.code}), "000000");
    await userEvent.click(sheet.getByRole("button", {name: signInCopy.verify}));
    await expect(await sheet.findByText(phoneCodeCopy.verificationExpired)).toBeInTheDocument();

    // A new code, entered right, books the chosen time with the typed details.
    await userEvent.click(sheet.getByRole("button", {name: phoneCodeCopy.resend}));
    await userEvent.type(await sheet.findByRole("textbox", {name: signInCopy.code}), "123456");
    await userEvent.click(sheet.getByRole("button", {name: signInCopy.verify}));
    await expect(await within(canvasElement).findByText(copy.done.next)).toBeInTheDocument();
    const story = (window as {walkthroughSignInStory?: {calls: {book: {name?: string; slotStartAt: string}[]}; sent: string[]}}).walkthroughSignInStory!;
    await expect(story.sent).toEqual(["+919800000001", "+919800000001", "+919800000001"]);
    await expect(story.calls.book).toHaveLength(1);
    await expect(story.calls.book[0]).toMatchObject({name: "Asha Rivera", slotStartAt: "2026-11-24T05:30:00.000Z"});
    await expect((window as unknown as Record<symbol, boolean>)[marker]).toBe(true);
  },
};

type Step = {name: string; deps: () => WalkthroughDeps; play?: (canvasElement: HTMLElement) => Promise<void>};

const steps: Record<string, Step> = {
  Pick: {name: "Open times by day", deps: () => ({client: scriptedWalkthroughClient().client, timeZone: "Asia/Kolkata"}),
    play: async (canvasElement) => {await pick(canvasElement, "Mon 23 Nov", "4:00 PM");}},
  Abroad: {name: "Open times for a visitor abroad", deps: () => ({client: scriptedWalkthroughClient().client, timeZone: "Europe/London"}),
    play: async (canvasElement) => {
      await pick(canvasElement, "Mon 23 Nov", "4:00 PM");
      await expect(within(canvasElement).getByText("That’s 10:30 AM your time (Europe/London).")).toBeInTheDocument();
    }},
  Details: {name: "Details and number", deps: () => ({client: scriptedWalkthroughClient({caller: null}).client, timeZone: "Asia/Kolkata"}),
    play: async (canvasElement) => {
      await pick(canvasElement, "Tue 24 Nov", "11:00 AM");
      await details(canvasElement);
    }},
  Booked: {name: "Booked", deps: () => ({client: scriptedWalkthroughClient().client, timeZone: "Asia/Kolkata"}),
    play: async (canvasElement) => {
      await pick(canvasElement, "Mon 23 Nov", "4:00 PM");
      await details(canvasElement);
      await userEvent.click(within(canvasElement).getByRole("button", {name: copy.phone.book}));
      await expect(await within(canvasElement).findByText(copy.done.next)).toBeInTheDocument();
    }},
  Taken: {name: "Time taken meanwhile", deps: () => {
    let taken = false;
    return {client: scriptedWalkthroughClient({
      slots: [() => taken ? walkthroughSlotsAfterTaken : walkthroughOpenSlots],
      book: [() => {taken = true; return walkthroughRefusal("already-exists", "slot_taken");}],
    }).client, timeZone: "Asia/Kolkata"};
  }, play: async (canvasElement) => {
    await pick(canvasElement, "Mon 23 Nov", "10:00 AM");
    await details(canvasElement);
    await userEvent.click(within(canvasElement).getByRole("button", {name: copy.phone.book}));
    await expect(await within(canvasElement).findByText(copy.problems.slotTaken)).toBeInTheDocument();
  }},
  Empty: {name: "No open time", deps: () => ({client: scriptedWalkthroughClient({slots: [walkthroughNoSlots]}).client})},
  Closed: {name: "Booking closed", deps: () => ({client: scriptedWalkthroughClient({slots: [walkthroughBookingClosed]}).client})},
};

const story = (step: Step, width: 360 | 560): Story => ({
  name: `${step.name} · ${width}`,
  render: () => <BookingAt deps={step.deps} width={width} />,
  ...(step.play ? {play: ({canvasElement}: {canvasElement: HTMLElement}) => step.play!(canvasElement)} : {}),
});

export const Pick560 = story(steps.Pick, 560);
export const Pick360 = story(steps.Pick, 360);
export const Abroad360 = story(steps.Abroad, 360);
export const Details360 = story(steps.Details, 360);
export const Booked560 = story(steps.Booked, 560);
export const Booked360 = story(steps.Booked, 360);
export const Taken360 = story(steps.Taken, 360);
export const Empty360 = story(steps.Empty, 360);
export const Closed360 = story(steps.Closed, 360);

/** The manage page's review states, as routes.json walkthrough_manage lists them. */
const manageStates = ["booked", "confirmed", "cancelled", "sign-in", "not-found"];
const manageRoute = {catchRoute: {id: "walkthrough_manage", path: "/start/walkthrough/manage/", reviewStates: manageStates,
  stateCoverage: {storybook: manageStates, manual: []}}};

function ManageAt({width, deps, hash = `#t=${walkthroughFixtureToken}`}: {width: 360 | 1280; deps: () => WalkthroughDeps; hash?: string}) {
  return (
    <div style={{container: "catch-site / inline-size", margin: "0 auto", width}}>
      {provideWalkthroughDeps(deps(), <WalkthroughManagePage hash={hash} search={`?booking=${walkthroughFixtureBookingId}`} />)}
    </div>
  );
}

const manage = (name: string, deps: () => WalkthroughDeps, width: 360 | 1280 = 360, hash?: string): Story => ({
  name: `Manage: ${name} · ${width}`,
  parameters: manageRoute,
  render: () => <ManageAt deps={deps} hash={hash} width={width} />,
});

/** The manage page as the confirmation's link opens it. */
export const Manage360 = manage("booked", () => ({client: scriptedWalkthroughClient().client, timeZone: "Asia/Kolkata"}));
export const ManageConfirmed1280 = manage("confirmed", () => ({client: scriptedWalkthroughClient({manage: [walkthroughManagedFor({confirmed: true})]}).client,
  timeZone: "Asia/Kolkata"}), 1280);
export const ManageCancelled360 = manage("cancelled", () => ({client: scriptedWalkthroughClient({manage: [
  walkthroughManagedFor({status: "cancelled", canChange: false})]}).client, timeZone: "Asia/Kolkata"}));
export const ManageSignIn360 = manage("sign-in", () => ({client: scriptedWalkthroughClient({manage: [
  walkthroughRefusal("permission-denied", "not_yours")]}).client}), 360, "");
export const ManageNotFound360 = manage("not-found", () => ({client: scriptedWalkthroughClient({manage: [
  walkthroughRefusal("not-found", "not_found")]}).client}));
