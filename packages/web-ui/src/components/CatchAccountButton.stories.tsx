import type {Meta, StoryObj} from "@storybook/react-vite";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchAccountButton} from "./CatchAccountButton";
import {CatchSurface} from "./CatchSurface";
import {CatchStack} from "./CatchStack";

const meta = {
  title: "Web UI/CatchAccountButton",
  component: CatchAccountButton,
  args: {label: "Account, Aanya Mehta", name: "Aanya Mehta", onPressed: () => undefined},
} satisfies Meta<typeof CatchAccountButton>;

export default meta;
type Story = StoryObj<typeof meta>;

/** The top bar's signed-in account avatar, closed and with its menu open. */
export const Contract: Story = {
  render: (args) => (
    <StoryPage>
      <CatchSurface aria-label="Account button" as="section" block="band" padding="compact">
        <CatchStack direction="row" gap={8}>
          <CatchAccountButton {...args} />
          <CatchAccountButton {...args} expanded />
        </CatchStack>
      </CatchSurface>
    </StoryPage>
  ),
};
