import {expect, userEvent, waitFor, within} from "storybook/test";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {applyBrand} from "@content/brand";
import {hostStartCopy as copy} from "@content/hostStart";
import start from "@content/playbook/pages/host/start.json";
import {validatedPlaybookPage} from "@content/playbook/playbookContract";
import {marketingCaptures} from "../app/marketingCaptures";
import {provideSignInClient} from "../features/account/model/signInClientContext";
import {signedInHintKey} from "../features/account/model/signInModel";
import {provideHostStartClient} from "../features/hostStart/model/hostStartClientContext";
import {HostTrialStart} from "../features/hostStart/ui/HostTrialStart";
import {FoundingPlacesProvider} from "../features/marketing/controllers/useFoundingPlaces";
import {PlaybookPage} from "../features/playbook/ui/PlaybookPage";
import {CatchRoot} from "@catch/web-ui";
import {foundingPlacesFixture} from "./fixtures/foundingPlaces";
import {hostStartSignIn, scriptedHostStart} from "./fixtures/hostStart";

// The page lays out by the window's width, so each width is a viewport rather than a frame.
const viewports = {
  startDesktop: {name: "Trial page · desktop 1280", styles: {width: "1280px", height: "900px"}, type: "desktop"},
  startPhone: {name: "Trial page · phone 390", styles: {width: "390px", height: "844px"}, type: "mobile"},
} as const;
const at1280 = {globals: {viewport: {value: "startDesktop", isRotated: false}}};
const at390 = {globals: {viewport: {value: "startPhone", isRotated: false}}};

