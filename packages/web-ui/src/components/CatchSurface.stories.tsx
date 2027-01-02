import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {catchFormats, catchSurfaceBlocks, type CatchSurfaceColor} from "./catchCoreVocabulary";
import {useCatch} from "./catchRootContext";
import {CatchRoot} from "./CatchRoot";
import {CatchStack} from "./CatchStack";
import {type CatchWebBandColor, CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchSurface",
  component: CatchSurface,
  args: {children: null},
} satisfies Meta<typeof CatchSurface>;

export default meta;
type Story = StoryObj<typeof meta>;

/** Names the ground the content sits on, so each state shows what its block tells its children. */
function Ground({title}: {title: string}) {
  const {ground} = useCatch();
  return (
    <CatchStack gap={2}>
      <CatchText variant="title-row">{title}</CatchText>
      <CatchText variant="body-meta">{`On ${ground}`}</CatchText>
    </CatchStack>
  );
}

function State({label, children}: {label: string; children: ReactNode}) {
  return (
    <CatchStack gap={8}>
      <CatchText tone="secondary" variant="label-kicker">{label}</CatchText>
      {children}
    </CatchStack>
  );
}

const bandColours: Array<CatchSurfaceColor | CatchWebBandColor | undefined> = [undefined, "tile", "ink", ...catchFormats, "indigo"];

function PressableSurface() {
  return (
    <CatchStack gap={8}>
      <CatchSurface href="#surface">
        <CatchText variant="title-row">A tile that links</CatchText>
      </CatchSurface>
    </CatchStack>
  );
}

/**
 * catch.surface on the web: the five blocks, a tile in a tile, a tile in a
 * spotlight of each format, floating on night, a band in each color, and a
 * pressable block.
 */
export const Contract: Story = {
  render: () => (
    <CatchRoot size="expanded" theme="day">
      <CatchStack gap={32}>
        <CatchSurface block="plain" padding="lg">
          <CatchStack gap={24}>
            <State label="five-blocks">
              <CatchStack direction="row" equal gap={16}>
                {catchSurfaceBlocks.filter((block) => block !== "band").map((block) => (
                  <CatchSurface block={block} key={block}><Ground title={block} /></CatchSurface>
                ))}
              </CatchStack>
            </State>
            <State label="tile-in-tile">
              <CatchSurface><Ground title="Tile" /><CatchSurface><Ground title="Nested tile" /></CatchSurface></CatchSurface>
            </State>
            <State label="tile-in-spotlight">
              <CatchStack direction="row" equal gap={12} wrap>
                {catchFormats.map((format) => (
                  <CatchSurface block="spotlight" color={format} key={format}>
                    <Ground title={format} />
                    <CatchSurface><CatchText variant="body-small">A tile on the colour</CatchText></CatchSurface>
                  </CatchSurface>
                ))}
                <CatchSurface block="spotlight" color="ink">
                  <Ground title="ink" />
                  <CatchSurface><CatchText variant="body-small">A tile on ink</CatchText></CatchSurface>
                </CatchSurface>
              </CatchStack>
            </State>
            <State label="floating-on-night">
              <CatchRoot size="expanded" theme="night">
                <CatchSurface block="plain" padding="lg">
                  <CatchSurface block="floating"><Ground title="Floating on night" /></CatchSurface>
                </CatchSurface>
              </CatchRoot>
            </State>
            <State label="pressable"><PressableSurface /></State>
          </CatchStack>
        </CatchSurface>
        <State label="band-colours">
          <CatchStack gap={0}>
            {bandColours.map((color) => (
              <CatchSurface block="band" color={color} key={color ?? "ground"}>
                <Ground title={`Band ${color ?? "ground"}`} />
              </CatchSurface>
            ))}
          </CatchStack>
        </State>
      </CatchStack>
    </CatchRoot>
  ),
};

/** A page's own body in a band: the short band, the long page and the organizer page's narrower column. */
export const PageBands: Story = {
  render: () => (
    <CatchRoot theme="day">
      <CatchSurface block="band" color="courts" padding="compact"><Ground title="Compact" /><Ground title="Its parts keep this gap" /></CatchSurface>
      <CatchSurface block="band" padding="page"><Ground title="Page" /><Ground title="Its parts keep this gap" /></CatchSurface>
      <CatchSurface bandWidth="profile" block="band" color="tile" padding="page"><Ground title="Page, profile width" /></CatchSurface>
    </CatchRoot>
  ),
};

/** href makes the whole block one link. */
export const Pressable: Story = {
  render: () => <CatchRoot theme="day"><CatchSurface block="plain" padding="lg"><PressableSurface /></CatchSurface></CatchRoot>,
};
