import type {Meta, StoryObj} from "@storybook/react-vite";
import {CatchRoot, CatchSection, CatchStack, CatchSurface} from "@catch/web-ui";
import type {ReactNode} from "react";
import {MemoryRouter} from "react-router";
import {expect, userEvent, within} from "storybook/test";
import {accountCopy} from "../content/account";
import type {WebsiteAccountController} from "../features/account/controllers/useWebsiteAccountController";
import {HostListingPage} from "../features/organizers/ui/HostListingPage";
import type {OrganizerPageRecord} from "../features/organizers/model/organizerPage";
import {OrganizerAboutSection, OrganizerClaimSection, OrganizerCreditsSection, OrganizerNotesSection} from "../features/organizers/ui/sections/organizerPage/OrganizerAboutSections";
import {OrganizerEventsSection, OrganizerPhotosSection} from "../features/organizers/ui/sections/organizerPage/OrganizerEventsSections";
import {OrganizerFollowActions, OrganizerFollowPanels, OrganizerIdentitySection} from "../features/organizers/ui/sections/organizerPage/OrganizerIdentitySection";
import {
  OrganizerLinksSection,
  OrganizerNextUpSection,
} from "../features/organizers/ui/sections/organizerPage/OrganizerRailSections";
import {OrganizerReviewsSection} from "../features/organizers/ui/sections/organizerPage/OrganizerReviewsSection";
import {
  organizerPageBackends,
  useOrganizerPageController,
  type OrganizerPageBackends,
  type OrganizerPageController,
} from "../features/organizers/controllers/useOrganizerPageController";
import {PublicPageReviewRow} from "../features/reviews/ui/PublicPageReviewRow";
import {WebsiteQueryProvider} from "../shared/query/queryClient";
import {
  claimedOrganizerPage,
  emptyCalendarOrganizerPage,
  generatedOrganizerPage,
  hostPhotosOrganizerPage,
  noReviewsOrganizerPage,
  plainOrganizerPage,
  organizerPageReadAt,
  organizerStoryListing,
} from "./fixtures/organizerPages";
import {pinClock} from "./fixtures/pinClock";
import {brand} from "@catch/brand";

const meta = {
  title: "Marketing Website/Organiser page",
  parameters: {
    a11y: {test: "error"},
    catchComponentRegistry: {path: "design/website/components.json"},
    layout: "fullscreen",
  },
} satisfies Meta;

export default meta;
type Story = StoryObj<typeof meta>;

// Storybook-only backends: the follow sheet and the review form without Firebase.
const previewBackends: OrganizerPageBackends = {
  followByPhone: {sendCode: async () => ({confirm: async () => undefined, clear: () => undefined}),
    follow: async () => undefined},
  submitReview: async () => "published",
};

function Providers({children, page}: {children: ReactNode; page: OrganizerPageRecord}) {
  return (
    <WebsiteQueryProvider>
      <MemoryRouter initialEntries={[page.path]}>{children}</MemoryRouter>
    </WebsiteQueryProvider>
  );
}

function PageStory({backends = organizerPageBackends, page}: {
  backends?: OrganizerPageBackends;
  page: OrganizerPageRecord;
}) {
  return (
    <Providers page={page}>
      <HostListingPage backends={backends} listing={organizerStoryListing(page)} page={page} readAt={organizerPageReadAt} />
    </Providers>
  );
}

/** The hero with what Follow and Share open under it, as the page's rail shows them. */
function IdentityWithPanels({controller}: {controller: OrganizerPageController}) {
  return (
    <CatchStack gap={24}>
      <OrganizerIdentitySection actions={<OrganizerFollowActions controller={controller} />} controller={controller} />
      <OrganizerFollowPanels controller={controller} />
    </CatchStack>
  );
}

function SectionHarness({backends, page, render}: {
  backends: OrganizerPageBackends;
  page: OrganizerPageRecord;
  render: (controller: OrganizerPageController) => ReactNode;
}) {
  const controller = useOrganizerPageController({backends, listing: organizerStoryListing(page), page, readAt: organizerPageReadAt});
  return <>{render(controller)}</>;
}

/**
 * One section on the claimed page and on the generated one, in the width the
 * page gives it: the hero across the content width, the rail, or the main
 * column beside it.
 */