const meta = {
  title: "Marketing Website/Host start",
  parameters: {
    layout: "fullscreen",
    viewport: {options: viewports},
    catchComponentRegistry: {path: "design/website/components.json"},
    catchRouteContract: {path: "design/website/routes.json"},
  },
  // Each story signs up as a new visitor: the last one's sign-in is forgotten.
  beforeEach: () => window.localStorage.removeItem(signedInHintKey),
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

const page = applyBrand(validatedPlaybookPage(start));
const Start = () => provideSignInClient(hostStartSignIn(), provideHostStartClient(scriptedHostStart().client,
  <PlaybookPage captures={marketingCaptures} page={page} />));
const founding = () => <FoundingPlacesProvider value={foundingPlacesFixture}><Start /></FoundingPlacesProvider>;

/** Walks the sign-up as a host would, up to `step`. */
async function signUp(canvasElement: HTMLElement, step: "code" | "details" | "payments" | "event" | "done") {
  const card = within(within(canvasElement).getByRole("region", {name: copy.card.title}));
  const open = card.queryByRole("button", {name: copy.card.open});
  if (open) await userEvent.click(open);
  const phoneName = new RegExp(copy.contact.phone, "u");
  // The number field's country lane loads behind a read-only stand-in; type once it has.
  await waitFor(() => expect(card.getByLabelText(phoneName)).not.toHaveAttribute("readonly"));
  await userEvent.type(card.getByLabelText(phoneName), "9812345678");
  await userEvent.click(card.getByRole("button", {name: copy.contact.send}));
  const code = await card.findByLabelText(/^Six-digit code sent to/u);
  await userEvent.type(code, step === "code" ? "123" : "123456");
  if (step === "code") return;
  await userEvent.click(card.getByRole("button", {name: copy.contact.verify}));
  await card.findByText(copy.details.lead);
  if (step === "details") return;
  await userEvent.type(card.getByLabelText(new RegExp(copy.details.brand, "u")), "Driftwood Bay Runners");
  await userEvent.selectOptions(card.getByLabelText(/^City/u), "Mumbai");
  await userEvent.selectOptions(card.getByLabelText(/^Format/u), "Social run");
  await userEvent.click(card.getByRole("button", {name: copy.details.submit}));
  const next = await card.findByRole("button", {name: copy.payments.skip});
  if (step === "payments") return;
  await userEvent.click(next);
  await userEvent.type(await card.findByLabelText(new RegExp(copy.event.name, "u")), "Sunday Social Run");
  if (step === "event") return;
  await userEvent.type(card.getByLabelText(new RegExp(copy.event.date, "u")), "2030-01-06");
  await userEvent.type(card.getByLabelText(new RegExp(copy.event.time, "u")), "06:30");
  await userEvent.click(card.getByRole("button", {name: copy.event.submit}));
  await expect(await card.findByText(copy.done.title)).toBeVisible();
}
/** On a phone while places are open: the free days, then the store badges and the link. */
export const Start390: Story = {
  ...at390,
  name: "/host/start/ · 390",
  parameters: {catchComponent: {id: "host_trial_start", routeIds: ["host_start"], states: ["founding"]}},
  render: founding,
};

/** On a laptop with no place left anywhere: the standard trial and the QR code. */
export const Start1280: Story = {
  ...at1280,
  name: "/host/start/ · no places · 1280",
  parameters: {catchComponent: {id: "host_trial_start", routeIds: ["host_start"], states: ["standard"]}},
  render: () => <Start />,
};

/** The sign-up on a laptop, step by step. */
export const SignUpCode1280: Story = {
  ...at1280,
  name: "Sign-up · code · 1280",
  parameters: {catchComponent: {id: "host_sign_up", routeIds: ["host_start"], states: ["code"]}},
  render: founding,
  play: ({canvasElement}) => signUp(canvasElement, "code"),
};
export const SignUpDetails1280: Story = {
  ...at1280,
  name: "Sign-up · details · 1280",
  parameters: {catchComponent: {id: "host_sign_up", routeIds: ["host_start"], states: ["details"]}},
  render: founding,
  play: ({canvasElement}) => signUp(canvasElement, "details"),
};
export const SignUpPayments1280: Story = {
  ...at1280,
  name: "Sign-up · Razorpay first · 1280",
  parameters: {catchComponent: {id: "host_sign_up", routeIds: ["host_start"], states: ["payments"]}},
  render: founding,
  play: ({canvasElement}) => signUp(canvasElement, "payments"),
};
export const SignUpEvent1280: Story = {
  ...at1280,
  name: "Sign-up · first event · 1280",
  parameters: {catchComponent: {id: "host_sign_up", routeIds: ["host_start"], states: ["event"]}},
  render: founding,
  play: ({canvasElement}) => signUp(canvasElement, "event"),
};
export const SignUpDone1280: Story = {
  ...at1280,
  name: "Sign-up · draft saved · 1280",
  parameters: {catchComponent: {id: "host_sign_up", routeIds: ["host_start"], states: ["done"]}},
  render: founding,
  play: ({canvasElement}) => signUp(canvasElement, "done"),
};
/** The first event read from a public page: which of its events to bring over. */
export const SignUpLink1280: Story = {
  ...at1280,
  name: "Sign-up · event from a link · 1280",
  parameters: {catchComponent: {id: "host_new_event_form", routeIds: ["host_start"], states: ["link"]}},
  render: founding,
  play: async ({canvasElement}) => {
    await signUp(canvasElement, "event");
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getByRole("button", {name: copy.event.useLink}));
    await userEvent.type(canvas.getByLabelText(new RegExp(copy.event.link, "u")), "events.example/salt-air-social-run");
    await userEvent.click(canvas.getByRole("button", {name: copy.event.linkSubmit}));
    await expect(await canvas.findByRole("button", {name: /Salt Air Social Run/u})).toBeVisible();
  },
};
/** And on a phone, from the button under the store badges. */
export const SignUpDetails390: Story = {
  ...at390,
  name: "Sign-up · details · 390",
  parameters: {catchComponent: {id: "host_sign_up", routeIds: ["host_start"], states: ["details"]}},
  render: founding,
  play: ({canvasElement}) => signUp(canvasElement, "details"),
};
export const SignUpDone390: Story = {
  ...at390,
  name: "Sign-up · draft saved · 390",
  parameters: {catchComponent: {id: "host_sign_up", routeIds: ["host_start"], states: ["done"]}},
  render: founding,
  play: ({canvasElement}) => signUp(canvasElement, "done"),
};

/** As it will look once the Host app's browser address is confirmed (content/hostWebApp.ts). */
export const BrowserApp390: Story = {
  ...at390,
  name: "Host app in a browser, switched on · 390",
  parameters: {catchComponent: {id: "host_trial_start", routeIds: ["host_start"], states: ["browser-app"]}},
  render: () => (
    <CatchRoot theme="day">
      <HostTrialStart founding={{}} ground="coral" id="start" kicker="Free for 30 days" pageHref="/host/start/#start" title="Start your free trial."
        webAppOrigin="https://hosts.example.com" />
    </CatchRoot>
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("link", {name: copy.app.open})).toHaveAttribute("href", "https://hosts.example.com/");
    await expect(canvas.getByRole("link", {name: copy.app.signIn})).toHaveAttribute("href", "https://hosts.example.com/");
  },
};
