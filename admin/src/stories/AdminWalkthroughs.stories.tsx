import type {Meta, StoryObj} from "@storybook/react-vite";
import {userEvent, within} from "storybook/test";
import type {WalkthroughsController} from "../features/walkthroughs/controllers/useWalkthroughsController";
import {WalkthroughsScreen} from "../features/walkthroughs/ui/WalkthroughsScreen";
import {sampleWalkthroughHours, sampleWalkthroughs, type WalkthroughBooking} from "../shared/api/walkthroughsApi";

const meta = {
  title: "Admin Dashboard/Walkthroughs",
  parameters: {catchComponentRegistry: {path: "design/admin/components.json"}},
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

const noop = () => undefined;
const samples = sampleWalkthroughs(Date.parse("2026-11-01T06:30:00.000Z"));
const upcoming = samples.filter((booking) => booking.status === "booked").slice(0, 2);
const hours = {...sampleWalkthroughHours, weeklyWindows: [{weekday: 2, start: "11:00", end: "13:00"}, {weekday: 4, start: "15:00", end: "18:00"}],
  closedDates: ["2026-11-09"]};

const controller = (bookings: WalkthroughBooking[], patch: object = {}) => ({view: "upcoming", setView: noop, bookings,
  list: {data: {bookings, truncated: false}, isError: false, refetch: noop}, hours, revision: 3, openSlotCount: 24, selected: null,
  confirm: noop, cancel: noop, saveHours: async () => null, isSaving: false, ...patch}) as unknown as WalkthroughsController;

const screen = (model: WalkthroughsController) => (
  <WalkthroughsScreen controller={model} selectedId={model.selected?.bookingId ?? null} onSelect={noop} />
);

export const WalkthroughToConfirmStory: Story = {
  name: "To confirm",
  parameters: {catchComponent: {id: "route_walkthroughs", states: ["to-confirm", "confirmed", "past", "empty", "load-error", "hours"]}},
  render: () => screen(controller(upcoming, {selected: upcoming[0]})),
};
export const WalkthroughConfirmedStory: Story = {
  name: "Confirmed",
  render: () => screen(controller(upcoming, {selected: upcoming[1]})),
};
export const WalkthroughsPastStory: Story = {
  name: "Past",
  render: () => screen(controller([samples[3]!, samples[2]!], {view: "past"})),
};
export const WalkthroughsEmptyStory: Story = {
  name: "None booked",
  render: () => screen(controller([])),
};
export const WalkthroughsErrorStory: Story = {
  name: "Could not load",
  render: () => screen(controller([], {list: {data: undefined, isError: true, refetch: noop}, hours: null})),
};
export const WalkthroughHoursStory: Story = {
  name: "Change hours",
  render: () => screen(controller(upcoming)),
  play: async ({canvasElement}) => {
    await userEvent.click(within(canvasElement).getByRole("button", {name: "Change hours"}));
  },
};
