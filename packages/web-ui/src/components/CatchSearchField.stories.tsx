import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, userEvent, within} from "storybook/test";
import {type CSSProperties, useState} from "react";
import {CatchSearchField, type CatchSearchFieldCopy} from "./CatchSearchField";
import {CatchStack} from "./CatchStack";
import {CatchPageBody} from "./CatchPageBody";

const copy: CatchSearchFieldCopy = {
  searchLabel: "Search organizers",
  clearTooltip: (placeholder) => `Clear ${placeholder}`,
};
const meta = {
  title: "Web UI/CatchSearchField",
  component: CatchSearchField,
  args: {copy},
} satisfies Meta<typeof CatchSearchField>;
export default meta;
type Story = StoryObj<typeof meta>;

function Searching() {
  const [query, setQuery] = useState("");
  return <CatchSearchField copy={copy} value={query} onChanged={setQuery} />;
}
function States() {
  return <CatchStack gap={16}>
    <CatchSearchField copy={copy} />
    <CatchSearchField copy={copy} value="Fort Greene Run Club" />
    <CatchSearchField copy={copy} placeholder="Search paid-event organizers" />
  </CatchStack>;
}
export const Contract: Story = {
  render: () => <>
    <CatchPageBody constrainToContentWidth><States /></CatchPageBody>
    <div data-catch-theme="dark" style={{background: "var(--catch-theme-bg)"}}>
      <CatchPageBody constrainToContentWidth><States /></CatchPageBody>
    </div>
  </>,
};
export const Empty: Story = {};
export const Filled: Story = {args: {value: "Delhi"}};
export const Focused: Story = {args: {autofocus: true}};
export const LargeText: Story = {
  render: () => <div style={{"--catch-typography-web-secondary-size": "28px", "--catch-typography-web-secondary-line-height": "40px"} as CSSProperties}><States /></div>,
};

export const Interactive: Story = {
  render: () => <Searching />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    const input = canvas.getByRole("searchbox");
    await userEvent.type(input, "Delhi");
    await expect(input).toHaveValue("Delhi");
    await userEvent.click(canvas.getByRole("button", {name: "Clear Search organizers"}));
    await expect(input).toHaveValue("");
    await expect(input).toHaveFocus();
    await expect(canvas.queryByRole("button")).not.toBeInTheDocument();
  },
};
