import type {Meta, StoryObj} from "@storybook/react-vite";
import {useState} from "react";
import {expect, userEvent, waitFor, within} from "storybook/test";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchButton} from "./CatchButton";
import {CatchStack} from "./CatchStack";
import {CatchSheet, type CatchSheetProps} from "./CatchSheet";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchSheet",
  component: CatchSheet,
  args: {children: null, onClose: () => undefined, open: false, title: ""},
} satisfies Meta<typeof CatchSheet>;

export default meta;
type Story = StoryObj<typeof meta>;

const body = <CatchText as="p" tone="secondary" variant="body-small">Pick 6:00, 6:45 or 7:30 per km when you book. Nobody gets dropped.</CatchText>;
const long = Array.from({length: 14}, (_, index) => <CatchText as="p" key={index} tone="primary" variant="body-small">{`Choice ${index + 1}`}</CatchText>);

type Variant = {label: string; props: Omit<CatchSheetProps, "onClose" | "open">};

const variants: Variant[] = [
  {label: "sections", props: {children: body, footer: <CatchButton fullWidth label="Save pace" onPressed={() => undefined} />, subtitle: "One pace group per booking", title: "Choose your pace"}},
  {label: "scrolls", props: {children: long, footer: <CatchButton fullWidth label="Apply" onPressed={() => undefined} />, title: "Activity"}},
  {label: "no button", props: {children: body, title: "About pace groups"}},
];

function Launcher({label, props}: Variant) {
  const [open, setOpen] = useState(false);
  return (
    <>
      <CatchButton label={`Open ${label}`} onPressed={() => setOpen(true)} size="md" variant="secondary" />
      <CatchSheet {...props} onClose={() => setOpen(false)} open={open} />
    </>
  );
}

/**
 * catch.sheet on the web. Each button opens a modal bottom sheet; Escape and
 * the backdrop dismiss it, and its own button stays in view while it scrolls.
 */
export const Contract: Story = {
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Sheets" as="section" block="band" padding="compact">
        <CatchStack direction="row" gap={8} wrap>
          {variants.map((variant) => <Launcher key={variant.label} {...variant} />)}
        </CatchStack>
      </CatchSurface>
    </StoryPage>
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getByRole("button", {name: "Open scrolls"}));
    const sheet = await within(canvasElement.ownerDocument.body).findByRole("dialog", {name: "Activity"});
    await expect(within(sheet).getByRole("button", {name: "Apply"})).toBeVisible();
    await userEvent.keyboard("{Escape}");
    await waitFor(() => expect(sheet).not.toBeVisible());
  },
};