function SectionStory({backends = organizerPageBackends, column, pages = [claimedOrganizerPage, generatedOrganizerPage], render}: {
  backends?: OrganizerPageBackends;
  column: "hero" | "rail" | "main";
  pages?: OrganizerPageRecord[];
  render: (controller: OrganizerPageController) => ReactNode;
}) {
  return (
    <Providers page={pages[0]}>
      <CatchRoot theme="day">
        <CatchStack gap={0}>
          {pages.map((page) => {
            const section = <SectionHarness backends={backends} page={page} render={render} />;
            return (
              <CatchSurface block="band" key={page.organizerId} padding="compact">
                {column === "hero" ? section : (
                  <CatchStack collapseBelow="expanded" direction="row" gap={48} railSide="start" railWidth="wide">
                    {column === "rail" ? section : <CatchStack gap={0} />}
                    {column === "main" ? section : <CatchStack gap={0} />}
                  </CatchStack>
                )}
              </CatchSurface>
            );
          })}
        </CatchStack>
      </CatchRoot>
    </Providers>
  );
}

/** The claimed page as a visitor from the organizer's Instagram bio sees it. */
export const Guest: Story = {
  parameters: {catchComponent: {id: "listing_sections_assembly", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["guest-page", "first-phone-screen"]}},
  render: () => <PageStory page={claimedOrganizerPage} />,
};

