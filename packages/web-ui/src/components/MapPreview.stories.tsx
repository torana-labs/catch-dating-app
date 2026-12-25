import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {ReferenceComparison} from "../stories/referenceScreens";
import {StoryPage, storyMapImage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchStack} from "./CatchStack";
import {CatchLegacyText} from "./CatchLegacyText";
import {MapPreview} from "./MapPreview";

const meta = {
  title: "Web UI/MapPreview",
  component: MapPreview,
  args: {fallbackLabel: "Carter Road jetty, Bandra West"},
} satisfies Meta<typeof MapPreview>;

export default meta;
type Story = StoryObj<typeof meta>;

const jetty = {latitude: 19.0656, longitude: 72.8226};
const label = "Route from Carter Road jetty to Bandstand and back";

function State({children, title}: {children: ReactNode; title: string}) {
  return (
    <CatchStack gap={12}>
      <span style={{display: "block", height: 160}}>{children}</span>
      <CatchLegacyText as="span" color="ink2" variant="bodyS">{title}</CatchLegacyText>
    </CatchStack>
  );
}

function States() {
  return (
    <CatchStack columns={3}>
      <State title="exact-location"><MapPreview coordinate={jetty} fallbackLabel={label} imageUrl={storyMapImage} /></State>
      <State title="missing-coordinate"><MapPreview fallbackLabel="Carter Road jetty, Bandra West" /></State>
      <State title="no map image"><MapPreview coordinate={jetty} fallbackLabel="Carter Road jetty, Bandra West" /></State>
    </CatchStack>
  );
}

/** catch.map_preview on the web: the provider's map, and the fallback without a coordinate or map. Light and dark. */
export const Contract: Story = {
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Light" as="section" block="band" padding="compact"><States /></CatchSurface>
      <CatchSurface aria-label="Dark" as="section" block="band" color="ink" padding="compact"><States /></CatchSurface>
    </StoryPage>
  ),
};

/** The event page's map card, framed. */
export const Reference: Story = {
  render: () => (
    <ReferenceComparison
      desktop={{capture: "event/catch_full/1280", height: 264, width: 660, x: 96, y: 1784}}
      label="Event map"
      phone={{capture: "event/catch_full/390", height: 176, width: 366, x: 12, y: 2238}}
      render={() => <MapPreview coordinate={jetty} fallbackLabel={label} framed imageUrl={storyMapImage} />}
    />
  ),
};
