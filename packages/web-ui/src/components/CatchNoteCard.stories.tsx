import type {Meta, StoryObj} from "@storybook/react-vite";
import {StoryPage} from "../stories/websiteV2Story";
import {CatchNoteCard} from "./CatchNoteCard";
import {CatchRoot} from "./CatchRoot";
import {CatchStack} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";

const meta = {
  title: "Web UI/CatchNoteCard",
  component: CatchNoteCard,
  parameters: {layout: "fullscreen"},
  args: {when: "Yesterday", body: "From next week we’re on the first floor of Harbour Room. Same time, eight more tables, and a lift from the lane side."},
} satisfies Meta<typeof CatchNoteCard>;
export default meta;
type Story = StoryObj<typeof meta>;

/** Proposal WebOrgNote: a pinned note and plain notes, as an organizer page lists them. */
export const Contract: Story = {
  // catchComponent names the website registry's entry (design/website/components.json).
  parameters: {a11y: {test: "error"}, catchComponent: {id: "shared_note_card", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["pinned", "plain"]}},
  render: (args) => (
    <StoryPage>
      <CatchRoot size="expanded" theme="day">
        <CatchSurface block="plain" padding="lg">
          <CatchStack gap={12}>
            <CatchNoteCard {...args} pinned />
            <CatchNoteCard body="Quizzy Rascals won for the third week running. Can anyone stop them? Next Tuesday’s theme, picked by the winners: 90s Bollywood."
              when="2 days ago" />
            <CatchNoteCard body="Supper club tickets go to followers first, on Friday at 6 PM. Everyone else on Saturday." when="5 days ago" />
          </CatchStack>
        </CatchSurface>
      </CatchRoot>
    </StoryPage>
  ),
};
