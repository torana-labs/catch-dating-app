import {sampleNotifySignups, type CityOpening} from "../features/notifySignups/api/notifySignupsRepository";
import type {NotifySignupsController} from "../features/notifySignups/controllers/useNotifySignupsController";
import {NotifySignupsScreen} from "../features/notifySignups/ui/NotifySignupsScreen";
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

const controller = (groupAt: number | null, blockedBy: CityOpening["blockedBy"] = null): NotifySignupsController => {
  const group = groupAt === null ? null : sampleNotifySignups(null).groups[groupAt]!;
  return {data: sampleNotifySignups(group, {blockedBy}), loadState: "ready", loadError: null, group, groupLoading: false, isWorking: false,
    open: () => {}, retry: () => {}, exportNumbers: async () => null, approve: async () => true};
};

export const NotifySignupsRouteStory: Story = {
  name: "Get notified",
  parameters: {
    catchComponent: {
      id: "route_notify_signups",
      states: ["by-city"],
    },
  },
  render: () => <NotifySignupsScreen controller={controller(null)} onExport={() => {}} />,
};

export const NotifySignupsCityOpenStory: Story = {
  name: "Get notified, a city that is open",
  parameters: {
    catchComponent: {
      id: "route_notify_signups",
      states: ["city-open"],
    },
  },
  render: () => <NotifySignupsScreen controller={controller(1)} onExport={() => {}} />,
};

export const NotifySignupsSwitchedOffStory: Story = {
  name: "Get notified, before the message is switched on",
  parameters: {
    catchComponent: {
      id: "route_notify_signups",
      states: ["city-switched-off"],
    },
  },
  render: () => <NotifySignupsScreen controller={controller(1, "switchedOff")} onExport={() => {}} />,
};
