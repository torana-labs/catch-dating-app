import type {Meta, StoryObj} from "@storybook/react-vite";
import type {WebAddress} from "../features/settings/api/webAddressesRepository";
import type {WebAddressesController} from "../features/settings/controllers/useWebAddressesController";
import {WebAddressesWorkspace} from "../features/settings/ui/WebAddressesWorkspace";

const meta = {
  title: "Admin Dashboard/Web addresses",
  parameters: {adminFrame: "pane", catchComponentRegistry: {path: "design/admin/components.json"}},
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

const asked = Date.parse("2026-12-20T09:30:00.000Z");
const base = {generation: 1, reviewState: "none" as const, reviewReason: null, suspensionReason: null, providerErrors: [],
  reservedAtMillis: asked, activatedAtMillis: null, lastCheckedAtMillis: asked};
const domains: WebAddress[] = [
  {...base, hostname: "www.harbor-payments.example", organizerId: "sample-one", organizerName: "Harbor Lane Runners",
    status: "verified", reviewState: "held", reviewReason: "Contains the word payments"},
  {...base, hostname: "www.paper-kites.example", organizerId: "sample-three", organizerName: "Paper Kites", status: "failed",
    providerErrors: ["The certificate could not be issued."]},
  {...base, hostname: "www.sunday-table.example", organizerId: "sample-four", organizerName: null, status: "suspended",
    activatedAtMillis: asked, suspensionReason: "A guest reported a page asking for card details."},
  {...base, hostname: "www.moonmoth.example", organizerId: "sample-two", organizerName: "Moonmoth", status: "active", activatedAtMillis: asked},
];
const controller = (query: object) => ({
  addresses: {data: undefined, isPending: false, isError: false, isSuccess: false, refetch: () => undefined, ...query},
  decide: async () => true, isSaving: false,
}) as unknown as WebAddressesController;

export const WebAddressesStory: Story = {
  name: "Organizers' web addresses",
  parameters: {catchComponent: {id: "workspace_web_addresses", states: ["held-failed-suspended-live", "empty", "load-error"]}},
  render: () => <WebAddressesWorkspace controller={controller({data: {domains}, isSuccess: true})} />,
};
export const WebAddressesEmptyStory: Story = {
  name: "Organizers' web addresses · none",
  render: () => <WebAddressesWorkspace controller={controller({data: {domains: []}, isSuccess: true})} />,
};
export const WebAddressesErrorStory: Story = {
  name: "Organizers' web addresses · could not load",
  render: () => <WebAddressesWorkspace controller={controller({isError: true})} />,
};
