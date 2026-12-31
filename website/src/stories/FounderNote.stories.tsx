import {expect, within} from "storybook/test";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchRoot} from "@catch/web-ui";
import {founderNoteCopy} from "@content/founder";
import {FounderNote} from "../features/marketing/ui/FounderNote";

// The layout only: a sample label and a dinner photo stand where the founder's own name and photo go. Neither is on the site.
const sample = {name: "Founder’s name", photo: "/assets/marketing/home-dinner.jpg"};

const meta = {
  title: "Marketing Website/Founder note",
  parameters: {
    layout: "fullscreen",
    catchComponentRegistry: {path: "design/website/components.json"},
    catchRouteContract: {path: "design/website/routes.json"},
  },
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

export const Supplied: Story = {
  parameters: {catchComponent: {id: "founder_note", routeIds: ["host", "about"], states: ["supplied"]}},
  render: () => <CatchRoot theme="day"><FounderNote id="founder" profile={sample} /></CatchRoot>,
  play: async ({canvasElement}) => {
    await expect(within(canvasElement).getByRole("heading", {name: founderNoteCopy.title})).toBeVisible();
  },
};
