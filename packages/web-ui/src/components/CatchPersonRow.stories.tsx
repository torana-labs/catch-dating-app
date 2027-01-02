import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchPersonRow} from "./CatchPersonRow";
import {CatchSection} from "./CatchSection";

const meta = {
  title: "Web UI/CatchPersonRow",
  component: CatchPersonRow,
  args: {name: "Riya Sharma", onTap: () => undefined},
} satisfies Meta<typeof CatchPersonRow>;

export default meta;
type Story = StoryObj<typeof meta>;

const noop = () => undefined;

/** Someone to open, someone to read, someone with two things to do, and an organizer with a square picture. */
export const Contract: Story = {
  render: () => (
    <div style={{maxWidth: 420}}>
      <CatchSection title="People">
        <CatchPersonRow name="Riya Sharma" onTap={noop} support="Sales associate · Mumbai" value="2 days" />
        <CatchPersonRow badge={{label: "Switched off"}} name="Karan Mehta" support="Partner" />
        <CatchPersonRow
          action={{label: "Edit", onPressed: noop, semanticLabel: "Edit Kavya Rao"}}
          name="Kavya Rao"
          secondAction={{label: "Review", onPressed: noop, semanticLabel: "Review Kavya Rao"}}
          support="Founder · Main contact"
        />
        <CatchPersonRow name="Quayside Supper Club" onTap={noop} selected square support="The host that was kept" />
      </CatchSection>
    </div>
  ),
};
