import type {Meta, StoryObj} from "@storybook/react-vite";
import {LinkUnavailablePage} from "../features/linkUnavailable/ui/LinkUnavailablePage";
import {PageShell} from "../shared/site";

const meta = {
  title: "Marketing Website/Link unavailable",
  parameters: {
    catchComponentRegistry: {path: "design/website/components.json"},
    catchRouteContract: {path: "design/website/routes.json"},
    layout: "fullscreen",
  },
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

/** The page at a phone or laptop width: its container queries read the frame. */
function PageAt({width}: {width: 390 | 1280}) {
  return (
    <div style={{container: "catch-site / inline-size", margin: "0 auto", width}}>
      <PageShell><LinkUnavailablePage /></PageShell>
    </div>
  );
}

export const LinkUnavailable: Story = {
  name: "/link-unavailable/ · 1280",
  parameters: {
    catchComponent: {id: "route_link_unavailable", routeIds: ["link_unavailable"], states: ["default"]},
    catchRoute: {id: "link_unavailable", path: "/link-unavailable/", reviewStates: ["default"],
      stateCoverage: {storybook: ["default"], manual: []}},
  },
  render: () => <PageAt width={1280} />,
};

export const LinkUnavailable390: Story = {
  name: "/link-unavailable/ · 390",
  parameters: {
    catchComponent: {id: "route_link_unavailable", routeIds: ["link_unavailable"], states: ["default"]},
  },
  render: () => <PageAt width={390} />,
};
