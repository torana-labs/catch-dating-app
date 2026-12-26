import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchStack} from "./CatchStack";
import {CatchLegacyIcon, catchIconSizes, type CatchIconTone} from "./CatchLegacyIcon";
import {CatchLegacyText} from "./CatchLegacyText";

const meta = {
  title: "Web UI/CatchLegacyIcon",
  component: CatchLegacyIcon,
  args: {icon: "event"},
} satisfies Meta<typeof CatchLegacyIcon>;

export default meta;
type Story = StoryObj<typeof meta>;

const tones: CatchIconTone[] = ["inherit", "ink", "muted", "primary", "success", "warning", "danger"];

function Row({label, children}: {label: string; children: ReactNode}) {
  return (
    <CatchStack gap={8}>
      <CatchLegacyText as="span" color="ink2" variant="bodyS">{label}</CatchLegacyText>
      <CatchStack align="center" direction="row" gap={12} wrap>{children}</CatchStack>
    </CatchStack>
  );
}

/**
 * catch.icon on the web: every CatchIconSize step, every tone, and a labelled
 * icon, on light and dark.
 */
export const Contract: Story = {
  render: () => {
    const states = (
      <CatchStack gap={28}>
        <Row label="Sizes">
          {Object.keys(catchIconSizes).map((size) => (
            <CatchLegacyIcon icon="event" key={size} size={size as keyof typeof catchIconSizes} />
          ))}
        </Row>
        <Row label="Tones">
          {tones.map((tone) => <CatchLegacyIcon icon="success" key={tone} size="lg" tone={tone} />)}
        </Row>
        <Row label="Labelled">
          <CatchLegacyIcon icon="search" semanticLabel="Search" size="lg" tone="ink" />
        </Row>
      </CatchStack>
    );
    return (
      <StoryPage>
        <CatchSurface aria-label="Light" as="section" block="band" padding="compact">{states}</CatchSurface>
        <CatchSurface aria-label="Dark" as="section" block="band" color="ink" padding="compact">{states}</CatchSurface>
      </StoryPage>
    );
  },
};
