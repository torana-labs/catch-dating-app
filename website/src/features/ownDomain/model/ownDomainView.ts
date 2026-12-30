import {listingRequestHref} from "../../../content/listingRequest";
import {ownDomainCopy} from "../../../content/ownDomain";
import type {OrganizerPageView} from "../../organizers/model/organizerPageView";
import {mainSiteHref, onMainSite} from "./mainSite";

/**
 * The organizer page's view for the organizer's own address: the same facts,
 * every link of ours whole, Share giving this address, and one report link at
 * the foot.
 */
export function ownDomainView(view: OrganizerPageView, origin: string): OrganizerPageView {
  const {claim, credits, header, nextUp} = view;
  const report = listingRequestHref({kind: "organizer", id: view.organizerId});
  return {
    ...view,
    shareUrl: `${origin}/`,
    header: {...header, ...(header.tagActions ? {tagActions: {
      claim: header.tagActions.claim && onMainSite(header.tagActions.claim),
      report: onMainSite(header.tagActions.report),
    }} : {})},
    nextUp: nextUp && onMainSite(nextUp),
    moreDates: view.moreDates.map(onMainSite),
    upcoming: view.upcoming.map(onMainSite),
    links: view.links.map(onMainSite),
    claim: claim && {...claim, href: claim.href && mainSiteHref(claim.href)},
    credits: {...credits, actions: [
      // The main site's page words this link for listings; one report link is enough.
      ...credits.actions.filter((action) => action.href !== report).map(onMainSite),
      {label: ownDomainCopy.report, href: mainSiteHref(report), tone: "neutral"},
    ]},
  };
}
