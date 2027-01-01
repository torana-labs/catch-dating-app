import {sampleHostSources} from "../features/hostSources/api/hostSourcesRepository";
import {HostSourcesScreen} from "../features/hostSources/ui/HostSourcesScreen";
import type {Meta, StoryObj} from "@storybook/react-vite";

const meta = {
  title: "Admin Dashboard/Routes",
  parameters: {
    catchComponentRegistry: {
      path: "design/admin/components.json",
    },
  },
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

export const HostSourcesRouteStory: Story = {
  name: "Where hosts come from",
  parameters: {
    catchComponent: {
      id: "route_host_sources",
      states: ["by-page", "by-campaign"],
    },
  },
  render: () => <HostSourcesScreen controller={{range: "90d", includeTest: false, data: sampleHostSources(), loadState: "ready", loadError: null, setRange: () => {}, toggleTests: () => {}, retry: () => {}}} />,
};
