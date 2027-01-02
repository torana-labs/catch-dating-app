import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {ReferenceComparison} from "../stories/referenceScreens";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchAvatar, catchAvatarSizes, type CatchAvatarSize} from "./CatchAvatar";
import {CatchSurface} from "./CatchSurface";
import {CatchStack} from "./CatchStack";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchAvatar",
  component: CatchAvatar,
  args: {name: "Riya Sharma", size: 56},
} satisfies Meta<typeof CatchAvatar>;

export default meta;
type Story = StoryObj<typeof meta>;

const systemSizes = Object.keys(catchAvatarSizes) as CatchAvatarSize[];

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
    <CatchStack gap={28}>
      <CatchStack direction="row" gap={28} wrap>
        <State label="photo"><CatchAvatar imageUrl="/assets/events/social-run-music-hero-960.jpg" name="Aanya Rao" size={56} /></State>
        <State label="fallback-initials"><CatchAvatar name="Dev Malhotra" size={56} /></State>
        <State label="ring"><CatchAvatar borderColor="var(--catch-theme-primary)" borderWidth={2} name="Mira Shah" size={64} /></State>
        <State label="square"><CatchAvatar name="Host team" size={56} variant="square" /></State>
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
            {["Lantern Lane", "Rhea Kapoor", "Dev Malhotra", "Tara Iyer"].map((name) => <CatchAvatar key={name} name={name} recipe="system" size="lg" />)}
            <CatchAvatar name="Lantern Lane" recipe="system" size="lg" variant="square" />
          </CatchStack>
        </State>
      </CatchStack>
    </CatchStack>
  );
}

/** catch.person_avatar on the web: every state the web draws and the monograms. Light and dark. */
export const Contract: Story = {
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Light" as="section" block="band" padding="compact"><States /></CatchSurface>
      <CatchSurface aria-label="Dark" as="section" block="band" color="ink" padding="compact"><States /></CatchSurface>
    </StoryPage>
  ),
};

/** The organizer's mark on the page cover. */
export const Reference: Story = {
  render: () => (
    <>
      <ReferenceComparison
        desktop={{capture: "organizer/guest/1280", height: 96, width: 100, x: 116, y: 222}}
        label="Organizer monogram"
        phone={{capture: "organizer/guest/390", height: 96, width: 100, x: 32, y: 240}}
        render={() => <CatchAvatar borderColor="var(--catch-palette-white)" borderWidth={4} ground="coral" initials="CR" recipe="monogram" size={88} />}
      />
    </>
  ),
};
