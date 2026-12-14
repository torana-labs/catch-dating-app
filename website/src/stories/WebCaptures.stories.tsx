import type {Meta, StoryObj} from "@storybook/react-vite";
import {EventRuntimeView} from "../features/eventRuntime/EventRuntimePage";
import {PageShell} from "../shared/site/PageShell";
import {eventRuntimePhoneEntry} from "./fixtures/eventRuntimePhoneEntry";

// Guest pages as the marketing site shows them, in iPhone Safari
// (tool/marketing/capture_manifest.json, kind web-capture). Each story imports
// only what its page draws, so a website change elsewhere doesn't re-render it.
const meta = {
  title: "Marketing Website/Web captures",
  parameters: {layout: "fullscreen"},
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

/** /join/: a booked guest checks in with their phone number, no app needed. */
export const JoinPhoneCheckIn: Story = {
  render: () => (
    <PageShell pageClassName="event-runtime-page">
      <EventRuntimeView controller={eventRuntimePhoneEntry} />
    </PageShell>
  ),
};
