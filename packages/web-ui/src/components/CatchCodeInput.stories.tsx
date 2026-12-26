import type {Meta, StoryObj} from "@storybook/react-vite";
import {useState} from "react";
import {expect, userEvent, within} from "storybook/test";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchCodeInput, type CatchCodeInputProps} from "./CatchCodeInput";
import {CatchStack} from "./CatchStack";
import {CatchLegacyText} from "./CatchLegacyText";

const meta = {
  title: "Web UI/CatchCodeInput",
  component: CatchCodeInput,
  args: {onChanged: () => undefined, onSubmitted: () => undefined, semanticsLabel: "6-digit code"},
} satisfies Meta<typeof CatchCodeInput>;

export default meta;
type Story = StoryObj<typeof meta>;

const noop = () => undefined;

function Labelled({label, ...props}: Partial<CatchCodeInputProps> & {label: string}) {
  return (
    <CatchStack gap={8}>
      <CatchLegacyText as="span" color="ink2" variant="bodyS">{label}</CatchLegacyText>
      <CatchCodeInput onChanged={noop} onSubmitted={noop} semanticsLabel={label} {...props} />
    </CatchStack>
  );
}

/**
 * catch.code_input on the web: empty with the caret, partial, complete, four
 * digits, no caret, and the error outline, on light and dark.
 */
export const Contract: Story = {
  render: () => {
    const states = (
      <CatchStack gap={28}>
        <Labelled label="Empty code" />
        <Labelled label="Partly typed code" value="482" />
        <Labelled label="Complete code" value="482913" />
        <Labelled label="4-digit code" length={4} value="12" />
        <Labelled caret={false} label="Code without caret" value="4" />
        <Labelled label="Code that did not match" status="error" value="482913" />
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

function Verify() {
  const [submitted, setSubmitted] = useState<string | null>(null);
  return (
    <CatchStack gap={12}>
      <CatchCodeInput onChanged={noop} onSubmitted={setSubmitted} semanticsLabel="Enter the 6-digit code" />
      <CatchLegacyText as="p" color="ink2" variant="bodyS">{submitted ? `Submitted ${submitted}` : "Not submitted"}</CatchLegacyText>
    </CatchStack>
  );
}

/** Typing keeps digits only, fills the cells and submits on Enter. */
export const Typing: Story = {
  render: () => <StoryPage><CatchSurface aria-label="Verify" as="section" block="band" padding="compact"><Verify /></CatchSurface></StoryPage>,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    const input = canvas.getByRole("textbox", {name: "Enter the 6-digit code"});
    await userEvent.type(input, "48a29 13x7");
    await expect(input).toHaveValue("482913");
    await userEvent.keyboard("{Enter}");
    await expect(canvas.getByText("Submitted 482913")).toBeVisible();
  },
};
