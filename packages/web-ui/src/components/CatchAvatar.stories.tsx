import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {ReferenceComparison} from "../stories/referenceScreens";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchAvatar, catchAvatarColors, catchAvatarSizes, type CatchAvatarColors, type CatchAvatarSize} from "./CatchAvatar";
import {CatchSurface} from "./CatchSurface";
import {CatchStack} from "./CatchStack";
import {CatchLegacyText} from "./CatchLegacyText";

const meta = {
  title: "Web UI/CatchAvatar",
  component: CatchAvatar,
  args: {name: "Riya Sharma", size: 56},
} satisfies Meta<typeof CatchAvatar>;

export default meta;
type Story = StoryObj<typeof meta>;

const run: CatchAvatarColors = {
  accent: "var(--catch-format-run-accent)",
  deep: "var(--catch-format-run-deep)",
  soft: "color-mix(in srgb, var(--catch-format-run-accent) 18%, var(--catch-palette-white))",
};
const dinner: CatchAvatarColors = {
  accent: "var(--catch-format-dinner-accent)",
  deep: "var(--catch-format-dinner-deep)",
  soft: "color-mix(in srgb, var(--catch-format-dinner-accent) 18%, var(--catch-palette-white))",
};
const countLabel = (count: number) => `+${count}`;
const systemSizes = Object.keys(catchAvatarSizes) as CatchAvatarSize[];

function State({children, label}: {children: ReactNode; label: string}) {
  return (
    <CatchStack align="center" gap={8}>
      {children}
      <CatchLegacyText as="span" color="ink2" variant="bodyS">{label}</CatchLegacyText>
    </CatchStack>
  );
}

function States() {
  return (
    <CatchStack gap={28}>
      <CatchStack direction="row" gap={28} wrap>
        <State label="photo"><CatchAvatar imageUrl="/assets/events/social-run-music-hero-960.jpg" name="Aanya Rao" size={56} /></State>
        <State label="fallback-initials"><CatchAvatar name="Dev Malhotra" size={56} /></State>
        <State label="activity-context"><CatchAvatar colors={run} initials="RC" name="Run club" size={56} /></State>
        <State label="activity-dim"><CatchAvatar colors={dinner} dim initials="DN" name="Dinner" size={56} /></State>
        <State label="ring"><CatchAvatar borderColor="var(--catch-theme-primary)" borderWidth={2} name="Mira Shah" size={64} /></State>
        <State label="status-dot"><CatchAvatar name="Noor Khan" size={56} status="online" /></State>
        <State label="status-checked-in"><CatchAvatar name="Tara Iyer" size={48} status="checkedIn" /></State>
        <State label="obscured"><CatchAvatar name="Private guest" obscured size={56} /></State>
        <State label="square"><CatchAvatar name="Host team" size={56} variant="square" /></State>
        <State label="count"><CatchAvatar count={19} countLabelBuilder={countLabel} recipe="count" size={48} /></State>
        <State label="veiled-run"><CatchAvatar borderColor="var(--catch-theme-surface)" borderWidth={2} colors={run} recipe="veiled" size={48} /></State>
        <State label="veiled-dinner"><CatchAvatar borderColor="var(--catch-theme-surface)" borderWidth={2} colors={dinner} recipe="veiled" size={48} /></State>
        <State label="monogram"><CatchAvatar ground="pink" name="Riya S." recipe="monogram" size={36} /></State>
        <State label="monogram-display">
          <CatchAvatar borderColor="var(--catch-palette-white)" borderWidth={4} ground="coral" initials="CR" recipe="monogram" size={88} />
        </State>
      </CatchStack>
      <CatchStack direction="row" gap={28} wrap>
        <State label="system-sizes">
          <CatchStack align="center" direction="row" gap={8} wrap>
            {systemSizes.map((size) => <CatchAvatar key={size} name="Rhea Kapoor" recipe="system" size={size} />)}
          </CatchStack>
        </State>
        <State label="system-colors">
          <CatchStack align="center" direction="row" gap={8} wrap>
            {catchAvatarColors.map((color) => <CatchAvatar color={color} initials="LL" key={color} name="Lantern Lane" recipe="system" size="lg" />)}
            <CatchAvatar color="games" name="Lantern Lane" recipe="system" size="lg" variant="square" />
          </CatchStack>
        </State>
      </CatchStack>
    </CatchStack>
  );
}

/** catch.person_avatar on the web: every Flutter contract state and the monograms. Light and dark. */
export const Contract: Story = {
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Light" as="section" block="band" padding="compact"><States /></CatchSurface>
      <CatchSurface aria-label="Dark" as="section" block="band" color="ink" padding="compact"><States /></CatchSurface>
    </StoryPage>
  ),
};

/** The organiser's mark on the page cover. */
export const Reference: Story = {
  render: () => (
    <>
      <ReferenceComparison
        desktop={{capture: "organizer/guest/1280", height: 96, width: 100, x: 116, y: 222}}
        label="Organiser monogram"
        phone={{capture: "organizer/guest/390", height: 96, width: 100, x: 32, y: 240}}
        render={() => <CatchAvatar borderColor="var(--catch-palette-white)" borderWidth={4} ground="coral" initials="CR" recipe="monogram" size={88} />}
      />
    </>
  ),
};
