import {expect, fireEvent, within} from "storybook/test";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchRoot} from "@catch/web-ui";
import app from "@content/playbook/pages/resources/app.json";
import {AppLaunchNotice} from "../features/marketing/ui/AppLaunchNotice";

const labels = Object.fromEntries(app.sections.flatMap((section) => section.labels ?? []).map((label) => [label.key, label.text]));

const meta = {
  title: "Marketing Website/Shared/App launch notice",
  parameters: {
    catchComponentRegistry: {
      path: "design/website/components.json",
    },
    catchRouteContract: {
      path: "design/website/routes.json",
    },
  },
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

/** /app/'s form on its own: a WhatsApp number and a city for one message on launch, new plans only if ticked. */
export const AppLaunchNoticeForm: Story = {
  name: "/app/ launch notice",
  parameters: {layout: "fullscreen", catchComponent: {id: "app_launch_notice", routeIds: ["app_notify"], states: ["form"]}},
  render: () => (
    <CatchRoot theme="day">
      <AppLaunchNotice ground="paper" id="notify" kicker="Get notified" labels={labels} title="One message, the day it launches." />
    </CatchRoot>
  ),
};

/** New plans ticked: the form asks what they would go to. */
export const NewPlansTicked: Story = {
  name: "/app/ launch notice · new plans ticked",
  parameters: {layout: "fullscreen", catchComponent: {id: "app_launch_notice", routeIds: ["app_notify"], states: ["new-plans"]}},
  render: () => (
    <CatchRoot theme="day">
      <AppLaunchNotice ground="paper" id="notify" kicker="Get notified" labels={labels} title="One message, the day it launches." />
    </CatchRoot>
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    fireEvent.click(canvas.getByRole("checkbox"));
    await expect(canvas.getByRole("group", {name: labels.interests})).toBeVisible();
  },
};
