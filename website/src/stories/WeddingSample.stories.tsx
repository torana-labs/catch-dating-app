import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, userEvent, within} from "storybook/test";
import {weddingSampleCopy as copy} from "@content/weddingsSample";
import {WeddingSamplePage} from "../features/weddingSample/ui/WeddingSamplePage";

// The open sample wedding (/weddings/sample/) at a laptop's and a phone's
// width. Everything in it is made up, and it sends nothing.
const viewports = {
  samplePhone: {name: "Sample wedding · phone 390", styles: {width: "390px", height: "900px"}, type: "mobile"},
  sampleDesktop: {name: "Sample wedding · desktop 1280", styles: {width: "1280px", height: "900px"}, type: "desktop"},
} as const;
const phone = {viewport: {value: "samplePhone", isRotated: false}};
const desktop = {viewport: {value: "sampleDesktop", isRotated: false}};
const states = ["planner", "hotel", "phone"];

const meta = {
  title: "Marketing Website/Sample wedding",
  parameters: {
    layout: "fullscreen",
    a11y: {test: "error"},
    viewport: {options: viewports},
    catchRouteContract: {path: "design/website/routes.json"},
    catchComponentRegistry: {path: "design/website/components.json"},
  },
  globals: desktop,
  render: () => <WeddingSamplePage />,
} satisfies Meta;
export default meta;
type Story = StoryObj<typeof meta>;

/** It opens on the planner's Friday. */
export const Planner: Story = {
  parameters: {
    catchRoute: {id: "weddings_sample", path: "/weddings/sample/", reviewStates: states, stateCoverage: {storybook: states, manual: []}},
    catchComponent: {id: "route_weddings_sample", routeIds: ["weddings_sample"], states: ["planner"]},
  },
};

/** The same Friday from the hotel desk, with the first car on its way. */
export const HotelDesk: Story = {
  parameters: {catchComponent: {id: "route_weddings_sample", routeIds: ["weddings_sample"], states: ["hotel"]}},
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getByRole("tab", {name: copy.roles.hotel.label}));
    await expect(canvas.getByRole("heading", {name: copy.views.hotel.title})).toBeVisible();
  },
};

export const Phone: Story = {
  globals: phone,
  parameters: {catchComponent: {id: "route_weddings_sample", routeIds: ["weddings_sample"], states: ["phone"]}},
};
