import {CatchRoot} from "@catch/web-ui";
import {useMemo} from "react";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain, type SiteCityLinks} from "../../../shared/site";
import type {OrganizerPageRecord} from "../model/organizerPage";
import {OwnerSignInPrompt, OwnerView, ownerToolsId} from "./owner/OwnerView";
import {ownerViewBackends, type OwnerViewBackends} from "../model/ownerViewBackends";
import {useOwnerViewController} from "../controllers/useOwnerViewController";
import type {OwnerReview} from "../model/ownerViewTypes";
import {HostListingSections} from "./sections/HostListingSections";
import type {HostListing} from "../model/types";
import {organizerPageBackends, useOrganizerPageController, type OrganizerPageBackends} from "../controllers/useOrganizerPageController";

/**
 * /organizers/<slug>/ on the white ground, as the WebOrgV2 board in the
 * owner-approved hero layout (17 Nov 2026), between the site header and
 * footer (owner decision, 14 Nov 2026). It renders the organizer's
 * `organizerPublicPage` read model.
 */
export function HostListingPage({backends = organizerPageBackends, cityLinks, listing, ownerBackends = ownerViewBackends, ownerUid, page,
  readAt}: {
  backends?: OrganizerPageBackends;
  /** The organizer's city's pages, for the header and footer. */
  cityLinks?: SiteCityLinks;
  listing: HostListing;
  /** The owner view's reads and writes (#1109); stories pass fakes. */
  ownerBackends?: OwnerViewBackends;
  /** Stories start the owner view signed in (a uid) or out (null). */
  ownerUid?: string | null;
  page: OrganizerPageRecord;
  readAt?: number;
}) {
  const at = useMemo(() => readAt ?? Date.now(), [readAt]);
  const controller = useOrganizerPageController({backends, listing, page, readAt: at});
  const ownerReviews = useMemo(() => page.latestReviews.map(ownerReview), [page]);
  const owner = useOwnerViewController({backends: ownerBackends, claimed: controller.view.kind === "claimed",
    initialUid: ownerUid, organizerId: listing.id, replyName: controller.view.name ?? listing.name, reviews: ownerReviews});

  // The team's main button is theirs, not a Follow of their own club.
  const messageFollowers = !owner.hidden && owner.can("messageFollowers") ? () => {
    owner.show("audience");
    window.requestAnimationFrame(() => document.getElementById(ownerToolsId)?.scrollIntoView({block: "start"}));
  } : undefined;

  return (
    <CatchRoot theme="day">
      <PublicSiteHeader newToCity={cityLinks?.newToCity} whatsOnHref={cityLinks?.whatsOnHref} />
      <WebsitePageMain id="profile">
        <HostListingSections
          controller={controller}
          messageFollowers={messageFollowers}
          owner={owner.hidden || !owner.data ? undefined : <OwnerView controller={owner} displayUrl={controller.share.displayUrl} events={controller.view.upcoming}
            name={controller.view.name} readAt={at} />}
          ownerFooter={owner.signedOut ? <OwnerSignInPrompt controller={owner} /> : undefined}
        />
      </WebsitePageMain>
      <PublicSiteFooter cityFormats={cityLinks?.cityFormats} exploreHref={cityLinks?.whatsOnHref} />
    </CatchRoot>
  );
}

/** A published review as the owner view lists it to reply to. */
function ownerReview(review: OrganizerPageRecord["latestReviews"][number], index: number): OwnerReview {
  return {id: review.id ?? `review-${index}`, reviewerName: review.reviewerName, rating: review.rating, comment: review.comment,
    createdAt: review.createdAt, verificationStatus: review.verificationStatus,
    ownerResponse: review.ownerResponse ? {message: review.ownerResponse.message, hostName: review.ownerResponse.hostName} : null};
}
