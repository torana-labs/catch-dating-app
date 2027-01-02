import type {Meta, StoryObj} from "@storybook/react-vite";
import {useState} from "react";
import {expect, userEvent, within} from "storybook/test";
import {CatchAnswerInput} from "./CatchAnswerInput";
import {CatchRoot} from "./CatchRoot";
import {CatchStack} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";

type Reply = "yes" | "maybe" | "no";
const replies = [{value: "yes", label: "Coming"}, {value: "maybe", label: "Maybe"}, {value: "no", label: "Can't make it"}] as const;
const noop = () => undefined;

const meta = {title: "Web UI/CatchAnswerInput", component: CatchAnswerInput} satisfies Meta<typeof CatchAnswerInput>;
export default meta;
type Story = StoryObj;

function Question({id, name, value, locked = false}: {id: string; name: string; value: Reply | null; locked?: boolean}) {
  return (
    <CatchStack gap={8}>
      <CatchText id={id} variant="label-action">{name}</CatchText>
      <CatchAnswerInput labelledBy={id} onChanged={locked ? null : noop} options={replies} value={value} />
    </CatchStack>
  );
}

/** No answer yet, one given, one that can't change; on the page, on a tile, and where the three don't fit one line. */
export const Contract: Story = {
  render: () => (
    <CatchRoot size="expanded" theme="day">
      <CatchStack gap={24}>
        <Question id="unanswered" name="Not answered" value={null} />
        <Question id="answered" name="Answered" value="yes" />
        <Question id="locked" name="Locked" locked value="maybe" />
        <CatchSurface block="tile"><Question id="on-tile" name="On a tile" value="no" /></CatchSurface>
        <div style={{maxWidth: 280}}><Question id="narrow" name="Two to a line" value="yes" /></div>
        <div style={{maxWidth: 120}}><Question id="narrowest" name="One to a line" value="yes" /></div>
      </CatchStack>
    </CatchRoot>
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    const lines = (name: string) => within(canvas.getByRole("group", {name})).getAllByRole("button")
      .map((button) => Math.round(button.getBoundingClientRect().top)).filter((top, index, all) => all.indexOf(top) === index).length;
    await expect([lines("Answered"), lines("Two to a line"), lines("One to a line")]).toEqual([1, 2, 3]);
    for (const button of canvas.getAllByRole("button")) await expect(button.scrollWidth).toBeLessThanOrEqual(button.clientWidth);
  },
};

function Asking() {
  const [value, setValue] = useState<Reply | null>(null);
  return <CatchStack gap={8}><CatchText id="asking" variant="label-action">Asha</CatchText>
    <CatchAnswerInput labelledBy="asking" onChanged={setValue} options={replies} value={value} /></CatchStack>;
}

/** Another answer takes the first one's place. */
export const Interaction: Story = {
  render: () => <CatchRoot size="expanded" theme="day"><Asking /></CatchRoot>,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getByRole("button", {name: "Coming"}));
    await userEvent.click(canvas.getByRole("button", {name: "Maybe"}));
    await expect(canvas.getByRole("button", {name: "Coming"})).toHaveAttribute("aria-pressed", "false");
    await expect(canvas.getByRole("button", {name: "Maybe"})).toHaveAttribute("aria-pressed", "true");
  },
};
