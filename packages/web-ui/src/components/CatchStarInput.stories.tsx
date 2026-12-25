import type {Meta, StoryObj} from "@storybook/react-vite";
import {useId, useState} from "react";
import {expect, userEvent, within} from "storybook/test";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchStack} from "./CatchStack";
import {CatchStarInput} from "./CatchStarInput";
import {CatchLegacyText} from "./CatchLegacyText";

const meta = {
  title: "Web UI/CatchStarInput",
  component: CatchStarInput,
  args: {label: "How was it?", onChanged: () => undefined, optionLabel: (stars: number) => `${stars} stars`, value: 0},
} satisfies Meta<typeof CatchStarInput>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["organizer_listing_canonical"];

const optionLabel = (stars: number) => (stars === 1 ? "1 star" : `${stars} stars`);

function Choice({disabled = false, initial = 0}: {disabled?: boolean; initial?: number}) {
  const [value, setValue] = useState(initial);
  const headingId = useId();
  return (
    <CatchStack gap={12}>
      <CatchLegacyText as="span" id={headingId} variant="sectionTitle">How was it?</CatchLegacyText>
      <CatchStarInput disabled={disabled} labelledBy={headingId} onChanged={setValue} optionLabel={optionLabel} value={value} />
      <CatchLegacyText as="p" color="ink2" variant="bodyS">{value === 0 ? "No rating yet" : `Chosen: ${optionLabel(value)}`}</CatchLegacyText>
    </CatchStack>
  );
}

/** Unrated, rated and disabled, on the paper review form the board uses. */
export const States: Story = {
  parameters: {catchComponent: {id: "shared_star_input", routeIds: storyRoutes, states: ["unrated", "rated", "disabled", "on-paper"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Write a review" as="section" block="band" color="tile" padding="compact">
        <CatchStack gap={28}>
          <Choice />
          <Choice initial={4} />
          <Choice disabled initial={3} />
        </CatchStack>
      </CatchSurface>
    </StoryPage>
  ),
};

/** Clicks and arrow keys choose, through the native radios. */
export const Keyboard: Story = {
  parameters: {catchComponent: {id: "shared_star_input", routeIds: storyRoutes, states: ["keyboard", "pointer"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Rate" as="section" block="band" color="tile" padding="compact"><Choice /></CatchSurface>
    </StoryPage>
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getByRole("radio", {name: "3 stars"}));
    await expect(canvas.getByText("Chosen: 3 stars")).toBeVisible();
    await userEvent.keyboard("{ArrowRight}");
    await expect(canvas.getByRole("radio", {name: "4 stars"})).toBeChecked();
    await expect(canvas.getByText("Chosen: 4 stars")).toBeVisible();
  },
};
