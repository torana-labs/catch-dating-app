import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchIconTile} from "./CatchIconTile";
import {CatchStack} from "./CatchStack";
import {CatchPageBody} from "./CatchPageBody";
import {CatchText} from "./CatchText";
const glyph = <svg aria-hidden="true" focusable="false" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2"><path d="m5 12 4 4L19 6" /></svg>;
const meta = {title: "Web UI/CatchIconTile", component: CatchIconTile, args: {icon: glyph, recipe: "empty"}} satisfies Meta<typeof CatchIconTile>;
export default meta;
type Story = StoryObj<typeof CatchIconTile>;
function States() {
  return <CatchPageBody constrainToContentWidth><CatchStack direction="row" wrap gap={16}>
    <CatchStack gap={8}><CatchText as="p" tone="primary" variant="body-small">Plain empty</CatchText><CatchIconTile recipe="empty" icon={glyph} /></CatchStack>
    <CatchStack gap={8}><CatchText as="p" tone="primary" variant="body-small">Bubble empty</CatchText><CatchIconTile recipe="empty" variant="bubble" icon={glyph} /></CatchStack>
    <CatchStack gap={8}><CatchText as="p" tone="primary" variant="body-small">Error</CatchText><CatchIconTile recipe="error" /></CatchStack>
  </CatchStack></CatchPageBody>;
}
export const Contract: Story = {render: () => <><States /><div data-catch-theme="dark" style={{background: "var(--catch-theme-bg)"}}><States /></div></>};
export const PlainEmpty: Story = {render: () => <CatchIconTile recipe="empty" icon={glyph} />};
export const BubbleEmpty: Story = {render: () => <CatchIconTile recipe="empty" variant="bubble" icon={glyph} />};
export const Error: Story = {render: () => <CatchIconTile recipe="error" />};
