import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchConsentBanner} from "./CatchConsentBanner";

const meta = {
  title: "Web UI/CatchConsentBanner",
  component: CatchConsentBanner,
  args: {
    allow: {label: "Allow analytics and marketing", onPressed: () => undefined},
    reject: {label: "Reject", onPressed: () => undefined},
    customize: {
      label: "Customize",
      title: "Choose cookies",
      essential: "Essential cookies keep the site working and remember this choice. They are always on.",
      categories: [
        {id: "analytics", label: "Site analytics", description: "Analytics tags record the pages you visit and what you click."},
        {id: "marketing", label: "Marketing measurement", description: "Ad tags record the ad that brought you. Includes site analytics.",
          includes: "analytics"},
      ],
      selected: [],
      saveLabel: "Save choices",
      backLabel: "Back",
      onSave: () => undefined,
    },
    details: "Choose essential only, site analytics, or analytics and marketing measurement. You can change or withdraw your choice at any time from the footer.",
    detailsLabel: "Details",
    label: "Cookie choices",
    summary: "Allow cookies so we can see what's working on this site and which of our ads bring people here.",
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
