import {brand} from "@catch/brand";
import {
  CatchAdminEntryLayout, CatchButton, CatchField, CatchLoadingIndicator, CatchPaneLayout, CatchText, CatchWorkspaceHeader,
} from "@catch/web-ui";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {noop} from "./adminRouteStoryKit";
import {AdminLoadingRows} from "../shared/ui/AdminLoadingRows";

const meta = {
  title: "Admin Dashboard/Entry pages",
  parameters: {
    catchComponentRegistry: {
      path: "design/admin/components.json",
    },
  },
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

export const AdminEntryLayoutStory: Story = {
  name: "Verification code",
  parameters: {
    catchComponent: {
      id: "shared_admin_entry_layout",
      states: ["panel"],
    },
  },
  render: () => (
    <CatchAdminEntryLayout>
      <CatchText as="h1" variant="title-top-bar">{brand.adminName}</CatchText>
      <CatchText as="p" tone="secondary" variant="body-small">Verification code sent to +91 90000 00000.</CatchText>
      <CatchField
        inputHint="000000"
        keyboardType="number"
        maxLength={6}
        onChanged={noop}
        recipe="input"
        title="Verification code"
        value=""
      />
      <CatchButton fill label="Verify and sign in" onPressed={noop} size="md" />
      <CatchButton fill label="Use another phone" onPressed={noop} size="md" variant="secondary" />
    </CatchAdminEntryLayout>
  ),
};

export const AdminEntryLayoutBusyStory: Story = {
  name: "Loading",
  parameters: {
    catchComponent: {
      id: "shared_admin_entry_layout",
      states: ["busy"],
    },
  },
  render: () => (
    <CatchAdminEntryLayout busy>
      <CatchLoadingIndicator label="Checking your access" />
    </CatchAdminEntryLayout>
  ),
};

export const AdminLoadingRowsStory: Story = {
  name: "List loading",
  parameters: {
    catchComponent: {
      id: "shared_admin_loading_rows",
      states: ["area", "list"],
    },
  },
  render: () => (
    <CatchPaneLayout
      detail={<AdminLoadingRows label="Loading a record" rows={2} />}
      main={<><CatchWorkspaceHeader title="Today" /><AdminLoadingRows label="Loading tasks" /></>}
      pattern="list-detail"
    />
  ),
};
