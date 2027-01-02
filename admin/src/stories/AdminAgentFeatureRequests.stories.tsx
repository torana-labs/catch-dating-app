import type {Meta, StoryObj} from "@storybook/react-vite";
import type {AgentFeatureRequest} from "../features/settings/api/agentFeatureRequestsRepository";
import type {AgentFeatureRequestsController} from "../features/settings/controllers/useAgentFeatureRequests";
import {AgentFeatureRequestsWorkspace} from "../features/settings/ui/AgentFeatureRequestsWorkspace";

const meta = {
  title: "Admin Dashboard/Agent feature requests",
  parameters: {adminFrame: "pane", catchComponentRegistry: {path: "design/admin/components.json"}},
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

const requests: AgentFeatureRequest[] = [
  {featureRequestId: "a".repeat(64), organizerId: "org-one", organizerName: "Harbor Lane Runners", agentName: "Example Agent",
    request: "Run a chess ladder where players move up when they win, over eight weeks, with a table everyone can see.",
    eventKind: "chess ladder", fit: "partly", offered: "A game night with scores for one evening.", at: "2026-12-22T09:30:00.000Z"},
  {featureRequestId: "b".repeat(64), organizerId: "org-two", organizerName: "Example Dinner Club", agentName: "Sample Notes",
    request: "Print name badges for everyone who booked.", eventKind: null, fit: "nothing", offered: null, at: "2026-12-20T09:30:00.000Z"},
  {featureRequestId: "c".repeat(64), organizerId: "org-gone", organizerName: null, agentName: "Example Agent",
    request: "Let guests pick their own table.", eventKind: "dinner", fit: "declined", offered: "Seating made from what guests have in common.",
    at: "2026-12-18T09:30:00.000Z"},
];
const controller = (rows: AgentFeatureRequest[], query: object = {}) => ({
  requests: rows,
  pages: {isPending: false, isError: false, isSuccess: true, hasNextPage: false, isFetchingNextPage: false,
    refetch: () => undefined, fetchNextPage: () => undefined, ...query},
}) as unknown as AgentFeatureRequestsController;

export const AgentFeatureRequestsStory: Story = {
  name: "What agents couldn't do",
  parameters: {catchComponent: {id: "workspace_agent_feature_requests", states: ["requests", "empty", "load-error"]}},
  render: () => <AgentFeatureRequestsWorkspace controller={controller(requests, {hasNextPage: true})} />,
};
export const AgentFeatureRequestsEmptyStory: Story = {
  name: "What agents couldn't do · none",
  render: () => <AgentFeatureRequestsWorkspace controller={controller([])} />,
};
export const AgentFeatureRequestsErrorStory: Story = {
  name: "What agents couldn't do · could not load",
  render: () => <AgentFeatureRequestsWorkspace controller={controller([], {isError: true, isSuccess: false})} />,
};
