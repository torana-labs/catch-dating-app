import type {Meta, StoryObj} from "@storybook/react-vite";
import type {RequestsController} from "../features/requests/controllers/useRequestsController";
import {RequestsScreen} from "../features/requests/ui/RequestsScreen";
import type {AssistantRequest} from "../shared/api/assistantRequestsApi";
import {noop} from "./adminRouteStoryKit";

const meta = {
  title: "Admin Dashboard/Requests",
  parameters: {catchComponentRegistry: {path: "design/admin/components.json"}},
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

const request = (letter: string, patch: Partial<AssistantRequest>): AssistantRequest => ({
  approvalId: `ap_${letter.repeat(24)}`, organizerId: null, agentName: "Example Assistant", commandId: "organizers.update",
  status: "pending", previewHash: letter.repeat(64), permission: "Correct records", guiPath: "/organizers",
  summary: {headline: "Correction to one organizer: Quayside Supper Club", lines: ["Description is now A supper club."]},
  rows: [{label: "Organizer", value: "sample-organizer-1"},
    {label: "Description", value: "A supper on the first Friday of each month, for up to 14 people. Bring nothing but an appetite; the menu changes with the market."},
    {label: "Reason", value: "The page left out how often they meet."}],
  requestedAt: "2026-12-23T08:00:00.000Z", approveBy: "2026-12-24T08:00:00.000Z", ...patch});
const rows = [request("a", {}), request("b", {permission: "Bills", guiPath: "/money",
  summary: {headline: "Reminder about one bill", lines: []}, rows: [{label: "Bill", value: "sample-bill-7"}]})];

const controller = (patch: object): RequestsController => ({
  requests: {data: rows, isError: false, refetch: noop}, rows, next: null, selected: null, position: null,
  approve: noop, decline: noop, isSaving: false, ...patch}) as unknown as RequestsController;

export const AssistantRequestStory: Story = {
  name: "One request",
  parameters: {catchComponent: {id: "route_requests", states: ["request-open", "list-only", "nothing-waiting", "load-error"]}},
  render: () => <RequestsScreen selectedId={rows[0]!.approvalId} onSelect={noop}
    controller={controller({selected: rows[0], next: rows[1], position: {index: 1, of: 2, previous: null, next: rows[1]!.approvalId}})} />,
};
export const AssistantRequestListStory: Story = {
  name: "The list",
  render: () => <RequestsScreen selectedId={null} onSelect={noop} controller={controller({})} />,
};
export const AssistantRequestsEmptyStory: Story = {
  name: "Nothing waiting",
  render: () => <RequestsScreen selectedId={null} onSelect={noop}
    controller={controller({requests: {data: [], isError: false, refetch: noop}, rows: []})} />,
};
export const AssistantRequestsErrorStory: Story = {
  name: "Could not load",
  render: () => <RequestsScreen selectedId={null} onSelect={noop}
    controller={controller({requests: {data: undefined, isError: true, refetch: noop}, rows: []})} />,
};
