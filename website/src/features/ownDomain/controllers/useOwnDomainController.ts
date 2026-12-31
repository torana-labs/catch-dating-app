import {useMemo, useState} from "react";
import type {OrganizerPageController} from "../../organizers/controllers/useOrganizerPageController";
import type {OrganizerPageRecord} from "../../organizers/model/organizerPage";
import {followHash, organizerPageView} from "../../organizers/model/organizerPageView";
import {mainSiteHref} from "../model/mainSite";
import {ownDomainView} from "../model/ownDomainView";

const nothing = () => undefined;
const openHref = (href: string) => window.location.assign(href);

/**
 * The organizer page's controller on the organizer's own address. Sign-in,
 * App Check and our backend answer only on the main site, so whatever needs
 * them opens the organizer's page there. Only Share works in place, and
 * nothing is counted here.
 */
export function useOwnDomainController({open = openHref, origin, page, readAt}: {
  /** Leaves for the main site; tests pass a fake. */
  open?: (href: string) => void;
  origin: string;
  page: OrganizerPageRecord;
  readAt: number;
}): OrganizerPageController {
  const view = useMemo(() => ownDomainView(organizerPageView(page, readAt), origin), [origin, page, readAt]);
  const [shareOpen, setShareOpen] = useState(false);
  const [copyState, setCopyState] = useState<"idle" | "copied" | "failed">("idle");
  const main = mainSiteHref(page.path);

  async function copyLink() {
    try {
      await navigator.clipboard.writeText(view.shareUrl);
      setCopyState("copied");
    } catch {setCopyState("failed");}
  }

  return {
    role: "guest",
    view,
    follow: {following: false, byPhone: true, pending: false, press: () => open(`${main}${followHash}`), error: "", account: null, phone: null},
    share: {
      open: shareOpen,
      toggle: () => {setShareOpen((shown) => !shown); setCopyState("idle");},
      url: view.shareUrl,
      displayUrl: new URL(origin).hostname,
      copy: () => void copyLink(),
      copyState,
    },
    // The form never opens here; its button goes to the reviews on the main site.
    review: view.reviews.writable ? {
      open: false, toggle: () => open(`${main}#reviews`), stars: 0, setStars: nothing, text: "", setText: nothing,
      name: "", setName: nothing, error: "", pending: false, done: null, submit: nothing,
    } : null,
    openLink: nothing,
    openEvent: nothing,
    openClaim: nothing,
  };
}
