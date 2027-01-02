import type {Meta, StoryObj} from "@storybook/react-vite";
import type {MessagingStopsController} from "../features/settings/controllers/useMessagingStopsController";
import {MessagingStopsWorkspace} from "../features/settings/ui/MessagingStopsWorkspace";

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

const storyStops: MessagingStopsController = {
  stops: {channels: ["whatsapp"], updatedAtMillis: Date.parse("2026-12-28T09:30:00.000Z"),
    updatedByUid: "sample-owner"},
  loadState: "ready", refresh: () => undefined, isSaving: false, canEdit: true, save: async () => true,
};

export const MessagingStopsWorkspaceStory: Story = {
  name: "Settings · Messages",
  parameters: {adminFrame: "pane", 
    catchComponent: {id: "workspace_messaging_stops", states: ["one-stopped", "support-reads"]},
  },
  render: () => <MessagingStopsWorkspace settings={storyStops} />,
};
