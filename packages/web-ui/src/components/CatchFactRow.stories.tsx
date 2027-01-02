import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchFactRow} from "./CatchFactRow";
import {CatchSection} from "./CatchSection";

const meta = {
  title: "Web UI/CatchFactRow",
  component: CatchFactRow,
  args: {label: "Paid on", value: "3 Nov"},
} satisfies Meta<typeof CatchFactRow>;

export default meta;
type Story = StoryObj<typeof meta>;

const noop = () => undefined;

/** A short value beside its label, a long one under it, a state, an action, and a value not known yet. */
export const Contract: Story = {
  render: () => (
    <div style={{maxWidth: 420}}>
      <CatchSection title="To read">
        <CatchFactRow label="Paid on" value="3 Nov" />
        <CatchFactRow label="Ticket sales" support="360 payments across 9 events" value="₹1,60,000" />
        <CatchFactRow label="Where" value="The Loft, 4 Hill Lane, near the old market, Indore 452001" />
        <CatchFactRow badge={{label: "Overdue", tone: "danger"}} label="Due" value="15 Nov" />
        <CatchFactRow action={{label: "Change", onPressed: noop}} label="Commission" support="On tickets" value="4.5%" />
        <CatchFactRow label="Invoice number" value={null} />
      </CatchSection>
    </div>
  ),
};
