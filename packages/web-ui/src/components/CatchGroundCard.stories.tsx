import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, userEvent, within} from "storybook/test";
import {ReferenceComparison} from "../stories/referenceScreens";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchButton} from "./CatchButton";
import {CatchField} from "./CatchField";
import {CatchStack} from "./CatchStack";
import {CatchGroundCard} from "./CatchGroundCard";
import {CatchQrCode} from "./CatchQrCode";
import {CatchText} from "./CatchText";
import {grounds} from "./palette";

const meta = {
  title: "Web UI/CatchGroundCard",
  component: CatchGroundCard,
  args: {children: "A card on a ground"},
} satisfies Meta<typeof CatchGroundCard>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["organizer_listing_canonical"];

/** Every ground at the regular padding, and the compact and spacious paddings. */
export const Grounds: Story = {
  parameters: {catchComponent: {id: "shared_ground_card", routeIds: storyRoutes, states: ["grounds", "compact", "spacious", "dark-ground", "outlined"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Grounds" as="section" block="band" padding="compact">
        <CatchStack gap={28}>
          <CatchStack columns={3}>
            {grounds.map((ground) => (
              <CatchGroundCard ground={ground} key={ground}>
                <CatchStack gap={4}>
                  <CatchText as="p" tone="primary" variant="title-row">{`On ${ground}`}</CatchText>
                  <CatchText as="p" tone="secondary" variant="body-small">Library text takes the ground’s inks.</CatchText>
                </CatchStack>
              </CatchGroundCard>
            ))}
          </CatchStack>
          <CatchGroundCard ground="white" outlined>
            <CatchText as="p" tone="primary" variant="body-small">An outlined white card, for a white page.</CatchText>
          </CatchGroundCard>
          <CatchGroundCard ground="indigo" padding="spacious">
            <CatchStack columns={2}>
              <CatchGroundCard ground="white" padding="compact"><CatchText as="p" tone="primary" variant="body-small">A compact card inside a spacious one.</CatchText></CatchGroundCard>
              <CatchGroundCard ground="white" padding="compact"><CatchText as="p" tone="primary" variant="body-small">Radius md at the compact padding.</CatchText></CatchGroundCard>
            </CatchStack>
          </CatchGroundCard>
        </CatchStack>
      </CatchSurface>
    </StoryPage>
  ),
};

/**
 * The field contract: a CatchField in a card takes the boards' boxed input at
 * rest (a white fill and a stroke in the ground's ink), on the dark ink ground
 * a light tint. The play step focuses the paper card's name to show the active
 * tile over the resting box; outside a card a field stays a quiet row.
 */
export const WithFields: Story = {
  parameters: {catchComponent: {id: "shared_ground_card", routeIds: storyRoutes, states: ["boxed-fields"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Fields in cards" as="section" block="band" padding="compact">
        <CatchStack columns={3}>
          {(["paper", "white", "ink"] as const).map((ground) => (
            <CatchGroundCard ground={ground} key={ground} outlined={ground === "white"}>
              <CatchStack gap={16}>
                <CatchField id={`ground-card-name-${ground}`} recipe="input" title="Name" />
                <CatchField<string> hintText="Choose a city" id={`ground-card-city-${ground}`} itemLabelBuilder={(city) => city}
                  recipe="select" title="City" values={["Mumbai", "Pune", "Bengaluru"]} />
                <CatchField errorText="Enter a 10-digit mobile number" id={`ground-card-phone-${ground}`} initialValue="98765"
                  keyboardType="phone" recipe="input" title="Phone number" />
              </CatchStack>
            </CatchGroundCard>
          ))}
        </CatchStack>
      </CatchSurface>
    </StoryPage>
  ),
  play: async ({canvasElement}) => {
    const name = within(canvasElement).getAllByLabelText("Name")[0];
    await userEvent.click(name);
    await expect(name).toHaveFocus();
  },
};

/** The organiser page's share card: the page's QR code, its address and a copy action. */
export const ShareCard: Story = {
  parameters: {catchComponent: {id: "shared_ground_card", routeIds: storyRoutes, states: ["share-card"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Share card" as="section" block="band" padding="compact">
        <CatchGroundCard>
          <CatchStack align="center" direction="row" gap={16}>
            <CatchQrCode label="QR code for joinoutmore.com/organizers/lantern-lane-runners" value="https://joinoutmore.com/organizers/lantern-lane-runners/" />
            <CatchStack gap={8}>
              <CatchText as="p" tone="secondary" variant="body-small">Print it on a poster or show it at the start line.</CatchText>
              <CatchText as="p" tone="primary" variant="title-row">joinoutmore.com/organizers/lantern-lane-runners</CatchText>
              <CatchStack align="start" gap={8}>
                <CatchButton label="Copy link" onPressed={() => undefined} size="md" />
              </CatchStack>
            </CatchStack>
          </CatchStack>
        </CatchGroundCard>
      </CatchSurface>
    </StoryPage>
  ),
};

const pitch = () => (
  <CatchGroundCard ground="indigo" padding="spacious">
    <CatchStack gap={16}>
      <CatchText as="p" variant="label-action">Is this your club?</CatchText>
      <CatchText as="h2" tone="primary" variant="display-title">This page is already working for you.</CatchText>
      <CatchText as="p" tone="primary" variant="body-input">
        <CatchText as="strong" tone="primary" variant="title-row">38 people</CatchText>{" asked to hear about your next event, and "}
        <CatchText as="strong" tone="primary" variant="title-row">2 people</CatchText>{" left reviews. We built this page from your public Luma and Instagram pages. Claim it free and make it yours."}
      </CatchText>
      <CatchStack columns={2}>
        {["Your Instagram link.", "Every event in one place.", "Your links.", "Who clicks."].map((title) => (
          <CatchGroundCard ground="white" key={title} padding="compact">
            <CatchText as="p" tone="primary" variant="body-small"><CatchText as="strong" tone="primary" variant="label-action">{title}</CatchText>{" What claiming adds."}</CatchText>
          </CatchGroundCard>
        ))}
      </CatchStack>
      <CatchStack align="start" gap={8}><CatchButton label="Claim this page" onPressed={() => undefined} /></CatchStack>
    </CatchStack>
  </CatchGroundCard>
);

/** The generated organiser page's claim pitch. */
export const Reference: Story = {
  parameters: {catchComponent: {id: "shared_ground_card", routeIds: storyRoutes, states: ["board-reference"]}},
  render: () => (
    <ReferenceComparison
      desktop={{capture: "organizer/generated/1280", height: 520, width: 580, x: 535, y: 155}}
      label="Claim pitch"
      phone={{capture: "organizer/generated/390", height: 710, width: 358, x: 16, y: 1185}}
      render={pitch}
    />
  ),
};
