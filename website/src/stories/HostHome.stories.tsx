import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, within} from "storybook/test";
import {hostHomeCopy as copy} from "@content/hostHome";
import {hostStartCopy} from "@content/hostStart";
import {HostHomeView} from "../features/hostHome/ui/HostHomePage";
import {provideHostStartClient} from "../features/hostStart/model/hostStartClientContext";
import {hostHomeFixture} from "./fixtures/hostHome";
import {hostedRunners, hostedSupper, scriptedHostStart} from "./fixtures/hostStart";

// A signed-in host's start page (no board; drawn from the system). Every name and number is synthetic.
const viewports = {
  homePhone: {name: "Your organizer · phone 390", styles: {width: "390px", height: "900px"}, type: "mobile"},
  homeDesktop: {name: "Your organizer · desktop 1280", styles: {width: "1280px", height: "900px"}, type: "desktop"},
} as const;
const desktop = {globals: {viewport: {value: "homeDesktop", isRotated: false}}};

const meta = {
  title: "Marketing Website/Your organizer",
  component: HostHomeView,
  parameters: {
    layout: "fullscreen",
    viewport: {options: viewports},
    catchComponentRegistry: {path: "design/website/components.json"},
    catchRouteContract: {path: "design/website/routes.json"},
  },
  globals: {viewport: {value: "homePhone", isRotated: false}},
  args: hostHomeFixture(),
  decorators: [(Story) => provideHostStartClient(scriptedHostStart().client, <Story />) as React.ReactElement],
} satisfies Meta<typeof HostHomeView>;
export default meta;
type Story = StoryObj<typeof meta>;

const states = ["signed-out", "loading", "ready", "new-organizer", "creating", "created", "browser-app", "several", "none", "failed"];

/** A running organizer: a draft to finish, two events coming up, a bill to pay. */
export const Ready: Story = {
  parameters: {
    catchRoute: {id: "host_home", path: "/host/home/", reviewStates: states, stateCoverage: {storybook: states, manual: []}},
  },
};
export const Ready1280: Story = {
  ...desktop,
  parameters: {
    catchComponent: {id: "host_home_view", routeIds: ["host_home"],
      states: ["signed-out", "loading", "ready", "new-organizer", "creating", "created", "browser-app", "several", "none", "failed"]},
  },
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: "Driftwood Bay Runners"})).toBeVisible();
    await expect(canvas.getByRole("button", {name: copy.create})).toBeEnabled();
    await expect(canvas.queryByRole("link", {name: copy.app.open})).toBeNull();
  },
};
/** Straight after sign-up: private, nothing published, Razorpay not started. */
export const NewOrganizer1280: Story = {...desktop, args: hostHomeFixture({upcoming: [], drafts: [], page: null, bill: false, payments: "none"})};
export const Creating1280: Story = {
  ...desktop,
  args: {...hostHomeFixture(), creating: true},
  play: async ({canvasElement}) => {
    await expect(within(canvasElement).getByRole("form", {name: hostStartCopy.event.another})).toBeVisible();
  },
};
export const Created: Story = {args: {...hostHomeFixture(), created: {eventId: "evtNew", name: "Sunday Social Run", localDate: "2027-01-10",
  localStartTime: "06:30", imported: false}}};
/** Once the Host app's browser address is confirmed (content/hostWebApp.ts). */
export const BrowserApp1280: Story = {
  ...desktop,
  args: {...hostHomeFixture(), webAppOrigin: "https://hosts.example.com"},
  play: async ({canvasElement}) => {
    await expect(within(canvasElement).getByRole("link", {name: copy.app.open})).toHaveAttribute("href", "https://hosts.example.com/");
  },
};
export const Several: Story = {args: {...hostHomeFixture(), organizers: [hostedRunners, hostedSupper]}};
export const SignedOut: Story = {args: {...hostHomeFixture(), phase: "signedOut", organizers: [], organizer: null}};
export const NoOrganizer: Story = {args: {...hostHomeFixture(), phase: "none", organizers: [], organizer: null}};
export const Loading: Story = {args: {...hostHomeFixture(), phase: "loading", organizers: [], organizer: null}};
export const Failed: Story = {args: {...hostHomeFixture(), phase: "failed", organizers: [], organizer: null}};
