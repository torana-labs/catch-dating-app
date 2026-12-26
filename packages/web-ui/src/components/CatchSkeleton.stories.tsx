import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchDateTile} from "./CatchDateTile";
import {CatchStack} from "./CatchStack";
import {CatchIndexRow} from "./CatchIndexRow";
import {CatchSkeleton} from "./CatchSkeleton";
import {CatchLegacyText} from "./CatchLegacyText";

const meta = {
  title: "Web UI/CatchSkeleton",
  component: CatchSkeleton,
  args: {shape: "card"},
} satisfies Meta<typeof CatchSkeleton>;

export default meta;
type Story = StoryObj<typeof meta>;

function State({children, label}: {children: ReactNode; label: string}) {
  return (
    <CatchStack gap={12}>
      <CatchLegacyText as="span" color="ink2" variant="bodyS">{label}</CatchLegacyText>
      {children}
    </CatchStack>
  );
}

function States() {
  return (
    <CatchStack columns={3}>
      <State label="card"><CatchSkeleton shape="card" /></State>
      <State label="box"><CatchSkeleton height={72} radius={14} shape="box" width={72} /></State>
      <State label="text"><CatchSkeleton shape="text" width="70%" /></State>
      <State label="text-block"><CatchSkeleton lines={3} shape="textBlock" /></State>
      <State label="circle"><CatchSkeleton shape="circle" /></State>
      <State label="custom"><CatchSkeleton shape="custom"><span style={{borderRadius: 999, display: "block", height: 24, width: 96}} /></CatchSkeleton></State>
      <State label="derived-content">
        <CatchSkeleton shape="content">
          <CatchIndexRow
            leading={<CatchDateTile dateTime="2026-11-02" day="2" ground="paper" month="Nov" weekday="Sun" />}
            subtitle="Loading location"
            title="Loading event"
          />
        </CatchSkeleton>
      </State>
    </CatchStack>
  );
}

/**
 * catch.skeleton on the web: every shape and paint derived from a real event
 * row. No board capture shows a loading state.
 */
export const Contract: Story = {
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Light" as="section" block="band" padding="compact"><States /></CatchSurface>
      <CatchSurface aria-label="Dark" as="section" block="band" color="ink" padding="compact"><States /></CatchSurface>
    </StoryPage>
  ),
};
