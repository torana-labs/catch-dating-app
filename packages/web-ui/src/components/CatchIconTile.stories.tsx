import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchIconTile} from "./CatchIconTile";
import {CatchStack} from "./CatchStack";
import {CatchPageBody} from "./CatchPageBody";
import {CatchLegacyText, type CatchTextColor} from "./CatchLegacyText";
const glyph = <svg aria-hidden="true" focusable="false" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2"><path d="m5 12 4 4L19 6" /></svg>;
const meta = {title: "Web UI/CatchIconTile", component: CatchIconTile, args: {icon: glyph, iconColor: "primary"}} satisfies Meta<typeof CatchIconTile>;
export default meta;
type Story = StoryObj<typeof CatchIconTile>;
function States() {
  return <CatchPageBody constrainToContentWidth><CatchStack direction="row" wrap gap={16}>
    <CatchStack gap={8}><CatchLegacyText variant="bodyM">Tile</CatchLegacyText><CatchIconTile icon={glyph} iconColor="primary" /></CatchStack>
    <CatchStack gap={8}><CatchLegacyText variant="bodyM">Plain empty</CatchLegacyText><CatchIconTile recipe="empty" icon={glyph} /></CatchStack>
    <CatchStack gap={8}><CatchLegacyText variant="bodyM">Bubble empty</CatchLegacyText><CatchIconTile recipe="empty" variant="bubble" icon={glyph} /></CatchStack>
    <CatchStack gap={8}><CatchLegacyText variant="bodyM">Error</CatchLegacyText><CatchIconTile recipe="error" /></CatchStack>
    <CatchStack gap={8}><CatchLegacyText variant="bodyM">Error override</CatchLegacyText><CatchIconTile recipe="error" icon={glyph} /></CatchStack>
  </CatchStack></CatchPageBody>;
}
export const Contract: Story = {render: () => <><States /><div data-catch-theme="dark" style={{background: "var(--catch-theme-bg)"}}><States /></div></>};
export const Tile: Story = {};
export const PlainEmpty: Story = {render: () => <CatchIconTile recipe="empty" icon={glyph} />};
export const BubbleEmpty: Story = {render: () => <CatchIconTile recipe="empty" variant="bubble" icon={glyph} />};
export const Error: Story = {render: () => <CatchIconTile recipe="error" />};
export const ErrorOverride: Story = {render: () => <CatchIconTile recipe="error" icon={glyph} />};
export const ThemeRoles: Story = {render: () => <CatchStack direction="row" gap={8} wrap>
  {(["ink", "ink2", "ink3", "primary", "danger", "positiveText", "attentionText", "inherit"] satisfies CatchTextColor[]).map((iconColor) => <CatchIconTile key={iconColor} icon={glyph} iconColor={iconColor} />)}
</CatchStack>};
