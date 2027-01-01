import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchPageBody, CatchRoot, CatchStack} from "@catch/web-ui";
import {expect, userEvent, waitFor, within} from "storybook/test";
import {publicCheckoutCopy} from "../content/events";
import {EventBooking} from "../features/events/ui/EventBooking";
import {EventPageFrame} from "../features/events/ui/EventDetailPage";
import {buildEventPageView, type EventPageData, type EventPageView} from "../features/events/model/eventPageModel";
import {InviteElsewhere} from "../features/events/ui/EventInvitePage";
import {GuestEventEntryView} from "../features/events/ui/GuestEventEntry";
import {EventBookingFrame} from "../shared/site/EventBookingFrame";
import {EventBookingCard} from "../features/events/ui/sections/EventPageSections";
import {
  bareEventPage,
  cancelledEventPage,
  eventPageFixtureNow,
  eventPageWithout,
  fullEventPage,
  importedEventPage,
  optionalEventFields,
  type OptionalEventField,
} from "./fixtures/eventPages";

type FieldArgs = Record<OptionalEventField, boolean>;

const meta: Meta<FieldArgs> = {
  title: "Marketing Website/Events/Event page",
  parameters: {
    catchComponentRegistry: {path: "design/website/components.json"},
    catchRouteContract: {path: "design/website/routes.json"},
    layout: "fullscreen",
  },
  args: Object.fromEntries(optionalEventFields.map((field) => [field, true])) as FieldArgs,
  argTypes: Object.fromEntries(optionalEventFields.map((field) => [field, {control: "boolean"}])),
};

export default meta;
type Story = StoryObj<FieldArgs>;

const sections = ["catch-native", "external-source", "optional-fields", "photo-or-format-color", "event-reviews", "more-events"];

// The booking steps' first state, without the phone sign-in behind it.
const noop = () => undefined;
const signedOut = {user: null, phone: "", setPhone: noop, code: "", setCode: noop, codeSent: false,
  submit: noop, message: "", pending: false, recaptchaId: "story", viewer: null, loading: false, error: false,
  refresh: noop, changePhone: noop, resendIn: 28, resendCode: noop, changeAccount: noop,
} as unknown as Parameters<typeof GuestEventEntryView>[0]["controller"];
const bookStandIn = (view: EventPageView) => (
  <GuestEventEntryView controller={signedOut} event={view.calendar ?? undefined} eventId="story" startLabel="Book now"
    terms={view.terms ?? undefined} />
);

/** The page as the route renders it, with a stand-in for the booking steps. */
function EventPageStory({page}: {page: EventPageData}) {
  const view = buildEventPageView(page, eventPageFixtureNow);
  return (
    <EventPageFrame booking={<EventBooking catchEntry={bookStandIn(view)} onExternalClick={noop} view={view} />}
      onShare={noop} view={view} />
  );
}

/** An event its organizer called off: the page stays for people with the link and takes no bookings. */
export const Cancelled: Story = {
  render: () => <EventPageStory page={cancelledEventPage} />,
};

/** A paid event whose price goes up as places fill. */
export const EarlyBirdPrice: Story = {
  name: "Early-bird price",
  render: () => <EventPageStory page={{...fullEventPage,
    item: {...fullEventPage.item, event: {...fullEventPage.item.event, priceRises: true}} as EventPageData["item"]}} />,
  play: async ({canvasElement}) => {
    // The card says it beside the page, and the docked bar on a phone.
    const notes = within(canvasElement).getAllByText(/The price goes up as places fill\./u);
    await expect(notes.some((note) => note.checkVisibility())).toBe(true);
  },
};

/** An event that has finished. */
export const Ended: Story = {
  render: () => {
    const view = buildEventPageView(fullEventPage, Date.parse("2026-11-23T00:00:00.000Z"));
    return <EventPageFrame booking={null} onShare={noop} view={view} />;
  },
};

/** Switch each of the ten optional fields on and off, as the board's prototype does. */
export const OptionalFields: Story = {
  name: "Optional fields",
  parameters: {catchComponent: {id: "event_page_sections", routeIds: ["event_detail_canonical"], states: sections}},
  render: (args) => <EventPageStory page={eventPageWithout(optionalEventFields.filter((field) => !args[field]))} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: "Half-marathon training: 15K"})).toBeVisible();
    for (const name of ["You won’t be running alone.", "The plan for the morning", "Getting there", "Good to know",
      "27 going", "What people say", "More from this organizer"]) {
      await expect(canvas.getByRole("heading", {name})).toBeVisible();
    }
  },
};

/** Every optional field off: the page still reads as complete. */
export const NoOptionalFields: Story = {
  name: "No optional fields",
  render: () => <EventPageStory page={bareEventPage} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    for (const name of ["You won’t be running alone.", "Good to know", "What people say"]) {
      await expect(canvas.queryByRole("heading", {name})).toBeNull();
    }
    await expect(canvas.getByRole("link", {name: /Open in Google Maps/})).toHaveAttribute("target", "_blank");
  },
};

