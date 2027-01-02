import type {Meta, StoryObj} from "@storybook/react-vite";
import {useState} from "react";
import {CatchPageTabBar} from "./CatchPageTabBar";
import {CatchRoot} from "./CatchRoot";

const meta = {
  title: "Web UI/CatchPageTabBar",
  component: CatchPageTabBar,
  args: {label: "Money", options: [{value: "bills", label: "Bills"}], selected: "bills"},
} satisfies Meta<typeof CatchPageTabBar>;

export default meta;
type Story = StoryObj<typeof meta>;

function Views({fill, size, label}: {fill?: boolean; size?: "md" | "sm"; label: string}) {
  const [active, setActive] = useState("bills");
  return (
    <CatchPageTabBar
      selected={active}
      fill={fill}
      options={[{value: "bills", label: "Bills", count: 4}, {value: "bookings", label: "Bookings"}, {value: "refunds", label: "Refunds", count: 1}]}
      label={label}
      onChanged={setActive}
      size={size}
    />
  );
}

/** catch.tab_rail on the web: views with counts, filled with a sliding pill, small, and a narrow bar that scrolls. */
export const Contract: Story = {
  render: () => (
    <div style={{display: "grid", gap: 16, gridTemplateColumns: "minmax(0, 1fr)", maxWidth: 480}}>
      <Views label="Money views" />
      <CatchPageTabBar label="Edit or preview" onChanged={() => undefined} options={[{value: "edit", label: "Edit"}, {value: "preview", label: "Preview"}]} selected="edit" />
      <CatchPageTabBar label="Period" onChanged={() => undefined} options={["Day", "Week", "Month", "Year"].map((label) => ({value: label, label}))} selected="Week" />
      <Views fill label="Money views, filled" />
      <Views label="Money views, small" size="sm" />
      <div style={{width: 200}}><Views label="Money views, narrow" /></div>
    </div>
  ),
};

/** In a form: not answered yet, answered, and one to a line where the words need it. */
export const Answer: Story = {
  render: () => (
    <div style={{display: "grid", gap: 16, maxWidth: 350}}>
      <CatchPageTabBar answer label="Pace" onChanged={() => undefined} options={["Relaxed", "Brisk"].map((label) => ({value: label, label}))} selected={null} />
      <CatchPageTabBar answer label="Pace, answered" onChanged={() => undefined} options={["Relaxed", "Brisk"].map((label) => ({value: label, label}))} selected="Brisk" />
      <CatchPageTabBar answer label="How often" onChanged={() => undefined} options={["Every week, rain or shine", "About once a month", "Whenever a friend drags me along"].map((label) => ({value: label, label}))} selected="About once a month" />
    </div>
  ),
};

/** On a phone a wrapping bar breaks into lines, so a visitor sees every choice at once. */
export const Wrapping: Story = {
  render: () => (
    <CatchRoot size="compact" theme="day">
      <div style={{width: 350}}>
        <CatchPageTabBar label="Sample formats" onChanged={() => undefined} options={["First format", "Second", "A third format", "Fourth", "Fifth format"].map((label) => ({value: label, label}))} selected="Second" wrap />
      </div>
    </CatchRoot>
  ),
};
