import {CatchCtaSection, CatchRoot} from "@catch/web-ui";
import {appMembershipsCopy as copy} from "@content/appMemberships";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {useAppDownloadCtas} from "../../marketing/controllers/useAppDownloadCtas";

/**
 * /app/memberships: where a prepaid membership renewal reminder lands when
 * the app does not open it. The member renews in the app, so the page says
 * to open it on the phone and offers the store badges. It never reads the
 * link's `?m=` membership id, shows nothing about the member and needs no
 * sign-in; it is noindex and kept out of analytics (privateRoutes).
 */
export function AppMembershipsPage() {
  const stores = useAppDownloadCtas({placement: "app_memberships"});
  return (
    <CatchRoot theme="day">
      <PublicSiteHeader />
      <WebsitePageMain id="top">
        <CatchCtaSection
          id="renew"
          kicker={copy.kicker}
          lead={copy.lead}
          level={1}
          stores={stores.map((store) => ({badgeSrc: store.badgeSrc, comingSoon: store.comingSoon, href: store.href || undefined,
            label: store.accessibleLabel, onClick: store.onClick, store: store.store}))}
          title={copy.title}
        />
      </WebsitePageMain>
      <PublicSiteFooter />
    </CatchRoot>
  );
}