/** The claimed page once the host has uploaded a logo and photos: the first photo is the cover. */
export const HostPhotos: Story = {
  parameters: {catchComponent: {id: "organizer_identity_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["claimed"]}},
  render: () => <PageStory page={hostPhotosOrganizerPage} />,
};

/** A claimed page with no photo or logo yet: the heading sits in the format's color. */
export const NoPhoto: Story = {
  parameters: {catchComponent: {id: "organizer_identity_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["no-photo"]}},
  render: () => <PageStory page={plainOrganizerPage} />,
};

/** Built from public Luma and Instagram pages before the club claims it, with the claim at its foot. */
export const Generated: Story = {
  parameters: {catchComponent: {id: "organizer_claim_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["generated-page", "claim-pitch"]}},
  render: () => <PageStory page={generatedOrganizerPage} />,
};

/** A claimed page between plans: nothing on the calendar. */
export const EmptyCalendar: Story = {
  parameters: {catchComponent: {id: "organizer_events_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["empty-calendar"]}},
  render: () => <PageStory page={emptyCalendarOrganizerPage} />,
};

/** A claimed page nobody has reviewed yet. */
export const NoReviews: Story = {
  parameters: {catchComponent: {id: "organizer_reviews_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["no-reviews"]}},
  render: () => <PageStory page={noReviewsOrganizerPage} />,
};

/** The hero: identity, follow and share; the share card it opens holds the page's QR code. */
export const Identity: Story = {
  parameters: {catchComponent: {id: "organizer_identity_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["claimed", "generated", "share-open"]}},
  render: () => <SectionStory column="hero" render={(controller) => <IdentityWithPanels controller={controller} />} />,
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getAllByRole("button", {name: "Share"})[0]);
    await expect(canvas.getByRole("img", {name: `QR code for ${brand.web.domain}/organizers/lantern-lane-runners`})).toBeInTheDocument();
  },
};

/** Follow and Share, with what following does under them. */
export const FollowActions: Story = {
  parameters: {catchComponent: {id: "organizer_follow_actions", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["follow-and-share"]}},
  render: () => <SectionStory column="rail" pages={[claimedOrganizerPage]} render={(controller) => <OrganizerFollowActions controller={controller} />} />,
};

/** The women-led label under the name, from the read model's `womenLed`. */
export const IdentityWomenLed: Story = {
  parameters: {catchComponent: {id: "organizer_identity_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["claimed"]}},
  render: () => (
    <SectionStory column="hero" pages={[{...claimedOrganizerPage, womenLed: true}]}
      render={(controller) => <OrganizerIdentitySection actions={<OrganizerFollowActions controller={controller} />} controller={controller} />} />
  ),
  play: async ({canvasElement}) => {
    await expect(within(canvasElement).getByText("Women-led")).toBeInTheDocument();
  },
};

/** Follow by phone, which production shows once CAT-253 lands. */
export const FollowByPhone: Story = {
  parameters: {catchComponent: {id: "organizer_follow_panels", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["follow-by-phone"]}},
  render: () => (
    <SectionStory backends={previewBackends} column="hero" pages={[claimedOrganizerPage]}
      render={(controller) => <IdentityWithPanels controller={controller} />} />
  ),
  // The wait for another code counts down while the picture is taken.
  beforeEach: pinClock(organizerPageReadAt),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getByRole("button", {name: "Follow"}));
    // The phone lane loads on first use; type once its country chip is there.
    await canvas.findByRole("button", {name: /Country code/u});
    await userEvent.type(canvas.getByLabelText(/Mobile number/u), "98765 43210");
    await userEvent.click(canvas.getByRole("button", {name: "Send code"}));
    await expect(canvas.getByText("Sent to +91 98765 43210.")).toBeInTheDocument();
    // Past the countdown's own one-second tick, so a clock that runs shows here.
    await new Promise((resolve) => window.setTimeout(resolve, 1200));
    await expect(canvas.getByText(/Resend in 1:00/u)).toBeInTheDocument();
  },
};

/** The account step a follow opens for a visitor without a complete account, on its ground card. */
const followAccountStep: WebsiteAccountController = {
  id: "story-follow-account", uid: null, account: undefined, ready: false, loading: false, pending: false,
  status: {message: "", tone: ""}, displayName: "", setDisplayName: () => undefined,
  phoneNumber: "", setPhoneNumber: () => undefined, dateOfBirth: "", setDateOfBirth: () => undefined,
  code: "", setCode: () => undefined, stage: "details", recaptchaId: "story-follow-recaptcha", verified: false,
  ageRequired: false, ageIneligible: false, handleSubmit: async (event) => event.preventDefault(),
  restartVerification: () => undefined, resendIn: 28, resendCode: async () => undefined,
  refresh: async () => {
    throw new Error("Storybook has no account backend.");
  },
};

export const FollowAccountStep: Story = {
  parameters: {catchComponent: {id: "organizer_follow_panels", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["follow-account-step"]}},
  render: () => (
    <SectionStory column="hero" pages={[claimedOrganizerPage]}
      render={(controller) => <IdentityWithPanels controller={{...controller, follow: {...controller.follow, account: followAccountStep}}} />} />
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await expect(canvas.getByLabelText(accountCopy.name)).toBeVisible();
    await expect(canvas.getByLabelText(accountCopy.phone)).toBeVisible();
  },
};

/** The next event, from Catch on the claimed page and from Luma on the generated one. */
export const NextUp: Story = {
  parameters: {catchComponent: {id: "organizer_next_up_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["catch-event", "luma-event"]}},
  render: () => <SectionStory column="rail" render={(controller) => <OrganizerNextUpSection controller={controller} />} />,
};

// The sections below each name their landmark, so one story draws one page;
// two pages on one canvas would repeat those landmarks.

/** The links they chose, the pinned one first. */
export const Links: Story = {
  parameters: {catchComponent: {id: "organizer_links_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["owner-links"]}},
  render: () => <SectionStory column="rail" pages={[claimedOrganizerPage]} render={(controller) => <OrganizerLinksSection controller={controller} />} />,
};

/** The public pages a generated listing came from. */
export const LinksGenerated: Story = {
  parameters: {catchComponent: {id: "organizer_links_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["source-links"]}},
  render: () => <SectionStory column="rail" pages={[generatedOrganizerPage]} render={(controller) => <OrganizerLinksSection controller={controller} />} />,
};

/** The dates after the next one, with the site that sells an imported event. */
export const MoreDates: Story = {
  parameters: {catchComponent: {id: "organizer_events_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["catch-and-luma"]}},
  render: () => <SectionStory column="main" pages={[claimedOrganizerPage]} render={(controller) => <OrganizerEventsSection controller={controller} />} />,
};

/** A generated page's dates, all sold on Luma. */
export const MoreDatesGenerated: Story = {
  parameters: {catchComponent: {id: "organizer_events_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["luma-only"]}},
  render: () => <SectionStory column="main" pages={[generatedOrganizerPage]} render={(controller) => <OrganizerEventsSection controller={controller} />} />,
};

/** What it's like: past events' photos. */
export const Photos: Story = {
  parameters: {catchComponent: {id: "organizer_photos_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["event-photos"]}},
  render: () => <SectionStory column="main" pages={[claimedOrganizerPage]} render={({view}) => <OrganizerPhotosSection photos={view.photos} />} />,
};

/** The photos the organizer uploaded, after the one on the cover. */
export const PhotosUploaded: Story = {
  parameters: {catchComponent: {id: "organizer_photos_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["uploaded-photos"]}},
  render: () => <SectionStory column="main" pages={[hostPhotosOrganizerPage]} render={({view}) => <OrganizerPhotosSection photos={view.photos} />} />,
};

/** Reviews booked here and not, with the replies and what Unverified means. */
export const Reviews: Story = {
  parameters: {catchComponent: {id: "organizer_reviews_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["verified-and-unverified"]}},
  render: () => <SectionStory column="main" pages={[claimedOrganizerPage]} render={(controller) => <OrganizerReviewsSection controller={controller} />} />,
};

/** The review row the event page shares: booked here, not, and with the organizer's reply. */
export const ReviewRow: Story = {
  parameters: {catchComponent: {id: "public_page_review_row", routeIds: ["event_detail_canonical", "organizer_listing_canonical", "organizer_listing_legacy"], states: ["booked-here", "unverified", "organizer-reply"]}},
  render: () => (
    <SectionStory column="main" pages={[claimedOrganizerPage]}
      render={({view}) => <CatchSection>{view.reviews.items.map((review) => <PublicPageReviewRow key={review.id} review={review} />)}</CatchSection>} />
  ),
};

/** A generated page's reviews, which it cannot reply to yet. */
export const ReviewsGenerated: Story = {
  parameters: {catchComponent: {id: "organizer_reviews_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["unverified-only"]}},
  render: () => <SectionStory column="main" pages={[generatedOrganizerPage]} render={(controller) => <OrganizerReviewsSection controller={controller} />} />,
};

/** Anyone's review, on an unclaimed page once one of its events has passed (CAT-169). */
export const ReviewForm: Story = {
  parameters: {catchComponent: {id: "organizer_reviews_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["review-form"]}},
  render: () => (
    <SectionStory backends={previewBackends} column="main" pages={[generatedOrganizerPage]}
      render={(controller) => <OrganizerReviewsSection controller={controller} />} />
  ),
  play: async ({canvasElement}) => {
    const canvas = within(canvasElement);
    await userEvent.click(canvas.getByRole("button", {name: "Write a review"}));
    await userEvent.click(canvas.getByRole("button", {name: "Post review"}));
    await expect(canvas.getByRole("alert")).toHaveTextContent("Choose a star rating");
  },
};

/** The team's short notes: the pinned one, then the newest. */
export const Notes: Story = {
  parameters: {catchComponent: {id: "organizer_notes_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["pinned-and-recent"]}},
  render: () => <SectionStory column="main" pages={[claimedOrganizerPage]} render={(controller) => <OrganizerNotesSection notes={controller.view.notes} />} />,
};

/** Their own words, a row for each fact, and who runs it. */
export const About: Story = {
  parameters: {catchComponent: {id: "organizer_about_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["claimed"]}},
  render: () => <SectionStory column="main" pages={[claimedOrganizerPage]} render={(controller) => <OrganizerAboutSection about={controller.view.about} />} />,
};

/** What a generated page summarized from public sources. */
export const AboutGenerated: Story = {
  parameters: {catchComponent: {id: "organizer_about_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["generated"]}},
  render: () => <SectionStory column="main" pages={[generatedOrganizerPage]} render={(controller) => <OrganizerAboutSection about={controller.view.about} />} />,
};

/** "Made with Catch", or where a generated page came from. */
export const Credits: Story = {
  parameters: {catchComponent: {id: "organizer_credits_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["claimed", "generated"]}},
  render: () => <SectionStory column="main" render={(controller) => <OrganizerCreditsSection credits={controller.view.credits} />} />,
};

/** The claim alone, the card at the foot of a generated page. */
export const ClaimPitch: Story = {
  parameters: {catchComponent: {id: "organizer_claim_section", routeIds: ["organizer_listing_canonical", "organizer_listing_legacy"], states: ["claim-pitch"]}},
  render: () => (
    <SectionStory column="main" pages={[generatedOrganizerPage]}
      render={({openClaim, view: {claim}}) => claim ? <OrganizerClaimSection claim={claim} onClaim={openClaim} /> : null} />
  ),
};
