import {sampleStoppedDrafts} from "../features/stoppedDrafts/api/stoppedDraftsRepository";
import {StoppedDraftsScreen} from "../features/stoppedDrafts/ui/StoppedDraftsScreen";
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

export const StoppedDraftsRouteStory: Story = {
  name: "Stopped drafts",
  parameters: {
    catchComponent: {
      id: "route_stopped_drafts",
      states: ["told", "not-told", "opted-out"],
    },
  },
  render: () => <StoppedDraftsScreen controller={{filters: {includeClaimed: false, includeTest: false}, data: sampleStoppedDrafts(), loadState: "ready", loadError: null, toggle: () => {}, retry: () => {}}} />,
};
