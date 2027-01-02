import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchErrorState} from "./CatchErrorState";
import {CatchStack} from "./CatchStack";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchErrorState",
  component: CatchErrorState,
  args: {message: "Check your connection and try again.", title: "We couldn't load this page"},
} satisfies Meta<typeof CatchErrorState>;

export default meta;
type Story = StoryObj<typeof meta>;

const noop = () => undefined;

function State({children, label}: {children: ReactNode; label: string}) {
  return (
    <CatchStack gap={12}>
      <CatchText tone="secondary" variant="body-meta">{label}</CatchText>
      {children}
    </CatchStack>
  );
}

function States() {
  return (
    <CatchStack columns={3}>
      <State label="full-screen, with-retry">
        <CatchErrorState message="Check your connection and try again." onRetry={noop} retryLabel="Try again" title="We couldn't load this page" />
      </State>
      <State label="inline">
        <CatchErrorState message="This event has ended or was removed." mode="inline" onRetry={noop} retryLabel="Try again" title="Event not found" />
      </State>
      <State label="compact">
        <CatchErrorState message="You're offline. Reviews load when you're back." mode="compact" onRetry={noop} retryLabel="Retry" title="Reviews didn't load" />
      </State>
      <State label="scaffold: a full-screen state as a page's body">
        <div style={{alignItems: "center", display: "flex", minHeight: 320}}>
          <CatchErrorState message="Check your connection and try again." onRetry={noop} retryLabel="Try again" title="We couldn't load this page" />
        </div>
      </State>
      <State label="sliver: an inline state in a list">
        <CatchErrorState message="Pull to try again." mode="inline" title="Past events didn't load" />
      </State>
      <State label="from-error">
        <CatchErrorState message={"TypeError: Failed to fetch\n    at loadReviews (reviews.ts:41)\n    at async OrganizerPage"} mode="compact" title="Something went wrong" />
      </State>
    </CatchStack>
  );
}

/**
 * catch.error_state on the web: full screen, inline and compact, with retry
 * and a capped error message, light and dark. The scaffold and sliver states are Flutter placements; on the web the
 * page places the same component. No board capture shows an error state.
 */
export const Contract: Story = {
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Light" as="section" block="band" padding="compact"><States /></CatchSurface>
      <CatchSurface aria-label="Dark" as="section" block="band" color="ink" padding="compact"><States /></CatchSurface>
    </StoryPage>
  ),
};
