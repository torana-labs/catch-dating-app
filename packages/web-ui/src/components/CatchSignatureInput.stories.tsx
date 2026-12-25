import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchSurface} from "./CatchSurface";
import {CatchSignatureInput} from "./CatchSignatureInput";
import {CatchStack} from "./CatchStack";

const meta = {
  title: "Web UI/CatchSignatureInput",
  component: CatchSignatureInput,
  args: {
    clearLabel: "Clear",
    instruction: "Sign with your finger or mouse, or type your full name.",
    onSave: () => undefined,
    saveLabel: "Save signature",
    typedNameLabel: "Or type your full name",
  },
} satisfies Meta<typeof CatchSignatureInput>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["public_form"];

/** An empty pad, a saved signature with its status line, and a pad disabled while it uploads. */
export const States: Story = {
  parameters: {catchComponent: {id: "shared_signature_input", routeIds: storyRoutes, states: ["empty", "saved", "uploading"]}},
  render: (args) => (
    <CatchSurface aria-label="Signature" as="section" block="band" padding="compact">
      <CatchStack gap={32}>
        <CatchSignatureInput {...args} />
        <CatchSignatureInput {...args} saveLabel="Replace signature" status="Signature saved" />
        <CatchSignatureInput {...args} disabled status="Uploading" />
      </CatchStack>
    </CatchSurface>
  ),
};
