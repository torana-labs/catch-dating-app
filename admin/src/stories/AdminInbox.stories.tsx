import {CatchViewport} from "@catch/web-ui";
import type {Meta, StoryObj} from "@storybook/react-vite";
import {sampleClaimEvidence, sampleEventReviews, sampleInboxItems, sampleInboxJourneys, sampleLeads, sampleNow, sampleWalkthroughItem} from "../features/inbox/model/inboxSampleData";
import {InboxScreen, type InboxScreenModel} from "../features/inbox/ui/InboxScreen";

const meta = {
  title: "Admin Dashboard/Inbox",
  parameters: {
    catchComponentRegistry: {
      path: "design/admin/components.json",
    },
  },
} satisfies Meta;

export default meta;

type Story = StoryObj<typeof meta>;

// Waiting times read Date.now(); pin it to the sample inbox's clock.
const pinClock = () => {
  const realNow = Date.now;
  Date.now = () => sampleNow;
  return () => {
    Date.now = realNow;
  };
};

const noop = () => undefined;
const done = async () => true;

function model(selectedItemId: string | null, canDecideClaim = false, eventSheet = false): InboxScreenModel {
  const items = selectedItemId === sampleWalkthroughItem.itemId ? [...sampleInboxItems, sampleWalkthroughItem] : sampleInboxItems;
  const index = items.findIndex((item) => item.itemId === selectedItemId);
  const item = index >= 0 ? items[index] : null;
  return {
    scope: "waiting", type: null, setScope: noop, setType: noop, leadsOnly: false,
    search: "", setSearch: noop, isSearched: false, searchTruncated: false,
    replies: {overdue: 1, weekCount: 6, weekMedianMinutes: 130}, createHostFromLead: done,
    items, listState: "ready", listError: null, retryList: noop, hostSearchFailed: false, retryHostSearch: noop,
    totals: {scopes: {waiting: items.length, mine: 1, snoozed: 0, working: 2},
      types: {all: items.length, listing: 3, event: 1, claim: 1, enquiry: 1, lead: 1, access: 0, stuck: 1, takedown: 0}},
    oldestWaitingSince: items[0]?.waitingSince ?? null,
    hasNextPage: false, hasPreviousPage: false, nextPage: noop, previousPage: noop,
    position: index >= 0 ? {index: index + 1, of: items.length} : null,
    nextItem: index >= 0 ? items[index + 1] ?? null : null,
    previousItem: index > 0 ? items[index - 1] ?? null : null,
    selectNext: noop, selectPrevious: noop,
    openListingReview: noop, listingReview: null, listingReviewFailed: false, retryListingReview: noop, approveListing: done, isApproving: false,
    claimEvidence: selectedItemId === "claim-brindle" ? sampleClaimEvidence.brindle : null, claimEvidenceFailed: false, retryClaimEvidence: noop,
    openEventReview: noop, eventReview: eventSheet ? sampleEventReviews["work-rooftop"] : null, eventReviewFailed: false, retryEventReview: noop,
    publishEvent: done, isPublishingEvent: false,
    fillInByHand: done, isFillingIn: false,
    updateItem: done, recommendClaim: done, decideClaim: done, decideAccess: done, linkEnquiry: done, settleWalkthrough: done,
    sendFollowUp: done, isSendingFollowUp: false,
    hostQuery: selectedItemId === "enquiry-harbor" ? "Harbor" : "", setHostQuery: noop,
    hostMatches: selectedItemId === "enquiry-harbor" ? [{organizerId: "quayside-supper", name: "Quayside Supper Club", city: "Mumbai"}] : [],
    isWorking: false,
    detail: item ? {item, journey: sampleInboxJourneys[item.itemId] ?? [], canWork: true, canDecideClaim, lead: sampleLeads[item.itemId] ?? null} : null,
    detailError: false, detailErrorText: null, retryDetail: noop,
  };
}

// Admin's shell sets the quiet register; without it fields rest with no box, which the live inbox never shows.
const screen = (selectedItemId: string | null, canDecideClaim = false, eventSheet = false) => (
  <CatchViewport register="quiet">
    <InboxScreen
      canFillIn
      canSettleWalkthroughs
      model={model(selectedItemId, canDecideClaim, eventSheet)}
      onSelect={noop}
      selectedItemId={selectedItemId}
      uid="sample-dev"
    />
  </CatchViewport>
);

export const InboxRouteStory: Story = {
  name: "Inbox · a listing",
  beforeEach: pinClock,
  parameters: {catchComponent: {id: "route_inbox", states: ["oldest-first", "type-chips", "inspector", "journey"]}},
  render: () => screen("supply-moonmoth"),
};

export const InboxClaimStory: Story = {
  name: "Inbox · a claim, as ops sees it",
  beforeEach: pinClock,
  render: () => screen("claim-brindle"),
};

export const InboxClaimOwnerStory: Story = {
  name: "Inbox · a claim, as the owner decides it",
  beforeEach: pinClock,
  render: () => screen("claim-brindle", true),
};

export const InboxStuckStory: Story = {
  name: "Inbox · a stuck nomination",
  beforeEach: pinClock,
  render: () => screen("supply-saffron-table"),
};

export const InboxLeadStory: Story = {
  name: "Inbox · a website lead, answering it",
  beforeEach: pinClock,
  render: () => screen("enquiry-lead-loft"),
};

export const InboxEnquiryStory: Story = {
  name: "Inbox · an enquiry, linking it to a host",
  beforeEach: pinClock,
  render: () => screen("enquiry-harbor"),
};

export const InboxWalkthroughStory: Story = {
  name: "Inbox · a booked walkthrough",
  beforeEach: pinClock,
  render: () => screen(sampleWalkthroughItem.itemId),
};

export const InboxEventStory: Story = {
  name: "Inbox · an imported event",
  beforeEach: pinClock,
  render: () => screen("event-rooftop"),
};

export const InboxEventSheetStory: Story = {
  name: "Inbox · publishing an imported event",
  beforeEach: pinClock,
  render: () => screen("event-rooftop", false, true),
};
