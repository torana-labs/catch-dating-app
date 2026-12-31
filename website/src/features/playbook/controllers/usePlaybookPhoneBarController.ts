import {hostPricingFacts} from "@content/pricing";
import {interpolateContent as fill} from "@content/interpolate";
import {useEffect, useMemo, useState} from "react";
import {playbookCopy} from "../../../content/playbook/playbookCopy";
import {trackSiteCtaClick} from "../../../shared/site/siteTracking";
import {useFoundingPlaces} from "../../marketing/controllers/useFoundingPlaces";
import {playbookHref} from "../model/playbookHrefs";
import {playbookCtaLabel} from "./usePlaybookPageController";

const startHref = playbookHref({route: "host_start"});
/** Where a page's own "Start free trial" goes: the trial page, or the host landing's start band from the header. */
const ownStartHrefs: readonly string[] = [startHref, "/host/#start"];

/** The page's own ways to do what the bar does: its header, its strip and its bands. The footer's list of links is no button. */
const ownLinks = (hrefs: readonly string[]) => [...document.querySelectorAll<HTMLAnchorElement>("header a[href], aside a[href], main a[href]")]
  .filter((link) => hrefs.includes(link.getAttribute("href") ?? "") && !link.closest("footer"));

/**
 * Whether one of the page's own buttons to these places is on screen. True until the
 * browser has looked, as every page opens on its own button.
 */
function useOwnLinkOnScreen(hrefs: readonly string[]): boolean {
  const [onScreen, setOnScreen] = useState(true);
  useEffect(() => {
    if (typeof IntersectionObserver === "undefined") {
      setOnScreen(false);
      return undefined;
    }
    const visible = new Set<Element>();
    const observer = new IntersectionObserver((entries) => {
      for (const {isIntersecting, target} of entries) {
        if (isIntersecting) visible.add(target);
        else visible.delete(target);
      }
      setOnScreen(visible.size > 0);
    });
    const links = ownLinks(hrefs);
    for (const link of links) observer.observe(link);
    if (!links.length) setOnScreen(false);
    return () => observer.disconnect();
  }, [hrefs]);
  return onScreen;
}

/**
 * The phone bar of a playbook page: the free trial, saying the founding days
 * only while the visitor's own city has a place and the standard days
 * otherwise. A page whose header names another next step, such as a
 * walkthrough, gives the bar that step in place of the trial. Out of sight
 * while the page's own button for it is on screen.
 */
export function usePlaybookPhoneBarController(pageId: string, action?: {readonly label: string; readonly href: string}) {
  const {ownCity} = useFoundingPlaces();
  const copy = playbookCopy.phoneBar;
  const track = (label: string, href: string) => trackSiteCtaClick(playbookCtaLabel(pageId, "phone_bar", label), href);
  const ownHref = action?.href;
  const hrefs = useMemo(() => ownHref ? [ownHref] : ownStartHrefs, [ownHref]);
  const href = ownHref ?? startHref;
  return {
    concealed: useOwnLinkOnScreen(hrefs),
    label: copy.label,
    start: {
      label: action?.label ?? fill(copy.start, {days: ownCity?.trialDays ?? hostPricingFacts.trialDays}),
      href,
      onClick: () => track(action?.label ?? "start", href),
    },
    whatsappLabel: copy.whatsapp,
    trackWhatsapp: (href: string) => track("whatsapp", href),
  };
}
