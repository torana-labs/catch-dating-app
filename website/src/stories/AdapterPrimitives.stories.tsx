import type {Meta, StoryObj} from "@storybook/react-vite";
import {MarketingConsentBanner} from "../features/marketing/ui/MarketingConsentBanner";

const meta = {
  title: "Marketing Website/Shared/Adapters",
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

export const MarketingConsentBannerAdapterStory: Story = {
  name: "Marketing consent adapter",
  parameters: {
    catchComponent: {
      id: "marketing_consent_banner_adapter",
      routeIds: ["home", "host", "claim", "claim_lookup", "not_found", "organizer_search", "organizer_listing_canonical", "organizer_listing_legacy"],
      states: ["app-shell-consent-state"],
    },
  },
  render: () => <MarketingConsentBanner />,
};
