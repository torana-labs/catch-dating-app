import {sampleTestRecords} from "../features/testRecords/api/testRecordsRepository";
import {TestRecordsScreen} from "../features/testRecords/ui/TestRecordsScreen";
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

export const TestRecordsRouteStory: Story = {
  name: "Test records",
  parameters: {
    catchComponent: {
      id: "route_test_records",
      states: ["suggested", "marked", "mark-a-phone"],
    },
  },
  render: () => <TestRecordsScreen controller={{data: sampleTestRecords(), loadState: "ready", loadError: null, saving: false, change: async () => true, retry: () => {}}} />,
};
