import {CatchAdminLoadBoundary, CatchEmptyState, CatchStack} from "@catch/web-ui";
import type {Meta, StoryObj} from "@storybook/react-vite";

const meta = {
  title: "Admin Dashboard/Loading, failed and empty",
  parameters: {catchComponentRegistry: {path: "design/admin/components.json"}},
} satisfies Meta;

export default meta;

const noop = () => undefined;

export const AdminLoadBoundaryStory: StoryObj<typeof meta> = {
  name: "Loading, failed and empty",
  parameters: {catchComponent: {id: "shared_admin_load_boundary", states: ["loading", "error-with-retry", "empty"]}},
  render: () => (
    <CatchStack gap={32}>
      <CatchAdminLoadBoundary state="loading" what="payment issues" rows={3} onRetry={noop}>{null}</CatchAdminLoadBoundary>
      <CatchAdminLoadBoundary state="error" what="payment issues" error="The server is busy. Try again in a minute." onRetry={noop}>{null}</CatchAdminLoadBoundary>
      <CatchAdminLoadBoundary state="ready" what="payment issues" onRetry={noop} empty={<CatchEmptyState title="No payment issues" kind="done" />}>{null}</CatchAdminLoadBoundary>
    </CatchStack>
  ),
};
