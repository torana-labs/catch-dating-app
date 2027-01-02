import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchButton} from "./CatchButton";
import {CatchDialog} from "./CatchDialog";
import {CatchField} from "./CatchField";
import {CatchStack} from "./CatchStack";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchDialog",
  component: CatchDialog,
} satisfies Meta<typeof CatchDialog>;

export default meta;
type Story = StoryObj<typeof CatchDialog>;

/** catch.confirm_dialog on the web: a destructive confirmation with its message, open over the scrim. */
export const Contract: Story = {
  render: () => (
    <CatchDialog
      confirm={{label: "Ban account", onPressed: () => undefined, tone: "danger"}}
      message="They are signed out, and their phone and device cannot make a new account. The reporter hears the case was handled."
      onClose={() => undefined}
      open
      title="Ban this account?"
    />
  ),
};

/** A plain confirmation: a question, Cancel and the confirming action, with no message. */
export const Default: Story = {
  render: () => <CatchDialog confirm={{label: "Send now", onPressed: () => undefined}} onClose={() => undefined} open title="Send the update to 24 guests?" />,
};

/** A short form in the content recipe, with its action at the end. */
export const FormContent: Story = {
  render: () => (
    <CatchDialog
      actions={<CatchButton label="Create link" onPressed={() => undefined} />}
      closeLabel="Close"
      onClose={() => undefined}
      open
      recipe="content"
      title="Create invite link"
    >
      <CatchStack gap={16}>
        <CatchField onChanged={() => undefined} recipe="input" title="Name" value="Regulars" />
        <CatchField maxLines={3} onChanged={() => undefined} recipe="input" title="Note" value="For people who came last month." />
      </CatchStack>
    </CatchDialog>
  ),
};

/** The content recipe: page content too big for a dropdown, under a title with a close button. */
export const Content: Story = {
  render: () => (
    <CatchDialog closeLabel="Close" onClose={() => undefined} open recipe="content" subtitle="Driftwood Bay Runners" title="Sunday Social Run">
      <CatchText as="p" variant="body">Show this at the start. Sun 15 Nov · 6:15 AM, Carter Road promenade, Bandra West.</CatchText>
    </CatchDialog>
  ),
};
