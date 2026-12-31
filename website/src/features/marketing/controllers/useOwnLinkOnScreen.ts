import {useEffect, useState} from "react";

/** The page's own ways to do what the bar does: its header, its strip and its bands. The footer's list of links is no button. */
const ownLinks = (hrefs: readonly string[]) => [...document.querySelectorAll<HTMLAnchorElement>("header a[href], aside a[href], main a[href]")]
  .filter((link) => hrefs.includes(link.getAttribute("href") ?? "") && !link.closest("footer"));

/**
 * Whether one of the page's own buttons to these places is on screen. True until the
 * browser has looked, as every page opens on its own button.
 */
export function useOwnLinkOnScreen(hrefs: readonly string[]): boolean {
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
