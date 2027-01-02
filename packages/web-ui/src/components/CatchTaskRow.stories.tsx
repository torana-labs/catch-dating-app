import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchTaskRow} from "./CatchTaskRow";
import {CatchSection} from "./CatchSection";

const meta = {
  title: "Web UI/CatchTaskRow",
  component: CatchTaskRow,
  args: {title: "3 messages to approve", onTap: () => undefined},
} satisfies Meta<typeof CatchTaskRow>;

export default meta;
type Story = StoryObj<typeof meta>;

const noop = () => undefined;

/** A task that opens, one done here by its button, and one being done. */
export const Contract: Story = {
  render: () => (
    <div style={{maxWidth: 420}}>
      <CatchSection title="Waiting">
        <CatchTaskRow onTap={noop} support="Lantern Lane Social, Moonmoth and 1 more" title="3 messages to approve" tone="warning" />
        <CatchTaskRow action={{label: "Try again", onPressed: noop}} title="Leads could not be loaded" tone="danger" />
        <CatchTaskRow action={{busy: true, label: "Done", onPressed: noop}} support="Reply · Today" title="Reply to their enquiry" tone="muted" />
      </CatchSection>
    </div>
  ),
};
