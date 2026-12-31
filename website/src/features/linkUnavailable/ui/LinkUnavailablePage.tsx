import {CatchCtaSection, CatchRoot} from "@catch/web-ui";
import {linkUnavailableCopy as copy} from "@content/linkUnavailable";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";

/**
 * /link-unavailable/: where the public link redirect (openLink) sends someone
 * whose link it can't find or can't look up in time. It is given nothing about
 * the link, so it says what to try next; it is noindex and kept out of
 * analytics (privateRoutes).
 */
export function LinkUnavailablePage() {
  return (
    <CatchRoot theme="day">
      <PublicSiteHeader />
      <WebsitePageMain id="top">
        <CatchCtaSection actions={[copy.explore, copy.help]} id="link-unavailable" kicker={copy.kicker} lead={copy.lead} level={1} title={copy.title} />
      </WebsitePageMain>
      <PublicSiteFooter />
    </CatchRoot>
  );
}
