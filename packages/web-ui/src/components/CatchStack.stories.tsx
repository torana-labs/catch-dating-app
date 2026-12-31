import {brand} from "@catch/brand";
import type {Meta, StoryObj} from "@storybook/react-vite";
import type {ReactNode} from "react";
import {catchStackGaps} from "./catchCoreVocabulary";
import {CatchChip} from "./CatchChip";
import {CatchRoot} from "./CatchRoot";
import {CatchStack, catchWebStackGaps} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";

const meta = {
  title: "Web UI/CatchStack",
  component: CatchStack,
  args: {children: null},
} satisfies Meta<typeof CatchStack>;

export default meta;
type Story = StoryObj<typeof meta>;

function State({label, children}: {label: string; children: ReactNode}) {
  return (
    <CatchStack gap={8}>
      <CatchText tone="secondary" variant="label-kicker">{label}</CatchText>
      {children}
    </CatchStack>
  );
}

function Tile({children}: {children: ReactNode}) {
  return <CatchSurface padding="sm"><CatchText variant="body-small">{children}</CatchText></CatchSurface>;
}

/** Two equal columns that stack below medium. */
function Collapsing() {
  return (
    <CatchStack collapseBelow="medium" direction="row" equal gap={16}>
      <Tile>Doors open at eight</Tile>
      <Tile>A longer second column that wraps onto more lines than the first</Tile>
    </CatchStack>
  );
}

/** catch.stack on the web: every gap (the website's own last), an equal row, a wrapping row, a hairline above, and a row collapsing on compact. */
export const Contract: Story = {
  render: () => (
    <CatchRoot size="expanded" theme="day">
      <CatchSurface block="plain" padding="lg">
        <CatchStack gap={32}>
          <State label="gaps">
            <CatchStack gap={12}>
              {[...catchStackGaps, ...catchWebStackGaps].map((gap) => (
                <CatchStack align="center" direction="row" gap={16} key={gap}>
                  <CatchText tone="tertiary" variant="label-code">{String(gap)}</CatchText>
                  <CatchStack direction="row" gap={gap}><Tile>A</Tile><Tile>B</Tile><Tile>C</Tile></CatchStack>
                </CatchStack>
              ))}
            </CatchStack>
          </State>
          <State label="equal">
            <CatchStack direction="row" equal gap={12}><Tile>One</Tile><Tile>Two, with more words in it</Tile><Tile>Three</Tile></CatchStack>
          </State>
          <State label="wrap">
            <CatchStack direction="row" gap={8} wrap>
              {["Run", "Dinner", "Games", "Courts", "Nights out", "Quizzes", "Padel", "Pickleball"].map((label) => <Tile key={label}>{label}</Tile>)}
            </CatchStack>
          </State>
          <State label="rail (E1)">
            <CatchStack gap={12}>
              <CatchStack direction="row" gap={24} railWidth="narrow"><Tile>The page takes the rest</Tile><Tile>A 380px booking rail</Tile></CatchStack>
              <CatchStack direction="row" gap={24} railSide="start" railWidth="wide"><Tile>A 420px organizer rail</Tile><Tile>The page takes the rest</Tile></CatchStack>
            </CatchStack>
          </State>
          <State label="columns (web)">
            <CatchStack gap={24}>
              <CatchStack columns={4}>{["When", "Where", "Price", "Bring"].map((label) => <Tile key={label}>{label}</Tile>)}</CatchStack>
              <CatchStack columns={3} compactColumns={2}>{["One", "Two", "Three"].map((label) => <Tile key={label}>{label}</Tile>)}</CatchStack>
            </CatchStack>
          </State>
          <State label="divider above (web)">
            <CatchStack dividerAbove direction="row" gap={12} justify="between"><Tile>Made with {brand.name}</Tile><Tile>Make a page like this</Tile></CatchStack>
          </State>
          <State label="collapse">
            <CatchStack gap={16}>
              <Collapsing />
              <CatchRoot size="compact" theme="day"><Collapsing /></CatchRoot>
            </CatchStack>
          </State>
        </CatchStack>
      </CatchSurface>
    </CatchRoot>
  ),
};

/** minShare breaks an equal row into full lines: four figures to one line, two lines of two, then a line each; three never leave one alone. */
export const MinShare: Story = {
  render: () => (
    <CatchRoot size="expanded" theme="day">
      <CatchSurface block="plain" padding="lg">
        <CatchStack gap={24}>
          {[480, 300, 160].map((width) => (
            <State key={width} label={`${width} wide`}>
              <div style={{maxWidth: "100%", width}}>
                <CatchStack gap={12}>
                  <CatchStack direction="row" equal gap={8} minShare={96}><Tile>Guests</Tile><Tile>Tables</Tile><Tile>Rooms</Tile><Tile>Trips</Tile></CatchStack>
                  <CatchStack direction="row" equal gap={8} minShare={104}><Tile>Coming</Tile><Tile>Maybe</Tile><Tile>Away</Tile></CatchStack>
                </CatchStack>
              </div>
            </State>
          ))}
        </CatchStack>
      </CatchSurface>
    </CatchRoot>
  ),
};

/** gap="section" is 28 on compact and 40 wider. */
export const SectionGap: Story = {
  render: () => (
    <CatchStack gap={0}>
      {(["compact", "expanded"] as const).map((size) => (
        <CatchRoot key={size} size={size} theme="day">
          <CatchSurface block="plain" padding="lg">
            <CatchStack gap="section"><Tile>{`Section, ${size}`}</Tile><Tile>Next section</Tile></CatchStack>
          </CatchSurface>
        </CatchRoot>
      ))}
    </CatchStack>
  ),
};

/** scrollOnCompact: a wrapping row of choices keeps one line on a phone and scrolls sideways. */
export const ScrollOnCompact: Story = {
  render: () => (
    <CatchStack gap={0}>
      {(["compact", "expanded"] as const).map((size) => (
        <div key={size} style={{maxWidth: size === "compact" ? 320 : 720}}>
          <CatchRoot size={size} theme="day">
            <CatchSurface block="plain" padding="lg">
              <CatchStack aria-label={`Formats, ${size}`} direction="row" gap={8} role="group" scrollOnCompact wrap>
                {["Everything", "Run clubs", "Dinners", "Games and quizzes", "Nights out"].map((label, index) => (
                  <CatchChip key={label} label={label} onPressed={() => undefined} selected={index === 0} />
                ))}
              </CatchStack>
            </CatchSurface>
          </CatchRoot>
        </div>
      ))}
    </CatchStack>
  ),
};
