import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchSurface} from "./CatchSurface";
import {CatchRouteTrace} from "./CatchRouteTrace";
import {CatchStack} from "./CatchStack";

const loop = [
  {latitude: 19.054, longitude: 72.822}, {latitude: 19.058, longitude: 72.826}, {latitude: 19.064, longitude: 72.828},
  {latitude: 19.068, longitude: 72.832}, {latitude: 19.063, longitude: 72.838}, {latitude: 19.056, longitude: 72.834},
];

const meta = {
  title: "Web UI/CatchRouteTrace",
  component: CatchRouteTrace,
  args: {ariaLabel: "Tonight's route", help: "Your dot moves as the host shares the group's position.", marker: loop[2], path: loop},
} satisfies Meta<typeof CatchRouteTrace>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["event_runtime", "event_rehearsal"];

/** The route with the guest's dot, and the route before a position arrives. */
export const States: Story = {
  parameters: {catchComponent: {id: "shared_route_trace", routeIds: storyRoutes, states: ["with-marker", "route-only"]}},
  render: (args) => (
    <CatchSurface aria-label="Route" as="section" block="band" padding="compact">
      <CatchStack gap={32}>
        <CatchRouteTrace {...args} />
        <CatchRouteTrace {...args} help="Your position shows once the run starts." marker={null} />
      </CatchStack>
    </CatchSurface>
  ),
};
