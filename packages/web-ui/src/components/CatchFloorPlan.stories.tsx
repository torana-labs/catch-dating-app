import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchSurface} from "./CatchSurface";
import {CatchFloorPlan} from "./CatchFloorPlan";
import {CatchStack} from "./CatchStack";

const meta = {
  title: "Web UI/CatchFloorPlan",
  component: CatchFloorPlan,
  args: {
    assignedLabel: "Your table",
    assignedUnitId: "t3",
    confirmedLabel: "Confirmed by the host",
    positions: [
      {id: "t1", left: 0.06, top: 0.08, width: 0.22, height: 0.28},
      {id: "t2", left: 0.38, top: 0.08, width: 0.22, height: 0.28},
      {id: "t3", left: 0.7, top: 0.08, width: 0.22, height: 0.28},
      {id: "bar", left: 0.06, top: 0.72, width: 0.56, height: 0.16},
      {id: "court", left: 0.68, top: 0.5, width: 0.26, height: 0.42},
      {id: "lounge", left: 0.06, top: 0.42, width: 0.4, height: 0.24},
    ],
    selfLabel: "You",
    subtitle: "Find your table when you arrive.",
    title: "Tonight's room",
    units: [
      {id: "t1", label: "Table 1", shape: "round"},
      {id: "t2", label: "Table 2", shape: "round"},
      {id: "t3", label: "Table 3", shape: "rect"},
      {id: "bar", label: "Bar", shape: "row"},
      {id: "court", label: "Court A", shape: "court"},
      {id: "lounge", label: "Lounge", shape: "zone"},
    ],
  },
} satisfies Meta<typeof CatchFloorPlan>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["event_runtime"];

/** Every unit shape, the guest's unit before and after the host confirms it. */
export const States: Story = {
  parameters: {catchComponent: {id: "shared_floor_plan", routeIds: storyRoutes, states: ["assigned", "confirmed", "every-shape"]}},
  render: (args) => (
    <CatchSurface aria-label="Floor plan" as="section" block="band" padding="compact">
      <CatchStack gap={32}>
        <CatchFloorPlan {...args} />
        <CatchFloorPlan {...args} confirmedUnitId="t3" title="Tonight's room, confirmed" />
      </CatchStack>
    </CatchSurface>
  ),
};
