import type {Meta, StoryObj} from "@storybook/react-vite";
import {ReferenceComparison} from "../stories/referenceScreens";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchStack} from "./CatchStack";
import {CatchQrCode} from "./CatchQrCode";
import {CatchLegacyText} from "./CatchLegacyText";

const meta = {
  title: "Web UI/CatchQrCode",
  component: CatchQrCode,
  args: {label: "QR code for driftwoodbayrunners.example", value: "https://driftwoodbayrunners.example"},
} satisfies Meta<typeof CatchQrCode>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["home", "organizer_listing_canonical"];

const caption = (text: string) => <CatchLegacyText as="span" color="ink2" variant="bodyS">{text}</CatchLegacyText>;

/** The three sizes, and a long and a non-Latin value, which grow the code's version. */
export const Sizes: Story = {
  parameters: {catchComponent: {id: "shared_qr_code", routeIds: storyRoutes, states: ["small", "medium", "large", "long-value", "utf-8"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="QR codes" as="section" block="band" color="tile" padding="compact">
        <CatchStack align="end" direction="row" gap={28} wrap>
          {(["s", "m", "l"] as const).map((size) => (
            <CatchStack key={size} gap={8}>
              <CatchQrCode label={`QR code for driftwoodbayrunners.example, size ${size}`} size={size} value="https://driftwoodbayrunners.example" />
              {caption(`Size ${size}`)}
            </CatchStack>
          ))}
          <CatchStack gap={8}>
            <CatchQrCode label="QR code for a long event link" value="https://joinoutmore.com/events/driftwood-bay-runners/half-marathon-training-15k-sunday-23-november?utm_source=poster" />
            {caption("Long link")}
          </CatchStack>
          <CatchStack gap={8}>
            <CatchQrCode label="QR code for a Hindi link" value="https://joinoutmore.com/मुंबई/रन-क्लब" />
            {caption("UTF-8 link")}
          </CatchStack>
        </CatchStack>
      </CatchSurface>
    </StoryPage>
  ),
};

/** On the ink ground the code keeps ink on white, so cameras still read it. */
export const OnInk: Story = {
  parameters: {catchComponent: {id: "shared_qr_code", routeIds: storyRoutes, states: ["on-ink"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="On ink" as="section" block="band" color="ink" padding="compact">
        <CatchQrCode label="QR code for the Outmore app" size="l" value="https://joinoutmore.com/app" />
      </CatchSurface>
    </StoryPage>
  ),
};

/** The homepage's "Scan to get the app" card. */
export const Reference: Story = {
  parameters: {catchComponent: {id: "shared_qr_code", routeIds: storyRoutes, states: ["board-reference"]}},
  render: () => (
    <ReferenceComparison
      desktop={{capture: "home/mumbai_live/1280", height: 236, width: 208, x: 956, y: 5534}}
      label="QR code"
      render={() => (
        <CatchStack align="center" gap={8}>
          <CatchQrCode label="QR code for the Outmore app" size="l" value="https://joinoutmore.com/app" />
          <CatchLegacyText as="span" variant="supportingStrong">Scan to get the app</CatchLegacyText>
        </CatchStack>
      )}
    />
  ),
};
