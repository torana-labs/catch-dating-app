import type {Meta, StoryObj} from "@storybook/react-vite";
import type {AgentApp} from "../features/settings/api/agentAppsRepository";
import type {AgentAppsController} from "../features/settings/controllers/useAgentAppsController";
import {AgentAppsWorkspace} from "../features/settings/ui/AgentAppsWorkspace";

const meta = {
  title: "Admin Dashboard/Agent apps",
  parameters: {adminFrame: "pane", catchComponentRegistry: {path: "design/admin/components.json"}},
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

const apps: AgentApp[] = [
  {appKey: "https://notes.example.com", names: ["Sample Notes"], connections: 3, organizers: 2, lastActiveAt: "2026-12-20T09:30:00.000Z",
    block: {reason: "It kept guests' answers after organizers disconnected it.", blockedAt: "2026-12-21T09:30:00.000Z"}},
  {appKey: "https://agent.example.com", names: ["Example Agent"], connections: 14, organizers: 9, lastActiveAt: "2026-12-22T09:30:00.000Z",
    block: null},
  {appKey: "sampleapp://", names: ["Sample App"], connections: 2, organizers: 2, lastActiveAt: "2026-12-19T09:30:00.000Z", block: null},
  {appKey: "localhost sample helper", names: ["Sample Helper for Weekend Schedules"], connections: 1, organizers: 1,
    lastActiveAt: "2026-12-18T09:30:00.000Z", block: null},
];
const controller = (query: object) => ({
  apps: {data: undefined, isPending: false, isError: false, refetch: () => undefined, ...query},
  setBlock: async () => true, isSaving: false,
}) as unknown as AgentAppsController;

export const AgentAppsStory: Story = {
  name: "Organizers' agents",
  parameters: {catchComponent: {id: "workspace_agent_apps", states: ["used-and-blocked", "empty", "load-error"]}},
  render: () => <AgentAppsWorkspace controller={controller({data: {apps, truncated: false}})} />,
};
export const AgentAppsEmptyStory: Story = {
  name: "Organizers' agents · none",
  render: () => <AgentAppsWorkspace controller={controller({data: {apps: [], truncated: false}})} />,
};
export const AgentAppsErrorStory: Story = {
  name: "Organizers' agents · could not load",
  render: () => <AgentAppsWorkspace controller={controller({isError: true})} />,
};
