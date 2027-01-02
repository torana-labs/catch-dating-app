import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchStack} from "./CatchStack";
import {CatchLoadingIndicator} from "./CatchLoadingIndicator";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchLoadingIndicator",
  component: CatchLoadingIndicator,
} satisfies Meta<typeof CatchLoadingIndicator>;

export default meta;
type Story = StoryObj<typeof meta>;

function State({children, label}: {children: ReactNode; label: string}) {
  return (
    <CatchStack align="center" gap={8}>
      {children}
      <CatchText tone="secondary" variant="body-meta">{label}</CatchText>
    </CatchStack>
  );
}

function States() {
  return (
    <CatchStack direction="row" gap={28} wrap>
      <State label="default"><CatchLoadingIndicator label="Loading events" /></State>
      <State label="decorative"><CatchLoadingIndicator /></State>
    </CatchStack>
  );
}

/**
 * catch.loading_indicator on the web: with and without a name, light and dark. No board capture shows a loading state. Reduced motion holds them still.
 */
export const Contract: Story = {
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Light" as="section" block="band" padding="compact"><States /></CatchSurface>
      <CatchSurface aria-label="Dark" as="section" block="band" color="ink" padding="compact"><States /></CatchSurface>
    </StoryPage>
  ),
};
