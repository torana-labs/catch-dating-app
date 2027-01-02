import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchLinkRow} from "./CatchLinkRow";
import {CatchSection} from "./CatchSection";

const meta = {
  title: "Web UI/CatchLinkRow",
  component: CatchLinkRow,
  args: {title: "Organizer page", onTap: () => undefined},
} satisfies Meta<typeof CatchLinkRow>;

export default meta;
type Story = StoryObj<typeof meta>;

const noop = () => undefined;

/** Each part of the row: support, value, badge, icon, chosen, and one that can't open now. */
export const Contract: Story = {
  render: () => (
    <div style={{maxWidth: 420}}>
      <CatchSection title="Opens something">
        <CatchLinkRow onTap={noop} title="Organizer page" />
        <CatchLinkRow onTap={noop} support="Terms, partner credit and GST. Long words wrap and are never cut." title="Payments" value="On" />
        <CatchLinkRow badge={{label: "Overdue", tone: "danger"}} href="#bill" support="October" title="Lantern Lane Social" value="₹6,400" />
        <CatchLinkRow icon="people" onTap={noop} selected title="Open beside the list" />
        <CatchLinkRow onTap={null} support="It keeps its chevron" title="Can't open now" value="3" />
      </CatchSection>
    </div>
  ),
};
