import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchFilePickerButton} from "./CatchFilePickerButton";
import {CatchStack} from "./CatchStack";
import {CatchIcon} from "./CatchIcon";

const meta = {
  title: "Web UI/CatchFilePickerButton",
  component: CatchFilePickerButton,
  args: {label: "Choose CSV", onChanged: () => undefined},
} satisfies Meta<typeof CatchFilePickerButton>;

export default meta;
type Story = StoryObj<typeof meta>;

export const Contract: Story = {
  render: (args) => (
    <CatchStack direction="row" gap={12} wrap>
      <CatchFilePickerButton {...args} />
      <CatchFilePickerButton {...args} label="With an icon" leading={<CatchIcon name="upload" size={16} />} />
      <CatchFilePickerButton {...args} label="Disabled" onChanged={null} />
    </CatchStack>
  ),
};
