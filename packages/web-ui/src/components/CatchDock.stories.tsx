import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchButton} from "./CatchButton";
import {CatchDock} from "./CatchDock";
import {CatchStack} from "./CatchStack";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchDock",
  component: CatchDock,
  args: {primary: {label: "Approve", onPressed: () => undefined}, recipe: "pane" as const},
} satisfies Meta<typeof CatchDock>;

export default meta;
type Story = StoryObj<typeof meta>;

const noop = () => undefined;

function State({children, label}: {children: ReactNode; label: string}) {
  return (
    <CatchStack gap={12}>
      <CatchText tone="secondary" variant="body-meta">{label}</CatchText>
      <div style={{border: "var(--catch-stroke-hairline) dashed var(--catch-theme-line2)"}}>{children}</div>
    </CatchStack>
  );
}

function States() {
  return (
    <CatchStack columns={2}>
      <State label="pane">
        <CatchDock
          danger={{label: "Reject", onPressed: noop}}
          next="Then: Harbor Social · 3 left"
          note={{label: "Why? Only your team sees this", value: "", onChanged: noop}}
          primary={{label: "Approve", onPressed: noop}}
          recipe="pane"
          secondary={{label: "Snooze", onPressed: noop}}
        />
      </State>
      <State label="pane on a phone">
        <div style={{maxWidth: 343}}>
          <CatchDock
            danger={{label: "Write off", onPressed: noop}}
            next="Then: Meher gets it on WhatsApp · then Lantern Lane Social"
            primary={{label: "Send a reminder", onPressed: noop}}
            recipe="pane"
            secondary={{label: "Mark as paid", onPressed: noop}}
          />
        </div>
      </State>
      <State label="custom">
        <CatchDock>
          <div style={{alignItems: "center", display: "flex", justifyContent: "space-between"}}>
            <CatchText tone="primary" variant="title-row">₹299</CatchText>
            <CatchButton label="Book" onPressed={noop} />
          </div>
        </CatchDock>
      </State>
    </CatchStack>
  );
}

/**
 * catch.bottom_action on the web: the utility and pane recipes on anchored
 * chrome, light and dark. The caller places the dock.
 */
export const Contract: Story = {
  args: meta.args,
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Light" as="section" block="band" padding="compact"><States /></CatchSurface>
      <CatchSurface aria-label="Dark" as="section" block="band" color="ink" padding="compact"><States /></CatchSurface>
    </StoryPage>
  ),
};
