import type {Meta, StoryObj} from "@storybook/react-vite";
import {useState} from "react";
import {expect, userEvent, waitFor, within} from "storybook/test";
import {ReferenceComparison} from "../stories/referenceScreens";
import {StoryTile} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchButton} from "./CatchButton";
import {CatchRoot} from "./CatchRoot";
import {CatchStack} from "./CatchStack";
import {CatchStepper} from "./CatchStepper";
import {CatchStickyAside} from "./CatchStickyAside";
import {CatchLegacyText} from "./CatchLegacyText";

const meta = {
  title: "Web UI/CatchStickyAside",
  component: CatchStickyAside,
  args: {children: null, closeLabel: "Close", dock: null, label: "Booking", openLabel: "Book"},
} satisfies Meta<typeof CatchStickyAside>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["event_detail_canonical"];
const noop = () => undefined;

function BookingCard() {
  const [places, setPlaces] = useState(1);
  return (
    <CatchStack gap={12}>
      <CatchLegacyText as="p" variant="displayS">₹299</CatchLegacyText>
      <CatchLegacyText as="p" variant="supportingStrong">Sun 23 Nov · 5:45 to 8:30 AM</CatchLegacyText>
      <CatchLegacyText as="p" color="ink2" variant="bodyS">13 of 40 spots left</CatchLegacyText>
      <CatchStepper decreaseSemanticLabel="One fewer place" increaseSemanticLabel="One more place" max={4} min={1}
        onChanged={setPlaces} value={places} />
      <CatchButton fullWidth label={`Book ${places} ${places === 1 ? "place" : "places"} · ₹${299 * places}`} onPressed={noop} />
      <CatchLegacyText as="p" color="ink2" variant="bodyS">Free cancellation up to 24 hours before.</CatchLegacyText>
    </CatchStack>
  );
}

function Summary() {
  return (
    <CatchStack gap={12}>
      <CatchLegacyText as="span" variant="sectionTitle">₹299</CatchLegacyText>
      <CatchLegacyText as="span" color="ink2" variant="bodyS">13 spots left</CatchLegacyText>
    </CatchStack>
  );
}

function EventPage() {
  return (
    <CatchSurface aria-label="Event" as="section" block="band" padding="compact">
      <CatchStack align="stretch" collapseBelow="expanded" direction="row" gap={48} railWidth="narrow">
        <CatchStack gap={28}>
          {["The plan for the morning", "Where", "Good to know", "What people say", "More from Driftwood Bay Runners"].map((title) => (
            <StoryTile body="Section content scrolls past while the booking card stays in view." key={title} minHeight={320} title={title} />
          ))}
        </CatchStack>
        <CatchStickyAside closeLabel="Close" dock={<Summary />} label="Booking" openLabel="Book" sheetTitle="Book your place">
          <BookingCard />
        </CatchStickyAside>
      </CatchStack>
    </CatchSurface>
  );
}

/**
 * The event page's booking card: sticky beside the content on a wide page,
 * and a docked bar that opens it in a bottom sheet on a phone. Open the story
 * at a phone width to see the bar and sheet.
 */
export const EventBooking: Story = {
  parameters: {catchComponent: {id: "shared_sticky_aside", routeIds: storyRoutes, states: ["sticky", "docked", "sheet-open", "phone-size"]}},
  // No StoryPage: its frame contains fixed elements, and the docked bar belongs to the viewport.
  render: () => <CatchRoot theme="day"><EventPage /></CatchRoot>,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    const open = canvas.queryByRole("button", {name: "Book"});
    if (!open) {
      await expect(canvas.getByRole("complementary", {name: "Booking"})).toBeVisible();
      return;
    }
    await userEvent.click(open);
    const sheet = await within(canvasElement.ownerDocument.body).findByRole("dialog", {name: "Book your place"});
    await userEvent.click(within(sheet).getByRole("button", {name: "Close"}));
    await waitFor(() => expect(sheet).not.toBeVisible());
  },
};

/** The board's booking rail beside the event, and its docked bar on a phone. */
export const Reference: Story = {
  parameters: {catchComponent: {id: "shared_sticky_aside", routeIds: storyRoutes, states: ["board-reference"]}},
  render: () => (
    <ReferenceComparison
      desktop={{capture: "event/catch_full/1280", height: 420, width: 400, x: 790, y: 230}}
      label="Booking aside"
      phone={{capture: "event/catch_full/390", height: 80, width: 390, x: 0, y: 4480}}
      render={(pageWidth) => (
        // The docked bar is fixed to the frame's bottom edge, so the phone frame takes the crop's height.
        <div style={{height: pageWidth < 840 ? 80 : undefined}}>
          <CatchStickyAside closeLabel="Close" dock={<Summary />} label="Booking" openLabel="Book" sheetTitle="Book your place">
            <BookingCard />
          </CatchStickyAside>
        </div>
      )}
    />
  ),
};
