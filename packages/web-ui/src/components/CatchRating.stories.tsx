import type {Meta, StoryObj} from "@storybook/react-vite";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchStack} from "./CatchStack";
import {CatchRating} from "./CatchRating";
import {CatchLegacyText} from "./CatchLegacyText";

const meta = {
  title: "Web UI/CatchRating",
  component: CatchRating,
  args: {label: "4 out of 5", value: 4},
} satisfies Meta<typeof CatchRating>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["organizer_listing_canonical", "event_detail_canonical"];

/** Every whole rating, at both sizes, on white, paper and ink. */
export const Ratings: Story = {
  parameters: {catchComponent: {id: "shared_star_rating", routeIds: storyRoutes, states: ["zero-to-five", "small", "medium", "on-paper", "on-ink"]}},
  render: () => (
    <StoryPage>
      {(["white", "paper", "ink"] as const).map((ground) => (
        <CatchSurface aria-label={`Ratings on ${ground}`} as="section" block="band" padding="compact" color={ground === "ink" ? "ink" : ground === "paper" ? "tile" : undefined} key={ground}>
          <CatchStack gap={12}>
            {[0, 1, 2, 3, 4, 5].map((value) => (
              <CatchStack align="center" direction="row" key={value} gap={12}>
                <CatchRating label={`${value} out of 5`} value={value} />
                <CatchRating label={`${value} out of 5`} size="m" value={value} />
                <CatchLegacyText as="span" color="ink2" variant="bodyS">{`${value} out of 5`}</CatchLegacyText>
              </CatchStack>
            ))}
          </CatchStack>
        </CatchSurface>
      ))}
    </StoryPage>
  ),
};

/** Fractions round to the nearest whole star, and values outside 0–5 clamp. */
export const Rounding: Story = {
  parameters: {catchComponent: {id: "shared_star_rating", routeIds: storyRoutes, states: ["rounding", "clamped"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Rounding" as="section" block="band" padding="compact">
        <CatchStack gap={12}>
          {[4.4, 4.5, 6, -1].map((value) => (
            <CatchStack align="center" direction="row" key={value} gap={12}>
              <CatchRating label={`Rated ${value}`} value={value} />
              <CatchLegacyText as="span" color="ink2" variant="bodyS">{`value ${value}`}</CatchLegacyText>
            </CatchStack>
          ))}
        </CatchStack>
      </CatchSurface>
    </StoryPage>
  ),
};
