import type {Meta, StoryObj} from "@storybook/react-vite";
import {useState, type ReactNode} from "react";
import {expect, userEvent, within} from "storybook/test";
import {CatchChoiceTile} from "./CatchChoiceTile";
import {CatchStack} from "./CatchStack";
import {CatchText} from "./CatchText";
const noop = () => {};
const meta = {title: "Web UI/CatchChoiceTile", component: CatchChoiceTile,
  args: {title: "Public activity", subtitle: "Anyone can request a place", onTap: noop},
} satisfies Meta<typeof CatchChoiceTile>;
export default meta;
type Story = StoryObj<typeof CatchChoiceTile>;
function State({label, children}: {label: string; children: ReactNode}) {
  return <CatchStack gap={8}>
    <CatchText tone="secondary" variant="label-kicker">{label}</CatchText>
    {children}
  </CatchStack>;
}
function States() {
  return <CatchStack gap={8}><div role="radiogroup" aria-label="Activity visibility">
    <CatchStack gap={8}>
      <State label="default">
        <CatchChoiceTile title="Public activity" subtitle="Anyone can request a place" onTap={noop} />
        <CatchChoiceTile title="A complete activity name that wraps at smaller viewports and larger text scales"
          subtitle="The entire explanation stays inside the checked target without truncation or a separate nested action." onTap={noop} />
      </State>
      <State label="selected"><CatchChoiceTile title="Members activity" subtitle="Only current club members can request a place" selected onTap={noop} /></State>
      <State label="focused">
        <CatchChoiceTile title="Keyboard focus target" subtitle="The focus edge is thicker without changing layout." onTap={noop} />
      </State>
      <State label="disabled-by-null-action">
        <CatchChoiceTile title="Disabled public" />
        <CatchChoiceTile title="Disabled selected" selected />
      </State>
    </CatchStack>
  </div></CatchStack>;
}
// Contract states, each labelled, in each theme: default, selected, focused (the play moves
// keyboard focus onto the first tile) and disabled-by-null-action.
export const Contract: Story = {
  render: () => <><States /><div data-catch-theme="dark" style={{background: "var(--catch-theme-bg)"}}><States /></div></>,
  play: async ({canvasElement}) => {
    // Tab past the two default tiles and the selected one onto the focused state's tile.
    for (let step = 0; step < 4; step += 1) await userEvent.tab();
    await expect(within(canvasElement).getAllByRole("radio", {name: "Keyboard focus target"})[0]).toHaveFocus();
  },
};
export const Unselected: Story = {render: (args) => <div role="radiogroup" aria-label="Visibility"><CatchChoiceTile {...args} /></div>};
export const Selected: Story = {args: {selected: true}, render: Unselected.render};
export const Disabled: Story = {args: {onTap: null}, render: Unselected.render};
export const DisabledSelected: Story = {args: {onTap: null, selected: true}, render: Unselected.render};
function InteractiveChoice() {
  const [selected, setSelected] = useState(false);
  return <div role="radiogroup" aria-label="Visibility"><CatchChoiceTile title="Public activity" selected={selected} onTap={() => setSelected(true)} /></div>;
}
export const Interactive: Story = {render: () => <InteractiveChoice />, play: async ({canvasElement}) => {
  const target = within(canvasElement).getByRole("radio", {name: "Public activity"});
  target.focus(); await userEvent.keyboard(" "); await expect(target).toHaveAttribute("aria-checked", "true");
}};
