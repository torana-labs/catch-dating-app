import type {Meta, StoryObj} from "@storybook/react-vite";
import {expect, userEvent, within} from "storybook/test";
import {ReferenceComparison} from "../stories/referenceScreens";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchBand} from "./CatchBand";
import {CatchButton} from "./CatchButton";
import {CatchField} from "./CatchField";
import {CatchGap} from "./CatchGap";
import {CatchGrid} from "./CatchGrid";
import {CatchGroundCard} from "./CatchGroundCard";
import {CatchQrCode} from "./CatchQrCode";
import {CatchLegacyText} from "./CatchLegacyText";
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
      <CatchBand aria-label="Grounds" pb="compact" pt="compact">
        <CatchGap size="section">
          <CatchGrid columns={3} compactColumns={1}>
            {grounds.map((ground) => (
              <CatchGroundCard ground={ground} key={ground}>
                <CatchGap size="headerTitleToSubtitle">
                  <CatchLegacyText variant="sectionTitle">{`On ${ground}`}</CatchLegacyText>
                  <CatchLegacyText color="ink2" variant="bodyM">Library text takes the ground’s inks.</CatchLegacyText>
                </CatchGap>
              </CatchGroundCard>
            ))}
          </CatchGrid>
          <CatchGroundCard ground="white" outlined>
            <CatchLegacyText variant="bodyM">An outlined white card, for a white page.</CatchLegacyText>
          </CatchGroundCard>
          <CatchGroundCard ground="indigo" padding="spacious">
            <CatchGrid columns={2} compactColumns={1}>
              <CatchGroundCard ground="white" padding="compact"><CatchLegacyText variant="bodyM">A compact card inside a spacious one.</CatchLegacyText></CatchGroundCard>
              <CatchGroundCard ground="white" padding="compact"><CatchLegacyText variant="bodyM">Radius md at the compact padding.</CatchLegacyText></CatchGroundCard>
            </CatchGrid>
          </CatchGroundCard>
        </CatchGap>
      </CatchBand>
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
      <CatchBand aria-label="Fields in cards" pb="compact" pt="compact">
        <CatchGrid columns={3} compactColumns={1}>
          {(["paper", "white", "ink"] as const).map((ground) => (
            <CatchGroundCard ground={ground} key={ground} outlined={ground === "white"}>
              <CatchGap size="formField">
                <CatchField id={`ground-card-name-${ground}`} recipe="input" title="Name" />
                <CatchField<string> hintText="Choose a city" id={`ground-card-city-${ground}`} itemLabelBuilder={(city) => city}
                  recipe="select" title="City" values={["Mumbai", "Pune", "Bengaluru"]} />
                <CatchField errorText="Enter a 10-digit mobile number" id={`ground-card-phone-${ground}`} initialValue="98765"
                  keyboardType="phone" recipe="input" title="Phone number" />
              </CatchGap>
            </CatchGroundCard>
          ))}
        </CatchGrid>
      </CatchBand>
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
      <CatchBand aria-label="Share card" pb="compact" pt="compact">
        <CatchGroundCard>
          <CatchGap crossAxisAlignment="center" direction="horizontal" size="formField">
            <CatchQrCode label="QR code for joinoutmore.com/organizers/lantern-lane-runners" value="https://joinoutmore.com/organizers/lantern-lane-runners/" />
            <CatchGap size="inline">
              <CatchLegacyText color="ink2" variant="bodyM">Print it on a poster or show it at the start line.</CatchLegacyText>
              <CatchLegacyText variant="sectionTitle">joinoutmore.com/organizers/lantern-lane-runners</CatchLegacyText>
              <CatchGap crossAxisAlignment="start" size="inline">
                <CatchButton label="Copy link" onPressed={() => undefined} size="md" />
              </CatchGap>
            </CatchGap>
          </CatchGap>
        </CatchGroundCard>
      </CatchBand>
    </StoryPage>
  ),
};

const pitch = () => (
  <CatchGroundCard ground="indigo" padding="spacious">
    <CatchGap size="formField">
      <CatchLegacyText color="inherit" variant="titleS">Is this your club?</CatchLegacyText>
      <CatchLegacyText as="h2" variant="displayM">This page is already working for you.</CatchLegacyText>
      <CatchLegacyText variant="bodyL">
        <CatchLegacyText as="strong" variant="sectionTitle">38 people</CatchLegacyText>{" asked to hear about your next event, and "}
        <CatchLegacyText as="strong" variant="sectionTitle">2 people</CatchLegacyText>{" left reviews. We built this page from your public Luma and Instagram pages. Claim it free and make it yours."}
      </CatchLegacyText>
      <CatchGrid columns={2} compactColumns={1}>
        {["Your Instagram link.", "Every event in one place.", "Your links.", "Who clicks."].map((title) => (
          <CatchGroundCard ground="white" key={title} padding="compact">
            <CatchLegacyText variant="bodyM"><CatchLegacyText as="strong" variant="titleS">{title}</CatchLegacyText>{" What claiming adds."}</CatchLegacyText>
          </CatchGroundCard>
        ))}
      </CatchGrid>
      <CatchGap crossAxisAlignment="start" size="inline"><CatchButton label="Claim this page" onPressed={() => undefined} /></CatchGap>
    </CatchGap>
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
