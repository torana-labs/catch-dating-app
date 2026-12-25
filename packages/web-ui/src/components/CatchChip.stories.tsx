import type {Meta, StoryObj} from "@storybook/react-vite";
import {type CSSProperties, type ReactNode, useState} from "react";
import {expect, userEvent, within} from "storybook/test";
import {CatchChip, type CatchChipData} from "./CatchChip";
import {CatchGap} from "./CatchGap";
import {CatchPageBody} from "./CatchPageBody";
import {CatchRoot} from "./CatchRoot";
import {CatchStack} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";
const glyph = <svg aria-hidden="true" focusable="false" viewBox="0 0 24 24"><path d="m6 12 4 4 8-9" /></svg>;
const data: CatchChipData = {label: "Pickleball", icon: glyph, accent: "pickleball"};
const noop = () => {};
const meta = {title: "Web UI/CatchChip", component: CatchChip, args: {recipe: "tag", label: "Tonight"}} satisfies Meta<typeof CatchChip>;
export default meta;
type Story = StoryObj<typeof meta>;
function States() {
  return <CatchGap size="formField">
    <CatchGap direction="horizontal" size="inline" wrap>
      <CatchChip recipe="tag" label="Tonight" /><CatchChip recipe="tag" label="Weekend" leading={glyph} />
      <CatchChip recipe="selectable" label="Resting" selected={false} onChanged={noop} />
      <CatchChip recipe="selectable" label="Selected" selected onChanged={noop} />
      <CatchChip recipe="selectable" label="Disabled" selected={false} enabled={false} onChanged={noop} />
      <CatchChip recipe="selectable" label="Accent" selected accent="running" onChanged={noop} />
      <CatchChip recipe="selectable" label="With icon" selected={false} leading={glyph} onChanged={noop} />
      <CatchChip recipe="removable" label="Rooftop" onRemove={noop} />
      <CatchChip recipe="activity" data={data} /><CatchChip recipe="activity" data={data} emphasis="solid" />
      <CatchChip recipe="activity" data={{...data, label: "Dinner", accent: "dinner"}} onTap={noop} />
    </CatchGap>
    <CatchGap direction="horizontal" size="inline" wrap role="radiogroup" aria-label="Single choice">
      <CatchChip recipe="choice" label="Single" mode="single" selected onPressed={noop} />
    </CatchGap>
    <CatchGap direction="horizontal" size="inline" wrap>
      <CatchChip recipe="choice" label="Multiple" mode="multiple" selected onPressed={noop} />
      <CatchChip recipe="choice" label="Disabled choice" mode="multiple" selected={false} onPressed={null} />
    </CatchGap>
    <div style={{maxWidth: "180px"}}><CatchChip recipe="tag" label="A very long passive metadata label" /></div>
  </CatchGap>;
}
function InteractiveChip() {
  const [selected, setSelected] = useState(false);
  return <CatchChip recipe="selectable" label="Nearby" selected={selected} onChanged={setSelected} />;
}
/** The system Chip: each kind, dots, a format fill when chosen, sizes, and its look on a tile and a format colour. */
function SystemChips() {
  const row = (label: string, chips: ReactNode) => (
    <CatchStack gap={8}><CatchText tone="secondary" variant="label-kicker">{label}</CatchText><CatchStack direction="row" gap={8} wrap>{chips}</CatchStack></CatchStack>
  );
  const set = <>
    <CatchChip label="Everything" onPressed={noop} selected />
    <CatchChip dot="run" label="Run clubs" onPressed={noop} />
    <CatchChip colourWhenSelected dot="games" kind="choice" label="Games and mixers" onPressed={noop} selected />
    <CatchChip count={12} label="Waiting" onPressed={noop} />
  </>;
  return (
    <CatchRoot size="expanded" theme="day">
      <CatchSurface block="plain" padding="lg">
        <CatchStack gap={24}>
          {row("filter", <><CatchChip label="Nearby" onPressed={noop} /><CatchChip label="Selected" onPressed={noop} selected /><CatchChip disabled label="Disabled" onPressed={noop} /></>)}
          {row("choice", <div aria-label="Formats" role="radiogroup"><CatchStack direction="row" gap={8}><CatchChip kind="choice" label="Under 20" onPressed={noop} selected /><CatchChip kind="choice" label="20 to 50" onPressed={noop} /></CatchStack></div>)}
          {row("dot", <><CatchChip dot="run" label="Run" onPressed={noop} /><CatchChip dot="dinner" label="Dinner" onPressed={noop} /><CatchChip dot="nightsOut" label="Nights out" onPressed={noop} selected /></>)}
          {row("colour-when-selected", <>{(["run", "dinner", "games", "courts", "nightsOut"] as const).map((format) => <CatchChip colourWhenSelected dot={format} key={format} kind="choice" label={format} onPressed={noop} selected />)}</>)}
          {row("input", <CatchChip kind="input" label="Bandra" onRemove={noop} />)}
          {row("link", <CatchChip href="#" kind="link" label="See all" leadingIcon="explore" />)}
          {row("tag", <><CatchChip kind="tag" label="Tonight" /><CatchChip dot="run" kind="tag" label="Run club" size="sm" /></>)}
          {row("sizes", <><CatchChip label="Medium" onPressed={noop} /><CatchChip label="Small" onPressed={noop} size="sm" /></>)}
          {row("on-tile", <CatchSurface padding="md"><CatchStack direction="row" gap={8} wrap>{set}</CatchStack></CatchSurface>)}
          {row("on-colour", <CatchSurface block="spotlight" color="courts"><CatchStack direction="row" gap={8} wrap>{set}</CatchStack></CatchSurface>)}
        </CatchStack>
      </CatchSurface>
    </CatchRoot>
  );
}
export const Contract: Story = {render: () => <>
  <SystemChips />
  <CatchText as="h2" variant="title-bar">recipes</CatchText>
  <CatchPageBody constrainToContentWidth><States /></CatchPageBody>
  <div data-catch-theme="dark" style={{background: "var(--catch-theme-bg)"}}><CatchPageBody constrainToContentWidth><States /></CatchPageBody></div>
</>};
export const Passive: Story = {};
export const Selectable: Story = {render: () => <InteractiveChip />};
export const Choices: Story = {render: () => <div role="radiogroup" aria-label="Activities"><CatchChip recipe="choice" label="Dinner" selected mode="single" onPressed={noop} /></div>};
export const Removable: Story = {render: () => <CatchChip recipe="removable" label="Rooftop" onRemove={noop} />};
export const ActivitySoft: Story = {render: () => <CatchChip recipe="activity" data={data} />};
export const ActivitySolid: Story = {render: () => <CatchChip recipe="activity" data={data} emphasis="solid" />};
export const LargeText: Story = {render: () => <div style={{"--catch-typography-web-secondary-size": "28px", "--catch-typography-web-secondary-line-height": "40px", "--catch-typography-web-field-value-size": "32px", "--catch-typography-web-field-value-line-height": "48px"} as CSSProperties}><States /></div>};
export const Interactive: Story = {
  render: () => <InteractiveChip />,
  play: async ({canvasElement}) => {
    const control = within(canvasElement).getByRole("button", {name: "Nearby"});
    await expect(control).toHaveAttribute("aria-pressed", "false");
    await userEvent.click(control); await expect(control).toHaveAttribute("aria-pressed", "true");
    control.focus(); await userEvent.keyboard(" ");
    await expect(control).toHaveAttribute("aria-pressed", "false");
  },
};

// Every pigment and affected recipe participates in browser contrast enforcement.
export const AllActivities: Story = {render: () => <>
  {(["light", "dark"] as const).map((theme) => <div key={theme} data-catch-theme={theme} style={{background: "var(--catch-theme-bg)"}}>
    <CatchPageBody constrainToContentWidth><CatchGap size="formField">
      {(["social-run", "running", "walking", "pickleball", "padel", "tennis", "badminton", "cycling", "spin-class", "yoga", "strength-training", "dinner", "pub-quiz", "bar-crawl", "singles-mixer", "open-activity"] as const).map((accent) => <CatchGap key={accent} direction="horizontal" size="inline" wrap>
        <CatchChip recipe="activity" data={{label: `${accent} soft`, icon: glyph, accent}} />
        <CatchChip recipe="activity" data={{label: `${accent} solid`, icon: glyph, accent}} emphasis="solid" />
        <CatchChip recipe="selectable" label={`${accent} selected`} selected accent={accent} onChanged={noop} />
      </CatchGap>)}
    </CatchGap></CatchPageBody>
  </div>)}
</>};
