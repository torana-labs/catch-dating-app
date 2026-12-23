import {CatchBand, CatchStack} from "@catch/web-ui";
import {Fragment, type ReactNode} from "react";
import {organizerPageLayout, type OrganizerPageSection} from "../../../shared/pages/generated/publicPageLayout";
import type {OrganizerPageController} from "../useOrganizerPageController";
import {OrganizerAboutSection, OrganizerClaimSection, OrganizerCreditsSection} from "./organizerPage/OrganizerAboutSections";
import {OrganizerEventsSection, OrganizerPhotosSection} from "./organizerPage/OrganizerEventsSections";
import {OrganizerFollowActions, OrganizerFollowPanels, OrganizerIdentitySection} from "./organizerPage/OrganizerIdentitySection";
import {OrganizerLinksSection, OrganizerNextUpSection} from "./organizerPage/OrganizerRailSections";
import {OrganizerReviewsSection} from "./organizerPage/OrganizerReviewsSection";

/**
 * The organizer page, in the order the app shares
 * (contracts/catalogs/public_page_layout.json): each fact in one place, and a
 * section only when the organizer has something for it. The cover and who they
 * are run across the page, with Follow and Share across from them; under that
 * a rail with the next event and their links stands beside the rest. A phone
 * stacks it all in the same order. The owner's bar sits above the page and
 * the owner's sign-in line under it, on a claimed page only.
 */
export function HostListingSections({controller, owner, ownerFooter}: {
  controller: OrganizerPageController;
  owner?: ReactNode;
  ownerFooter?: ReactNode;
}) {
  const {view} = controller;
  const layout = organizerPageLayout.page;
  const sections: Record<OrganizerPageSection, ReactNode> = {
    heading: <OrganizerIdentitySection actions={<OrganizerFollowActions controller={controller} />} controller={controller} />,
    // Drawn inside the heading, which puts it across from who they are.
    follow: null,
    nextUp: <OrganizerNextUpSection controller={controller} />,
    links: view.links.length ? <OrganizerLinksSection controller={controller} /> : null,
    moreDates: view.moreDates.length ? <OrganizerEventsSection controller={controller} /> : null,
    photos: view.photos.length ? <OrganizerPhotosSection photos={view.photos} /> : null,
    reviews: view.reviews.items.length || controller.review ? <OrganizerReviewsSection controller={controller} /> : null,
    about: view.about.text || view.about.facts.length || view.about.host ? <OrganizerAboutSection about={view.about} /> : null,
    claim: view.claim ? <OrganizerClaimSection claim={view.claim} onClaim={controller.openClaim} /> : null,
    credits: <OrganizerCreditsSection credits={view.credits} owner={ownerFooter} />,
  };
  const draw = (names: readonly OrganizerPageSection[]) => names.map((name) => <Fragment key={name}>{sections[name]}</Fragment>);
  return (
    <CatchStack gap={0}>
      {owner ? <CatchBand as="div" pb="none" pt="compact" width="profile">{owner}</CatchBand> : null}
      <CatchBand as="div" pb="none" pt="compact" width="profile">{draw(layout.hero)}</CatchBand>
      <CatchBand as="div" pb="regular" pt="compact" width="profile">
        <CatchStack collapseBelow="expanded" direction="row" gap={48} railSide="start" railWidth="wide" stickyRail>
          <CatchStack aria-label={view.name} as="aside" gap={14}>
            <OrganizerFollowPanels controller={controller} />
            {draw(layout.rail)}
          </CatchStack>
          <CatchStack gap="profile">{draw(layout.main)}</CatchStack>
        </CatchStack>
      </CatchBand>
    </CatchStack>
  );
}