/** An imported Luma event: title, time, place, price and description only. */
export const LumaImport: Story = {
  name: "Imported from Luma",
  render: () => <EventPageStory page={importedEventPage} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: "Sunset Run & Social"})).toBeVisible();
    await expect(canvas.getByRole("link", {name: /Get tickets on Luma/})).toHaveAttribute("href", "https://lu.ma/salt-air-sunset-run-social");
  },
};

/** The full event, kept still for the visual baseline. */
export const AllFields: Story = {
  name: "All optional fields",
  render: () => <EventPageStory page={fullEventPage} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("link", {name: /^Salt Air Run Club/u})).toHaveAttribute("href", "/organizers/mumbai/salt-air-run-club/");
    await expect(canvas.getByRole("button", {name: "Share"})).toBeVisible();
  },
};

/** Where to book: a Catch event and an imported one. */
export const BookingCard: Story = {
  name: "Booking card",
  parameters: {catchComponent: {id: "event_booking_card", routeIds: ["event_detail_canonical"], states: ["catch-native", "external-source"]}},
  render: () => (
    <CatchRoot theme="day">
      <CatchPageBody gutter>
        <CatchStack collapseBelow="medium" direction="row" equal gap={24}>
          {[fullEventPage, importedEventPage].map((page) => buildEventPageView(page, eventPageFixtureNow)).map((view) => (
            <EventBookingCard catchEntry={bookStandIn(view)} key={view.eventId} onExternalClick={noop} view={view} />
          ))}
        </CatchStack>
      </CatchPageBody>
    </CatchRoot>
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("link", {name: /Get tickets on Luma/})).toHaveAttribute("target", "_blank");
  },
};

/**
 * The booking beside the page from 840px, and on a phone a docked bar with
 * the price that opens the card in a sheet. Open it at a phone width to see
 * the bar and the sheet.
 */
export const PhoneSheet: Story = {
  name: "Booking on a phone",
  parameters: {catchComponent: {id: "event_booking", routeIds: ["event_detail_canonical"],
    states: ["sticky-aside", "docked-bar", "phone-sheet", "external-source"]}},
  render: () => <EventPageStory page={fullEventPage} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    const open = canvas.queryByRole("button", {name: "Book"});
    if (!open) {
      await expect(canvas.getByRole("complementary", {name: "Booking"})).toBeVisible();
      return;
    }
    await expect(canvas.getByText("Sun 22 Nov, 5:45 AM · 13 places left")).toBeVisible();
    await userEvent.click(open);
    const sheet = await within(canvasElement.ownerDocument.body).findByRole("dialog", {name: "Half-marathon training: 15K"});
    await expect(within(sheet).getByRole("button", {name: "Book 1 · ₹299"})).toBeVisible();
    await userEvent.click(within(sheet).getByRole("button", {name: "Close"}));
    await waitFor(() => expect(sheet).not.toBeVisible());
  },
};

/**
 * A booking with no event page around it: a payment receipt, an offer, an
 * invitation on its way, or an event whose public page is gone. The same
 * booking card, beside a heading that says what it is for.
 */
export const PrivateBookingPage: Story = {
  name: "Private booking page",
  parameters: {catchComponent: {id: "event_booking_frame", routeIds: ["event_booking", "event_offer", "event_invite"],
    states: ["booking-steps"]}},
  render: () => (
    <EventBookingFrame body={publicCheckoutCopy.bookingBody} title={publicCheckoutCopy.bookingTitle}>
      <GuestEventEntryView controller={signedOut} eventId="story" />
    </EventBookingFrame>
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByRole("heading", {level: 1, name: publicCheckoutCopy.bookingTitle})).toBeVisible();
    await expect(canvas.getByLabelText("Mobile number")).toBeVisible();
  },
};

/** An invitation to an event sold on another site: where the guest goes and who keeps the booking, before they leave. */
export const InvitationElsewhere: Story = {
  name: "Invitation sold elsewhere",
  parameters: {catchComponent: {id: "event_invite_elsewhere", routeIds: ["event_invite"], states: ["external-step"]}},
  render: () => (
    <InviteElsewhere url="https://tickets.example.com/courtyard-social" landing={{eventId: "story", title: "Courtyard Social",
      startTimeMillis: Date.parse("2026-11-21T14:00:00.000Z"), endTimeMillis: Date.parse("2026-11-21T17:00:00.000Z"),
      locationName: "The Courtyard", destinationKind: "externalBooking",
      destinationUrl: "https://tickets.example.com/courtyard-social", sourceLabel: "Luma"}} />
  ),
  play: async ({canvasElement}) => {
    await expect(within(canvasElement).getByRole("link", {name: /Continue to Luma/})).toBeVisible();
  },
};
