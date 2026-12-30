import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchSurface} from "./CatchSurface";
import {CatchButton} from "./CatchButton";
import {CatchForm, CatchFormLockContext} from "./CatchForm";
import {CatchField} from "./CatchField";
import {CatchStack} from "./CatchStack";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchForm",
  component: CatchForm,
} satisfies Meta<typeof CatchForm>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["home", "public_form", "event_offer"];

function Example({label, pending}: {label: string; pending?: boolean}) {
  return (
    <CatchForm aria-label={label} onSubmit={(event) => event.preventDefault()} pending={pending}>
      <CatchStack gap={12}>
        <CatchText as="h2" variant="display-xs">{label}</CatchText>
        <CatchField onChanged={() => undefined} recipe="input" title="Name" value="Asha" />
        <CatchStack align="start"><CatchButton label="Send" type="submit" onPressed={() => undefined} /></CatchStack>
      </CatchStack>
    </CatchForm>
  );
}

/** A form at rest, a form waiting on its own request, and a form locked by another request on the page. */
export const States: Story = {
  args: {children: null},
  parameters: {catchComponent: {id: "shared_form", routeIds: storyRoutes, states: ["idle", "pending", "locked"]}},
  render: () => (
    <CatchSurface aria-label="Forms" as="section" block="band" padding="compact">
      <CatchStack gap={32}>
        <Example label="At rest" />
        <Example label="Sending" pending />
        <CatchFormLockContext.Provider value><Example label="Locked while a payment finishes" /></CatchFormLockContext.Provider>
      </CatchStack>
    </CatchSurface>
  ),
};
