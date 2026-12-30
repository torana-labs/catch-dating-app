import {CatchPaneLayout, CatchRoot, CatchStack} from "@catch/web-ui";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, userEvent, within} from "storybook/test";
import {eventPhotosCopy} from "../content/eventPhotos";
import type {EventPhotosController} from "../features/eventPhotos/controllers/useEventPhotos";
import {EventPhotosView} from "../features/eventPhotos/ui/EventPhotos";
import {EventUpdateEmailPanel} from "../features/eventRuntime/ui/EventUpdateEmailPanel";
import type {EventPhoto} from "../shared/firebase/firebase";

// Photos from an event on the guest's live page, and asking for an email so
// its messages reach a guest without the app. Everything is made up.
const noop = () => undefined;
const viewports = {
  photosPhone: {name: "Photos · phone 390", styles: {width: "390px", height: "900px"}, type: "mobile"},
} as const;
const meta = {
  title: "Marketing Website/Event photos",
  parameters: {viewport: {options: viewports}},
  globals: {viewport: {value: "photosPhone", isRotated: false}},
} satisfies Meta;
export default meta;
type Story = StoryObj<typeof meta>;

const photos: EventPhoto[] = [
  ["/assets/marketing/home-dinner.jpg", 3, 4], ["/assets/events/social-run-music-hero-960.jpg", 960, 640],
  ["/assets/marketing/catch-hero-event-1680.jpg", 1680, 1120],
].map(([url, width, height], index) => ({
  photoId: `photo-${index}`, thumbnailUrl: String(url), displayUrl: String(url), width: Number(width), height: Number(height),
  uploadedByUid: `guest-${index}`, createdAtMillis: 0, addedBy: index === 2 ? "host" : "guest", mine: index === 0,
  status: index === 0 ? "held" : "shown",
}));

const view = (over: Partial<EventPhotosController> = {}, album: Partial<NonNullable<EventPhotosController["album"]>> = {}): Pick<Story, "render"> => {
  const controller: EventPhotosController = {
    album: {eventId: "sunday-doubles", organizerName: "Paper Lantern Club", access: "guest", maxPhotos: 20, photos, urlsExpireAtMillis: 0,
      canAdd: true, guestPhotos: true, ...album},
    online: true, uploads: [], message: "", status: "ready", canAdd: true, isFull: false, busy: false, retry: noop, add: noop,
    retryUploads: noop, dismissRefused: noop, remove: async () => "", report: async () => "", ...over,
  };
  return {render: () => page(<EventPhotosView controller={controller} />)};
};
const page = (children: React.ReactNode) => (
  <CatchRoot theme="night">
    <CatchPaneLayout main={<CatchStack gap={16}>{children}</CatchStack>} pattern="reading" />
  </CatchRoot>
);
const file = new File([], "photo.jpg");

export const Shared: Story = {
  ...view(),
  parameters: {catchComponent: {id: "event_guest_photos", states: ["shared", "none-yet", "uploading", "from-host", "offline", "failed", "own-photo", "report"]}},
  play: async ({canvasElement}) => {
    await expect(within(canvasElement).getByText(eventPhotosCopy.waiting)).toBeVisible();
  },
};
export const NoneYet: Story = view({}, {photos: []});
export const Uploading: Story = view({uploads: [
  {id: "a", file, state: "adding"}, {id: "b", file, state: "adding"}, {id: "c", file, state: "failed"}, {id: "d", file, state: "refused"},
]});
export const FromHost: Story = view({canAdd: false}, {guestPhotos: false, canAdd: false, photos: photos.slice(1)});
export const Offline: Story = view({online: false});
export const Failed: Story = view({album: null, status: "failed", canAdd: false});
const opens = (name: string, then?: string): Story["play"] => async ({canvasElement}) => {
  const document = within(canvasElement.ownerDocument.body);
  await userEvent.click(within(canvasElement).getByRole("button", {name}));
  if (then) await userEvent.click(await document.findByRole("button", {name: then}));
};
export const OwnPhoto: Story = {...view(), play: opens(`${eventPhotosCopy.photoLabel(1, 3)}. ${eventPhotosCopy.waiting}`)};
export const Report: Story = {...view(), play: opens(eventPhotosCopy.photoLabel(2, 3), eventPhotosCopy.report)};

export const UpdatesByEmail: Story = {
  render: () => page(<EventUpdateEmailPanel email={null} eventId="sunday-doubles" uid="guest-1" />),
  parameters: {catchComponent: {id: "event_update_email", states: ["email"]}},
};
