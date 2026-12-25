import {brand} from "@catch/brand";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {ReferenceComparison} from "../stories/referenceScreens";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchSurface} from "./CatchSurface";
import {CatchButton} from "./CatchButton";
import {CatchStack} from "./CatchStack";
import {CatchOrganizerCard, type CatchOrganizerCardProps} from "./CatchOrganizerCard";

const meta = {
  title: "Web UI/CatchOrganizerCard",
  component: CatchOrganizerCard,
  args: {footnote: "", monogramGround: "coral", name: "", next: "", subtitle: ""},
} satisfies Meta<typeof CatchOrganizerCard>;

export default meta;
type Story = StoryObj<typeof meta>;

// catchComponent names the website registry's T4 entry (design/website/components.json).
const storyRoutes = ["home", "visitor_discovery"];

const follow = (name: string, following = false) => (
  <CatchButton label={following ? "Following" : "Follow"} onPressed={() => undefined} semanticsLabel={`${following ? "Following" : "Follow"} ${name}`}
    size="md" variant={following ? "primary" : "secondary"} />
);

const organizers: CatchOrganizerCardProps[] = [
  {action: follow("Evening Club"), footnote: "74 followers", href: "#evening", monogramGround: "yellow", name: "Evening Club",
    next: "Next: Sat 6:30 PM · Saturday Game Night", subtitle: "Trivia nights and socials"},
  {action: follow("Driftwood Bay Runners", true), footnote: "213 followers", href: "#carter", monogramGround: "coral", name: "Driftwood Bay Runners",
    next: "Next: Fri 6:30 AM · Salt Air Social Run", subtitle: "Sunday social runs"},
  {action: <a href="#claim">Is this you? Claim it</a>, footnote: "Not claimed yet", href: "#swap", monogramGround: "paper", name: "Bandra Book Swap",
    next: "Next: first Sunday of the month · listed from their Instagram", subtitle: "Monthly book swaps"},
  {footnote: "Joining at launch", monogramGround: "mint", name: "Jacaranda Park Runners",
    next: `Next: first plan announced when ${brand.name} opens`, subtitle: "Saturday social runs"},
];

const grid = (
  <CatchStack columns={3}>
    {organizers.map((organizer) => <CatchOrganizerCard key={organizer.name} {...organizer} />)}
  </CatchStack>
);

/** Follow and following, an unclaimed listing with its claim link, and an organiser joining a city before launch. */
export const Organizers: Story = {
  parameters: {catchComponent: {id: "shared_organizer_card", routeIds: storyRoutes, states: ["follow", "following", "unclaimed", "joining", "no-page"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Organiser cards" as="section" block="band" padding="compact">{grid}</CatchSurface>
    </StoryPage>
  ),
};

/** The board's organiser cards beside the library rendering, at both widths. */
export const BoardReference: Story = {
  parameters: {catchComponent: {id: "shared_organizer_card", routeIds: storyRoutes, states: ["board-reference"]}},
  render: () => (
    <ReferenceComparison
      desktop={{capture: "home/mumbai_live/1280", height: 360, y: 3930}}
      label="Organiser cards"
      phone={{capture: "home/mumbai_live/390", height: 220, y: 6120}}
      render={() => <CatchSurface aria-label="Organiser cards" as="section" block="band" padding="none">{grid}</CatchSurface>}
    />
  ),
};

const kitFollow = (name: string, href: string) => (
  <CatchButton fullWidth href={href} label="Follow" semanticsLabel={`Follow ${name}`} size="sm" variant="secondary" />
);

/** The playbook kit's Follow cards (KitCards org) on the tint band: white cards, the next plan on a paper inset, Follow across the foot. */
export const KitFollow: Story = {
  parameters: {catchComponent: {id: "shared_organizer_card", routeIds: ["visitor_discovery", "city_format"], states: ["kit-follow"]}},
  render: () => (
    <StoryPage>
      <CatchSurface aria-label="Follow cards" as="section" block="band" color="tile" padding="compact">
        <CatchStack columns={3}>
          <CatchOrganizerCard action={kitFollow("Driftwood Bay Runners", "#carter")} ground="white" href="#carter" monogramGround="coral"
            name="Driftwood Bay Runners" next="Next: Sun 23 · Salt Air Social Run" subtitle="Sunday social runs" />
          <CatchOrganizerCard action={kitFollow("Evening Club", "#evening")} ground="white" href="#evening" monogramGround="yellow"
            name="Evening Club" next="Next: Sat 22 · Saturday Game Night" subtitle="Women-led · Trivia nights and socials" />
          <CatchOrganizerCard ground="white" monogramGround="mint" name="Jacaranda Park Runners" next={`Next: first plan announced when ${brand.name} opens`}
            subtitle="Saturday social runs" />
        </CatchStack>
      </CatchSurface>
    </StoryPage>
  ),
};
