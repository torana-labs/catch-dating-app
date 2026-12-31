import type {Meta, StoryObj} from "@storybook/react-vite";
import {QueryClient, QueryClientProvider} from "@tanstack/react-query";
import {CatchRoot} from "@catch/web-ui";
import {expect, userEvent, within} from "storybook/test";
import hostDemo from "@content/playbook/pages/resources/host-demo.json";
import {DemoNightBand} from "../features/demoNight/ui/DemoNightBand";
import {provideDemoNightDeps} from "../features/demoNight/controllers/useDemoNightController";
import {demoNightSession} from "./fixtures/demoNight";
import {fixtureRehearsalUrl, nightPlanFixtures} from "./fixtures/nightPlanCommands";
import {scriptedTryItClient} from "./fixtures/tryItCommands";

const words = hostDemo.sections.find((section) => section.id === "now") as {title: string; kicker: string; lead: string};

/** The band as /host/demo/ draws it; every call is answered here. */
function Band({signedIn = true}: {signedIn?: boolean}) {
  const client = scriptedTryItClient({"night.plan": {preview: [nightPlanFixtures.previewed]}}, ...(signedIn ? [] : [null]));
  return (
    <QueryClientProvider client={new QueryClient()}>
      <CatchRoot theme="day">
        {provideDemoNightDeps({
          client,
          start: async () => ({sessionId: "demoSession0001", guestUrl: fixtureRehearsalUrl}),
          read: async () => demoNightSession({step: 1}),
          control: async () => demoNightSession({step: 2, revision: 1}),
        }, <DemoNightBand ground="paper" id="now" kicker={words.kicker} lead={words.lead} startHref="/host/start/" title={words.title} />)}
      </CatchRoot>
    </QueryClientProvider>
  );
}

const meta = {title: "Marketing Website/Tools/Demo nights", component: Band, parameters: {layout: "fullscreen"}} satisfies Meta<typeof Band>;
export default meta;
type Story = StoryObj<typeof meta>;

/** The three ready-made nights. */
export const Nights: Story = {
  parameters: {catchComponent: {id: "demo_night_band", routeIds: ["host_demo"], states: ["nights"]}},
};

/** The first time: a name, a city and a phone. */
export const Account: Story = {
  args: {signedIn: false},
  parameters: {catchComponent: {id: "demo_night_band", routeIds: ["host_demo"], states: ["account"]}},
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getByRole("button", {name: "Start the run"}));
    await expect(await canvas.findByRole("form")).toBeVisible();
  },
};

/** A running night: the code to join with, and the host's desk. */
export const Running: Story = {
  parameters: {catchComponent: {id: "demo_night_band", routeIds: ["host_demo"], states: ["running"]}},
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getByRole("button", {name: "Start the quiz"}));
    await expect(await canvas.findByText("1 of 4 guests checked in")).toBeVisible();
  },
};
