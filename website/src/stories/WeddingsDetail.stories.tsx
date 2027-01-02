import type {Meta, StoryObj} from "@storybook/react-vite";
import type {WeddingsDetailPageId} from "@content/weddingsPages";
import {marketingCaptures} from "../app/marketingCaptures";
import {WeddingsDetailPage} from "../features/weddings/ui/WeddingsDetailPage";

// The four pages under /weddings/, at a laptop's width; the visual check also
// renders each at a phone's.
const viewports = {
  weddingsDetailDesktop: {name: "Weddings pages · desktop 1280", styles: {width: "1280px", height: "900px"}, type: "desktop"},
} as const;

const meta = {
  title: "Marketing Website/Weddings pages",
  parameters: {
    layout: "fullscreen",
    a11y: {test: "error"},
    viewport: {options: viewports},
    catchRouteContract: {path: "design/website/routes.json"},
    catchComponentRegistry: {path: "design/website/components.json"},
  },
  globals: {viewport: {value: "weddingsDetailDesktop", isRotated: false}},
} satisfies Meta;
export default meta;
type Story = StoryObj<typeof meta>;

const page = (id: WeddingsDetailPageId) => <WeddingsDetailPage captures={marketingCaptures} page={id} />;

export const Guests: Story = {
  parameters: {
    catchRoute: {id: "weddings_guests", path: "/weddings/guests/", reviewStates: ["default"], stateCoverage: {storybook: ["default"], manual: []}},
    catchComponent: {id: "route_weddings_guests", routeIds: ["weddings_guests"], states: ["default"]},
  },
  render: () => page("guests"),
};
export const HotelsAndTransport: Story = {
  parameters: {
    catchRoute: {id: "weddings_transport", path: "/weddings/hotels-and-transport/", reviewStates: ["default"], stateCoverage: {storybook: ["default"], manual: []}},
    catchComponent: {id: "route_weddings_transport", routeIds: ["weddings_transport"], states: ["default"]},
  },
  render: () => page("transport"),
};
export const OnTheDay: Story = {
  parameters: {
    catchRoute: {id: "weddings_on_the_day", path: "/weddings/on-the-day/", reviewStates: ["default"], stateCoverage: {storybook: ["default"], manual: []}},
    catchComponent: {id: "route_weddings_on_the_day", routeIds: ["weddings_on_the_day"], states: ["default"]},
  },
  render: () => page("onTheDay"),
};
export const Privacy: Story = {
  parameters: {
    catchRoute: {id: "weddings_privacy", path: "/weddings/privacy/", reviewStates: ["default"], stateCoverage: {storybook: ["default"], manual: []}},
    catchComponent: {id: "route_weddings_privacy", routeIds: ["weddings_privacy"], states: ["default"]},
  },
  render: () => page("privacy"),
};
