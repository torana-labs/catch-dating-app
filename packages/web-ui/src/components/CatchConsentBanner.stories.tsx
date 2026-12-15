import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchConsentBanner} from "./CatchConsentBanner";

const meta = {
  title: "Web UI/CatchConsentBanner",
  component: CatchConsentBanner,
  args: {
    choices: [
      {label: "Essential only", onPressed: () => undefined},
      {label: "Allow analytics", onPressed: () => undefined},
      {label: "Allow analytics and marketing", onPressed: () => undefined},
    ],
    details: "Choose essential only, site analytics, or analytics and marketing measurement. You can change or withdraw your choice at any time from the footer.",
    detailsLabel: "Details",
    label: "Cookie choices",
    summary: "Choose which cookies the site can use. You can change this any time.",
  },
} satisfies Meta<typeof CatchConsentBanner>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["home", "host"];

/** The banner at the corner on wide pages; at phone size it docks to the bottom edge. */
export const States: Story = {
  parameters: {catchComponent: {id: "shared_marketing_consent_banner_shell", routeIds: storyRoutes, states: ["corner-card", "phone-sheet"]}},
  render: (args) => <CatchConsentBanner {...args} />,
};
