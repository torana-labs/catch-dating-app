import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchRoot} from "./CatchRoot";
import {CatchScreenPreview} from "./CatchScreenPreview";
import {CatchStack} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";

// Neutral sample copy: the figures are placeholders, not measurements.
const card = {
  semanticsLabel: "A sample list screen with three rows",
  label: "Sample",
  title: "Sample list",
  subtitle: "Second line of sample copy",
  rows: [
    {title: "First row", subtitle: "A note", tag: "Ready", tone: "success" as const},
    {title: "Second row", subtitle: "A note", tag: "Waiting", tone: "warning" as const},
    {title: "Third row", subtitle: "A note", value: "7"},
  ],
};

const meta = {
  title: "Web UI/CatchScreenPreview",
  component: CatchScreenPreview,
  args: card,
} satisfies Meta<typeof CatchScreenPreview>;

export default meta;
type Story = StoryObj<typeof meta>;

/**
 * Every kind on an expanded page: a card, a card with a QR code, the
 * card on a phone, a phone and a tablet image, a photo with its tag and a
 * flat card, on the plain and the ink band (the screen keeps the day theme).
 */
export const Contract: Story = {
  render: () => (
    <CatchRoot size="expanded" theme="day">
      <CatchSurface block="band">
        <CatchStack collapseBelow="medium" direction="row" equal gap={24}>
          <CatchScreenPreview {...card} />
          <CatchScreenPreview
            qr="SAMPLE-01"
            semanticsLabel="A sample ticket screen"
            tilt="right"
            title="A sample ticket"
          />
        </CatchStack>
      </CatchSurface>
      <CatchSurface block="band" color="ink">
        <CatchStack collapseBelow="medium" direction="row" equal gap={24}>
          <CatchScreenPreview {...card} kind="phonecard" />
          <CatchScreenPreview kind="phone" semanticsLabel="A sample phone screen" />
          <CatchScreenPreview kind="tablet" semanticsLabel="A sample tablet screen" tilt="left" />
        </CatchStack>
      </CatchSurface>
      <CatchSurface block="band" color="tile">
        <CatchStack collapseBelow="medium" direction="row" equal gap={24}>
          <CatchScreenPreview kind="photo" semanticsLabel="A sample photo" tag="Replace with real photography" />
          <CatchScreenPreview {...card} flat />
        </CatchStack>
      </CatchSurface>
    </CatchRoot>
  ),
};

export const Card: Story = {};
export const PhoneCard: Story = {args: {kind: "phonecard"}};
export const Flat: Story = {args: {flat: true}};
export const Poster: Story = {args: {poster: {label: "Quiz night", ground: "yellow"}}};
