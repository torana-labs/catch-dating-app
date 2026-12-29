import {CatchCtaSection, CatchRoot} from "@catch/web-ui";
import {appMembershipsCopy, membershipCheckoutCopy} from "@content/appMemberships";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {useAppDownloadCtas} from "../../marketing/controllers/useAppDownloadCtas";

type MembershipPageCopy = typeof appMembershipsCopy | typeof membershipCheckoutCopy;

/** One message sending a member to the app, with the store badges. */
function MembershipInTheApp({copy, id, placement}: {copy: MembershipPageCopy; id: string; placement: string}) {
  const stores = useAppDownloadCtas({placement});
  return (
    <CatchRoot theme="day">
      <PublicSiteHeader />
      <WebsitePageMain id="top">
        <CatchCtaSection
          id={id}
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

/**
 * /app/memberships: where a prepaid membership renewal reminder lands when
 * the app does not open it. The member renews in the app, so the page says
 * to open it on the phone and offers the store badges. It never reads the
 * link's `?m=` membership id, shows nothing about the member and needs no
 * sign-in; it is noindex and kept out of analytics (privateRoutes).
 */
export function AppMembershipsPage() {
  return <MembershipInTheApp copy={appMembershipsCopy} id="renew" placement="app_memberships" />;
}

/**
 * /membership/checkout: where a payment provider returns a member after
 * paying, or leaving, a prepaid membership checkout. Only the server knows
 * whether the payment went through, and the app asks it on return, so the
 * page claims no outcome: it never reads the address's checkout id or the
 * provider's own status. Noindex and kept out of analytics.
 */
export function MembershipCheckoutPage() {
  return <MembershipInTheApp copy={membershipCheckoutCopy} id="return" placement="membership_checkout" />;
}
