import {CatchButton, CatchRoot, CatchSiteFooter, CatchTopBar} from "@catch/web-ui";
import type {ReactNode} from "react";
import {signInCopy} from "../../../content/account";
import {
  publicSiteCopy,
  siteFooterCopy,
  siteFooterDefaultCities,
  siteFooterLegalLinks,
  siteHeaderCopy,
  whatsappChatHref,
  type SiteLinkCopy,
} from "../../../content/site";
import {WebsitePageMain} from "../../../shared/site";
import {mainSiteHref, onMainSite} from "../model/mainSite";

/**
 * A page on an organizer's own address: the public site's header and footer
 * around it, with every link whole. PublicSiteHeader
 * and PublicSiteFooter link their wordmarks to "/", which here is the
 * organizer's own page, and record clicks. These draw the same system
 * components from the same words; OwnDomainPage.test.tsx fails when a link
 * differs from the public site's.
 */
export function OwnDomainShell({children, id}: {children?: ReactNode; id: string}) {
  return <CatchRoot theme="day">
    <Header />
    <WebsitePageMain id={id}>{children}</WebsitePageMain>
    <Footer />
  </CatchRoot>;
}

function Header() {
  const nav = [publicSiteCopy.whatsOn, ...siteHeaderCopy.guest.nav.flatMap((entry) => "links" in entry ? entry.links : [entry])];
  const action = onMainSite(siteHeaderCopy.guest.action);
  const signIn = {label: signInCopy.headerSignIn, href: mainSiteHref("/account/")};
  return <CatchTopBar
    account={<CatchButton href={signIn.href} label={signIn.label} leadingIcon="person" size="sm" variant="secondary" />}
    actions={<CatchButton href={action.href} label={action.label} size="sm" />}
    homeHref={mainSiteHref("/")}
    links={nav.map(onMainSite)}
    linksLabel={publicSiteCopy.menu.navLabel}
    menuExtras={[signIn]}
    menuLabel={publicSiteCopy.menu.openLabel}
    title={publicSiteCopy.wordmark}
    variant="site"
  />;
}

const [whatsOn, app] = siteFooterCopy.explore;
const helpLinks: readonly SiteLinkCopy[] = [...siteFooterLegalLinks, ...siteFooterCopy.extraLinks];
/** No Privacy choices: nothing on this page asks for consent, because nothing here measures. */
const footerGroups = [
  {title: siteFooterCopy.groups.explore, links: [whatsOn, siteFooterCopy.safety, app]},
  {title: siteFooterCopy.groups.cities, links: siteFooterDefaultCities.map(({href, label}) => ({href, label}))},
  {title: siteFooterCopy.groups.hosts, links: siteFooterCopy.hosts},
  {title: siteFooterCopy.groups.help, links: siteFooterCopy.helpOrder.flatMap((href) => helpLinks.filter((link) => link.href === href))},
].map((group) => ({...group, links: group.links.map((link) => onMainSite(link))}));

function Footer() {
  const {guestHelp, guestMessage, title, whatsapp} = siteFooterCopy.helpBand;
  return <CatchSiteFooter
    brandHref={mainSiteHref("/")}
    brandLabel={publicSiteCopy.wordmark}
    columns={5}
    groups={footerGroups}
    headerActions={<>
      <CatchButton href={whatsappChatHref(guestMessage)} label={whatsapp} size="sm" variant="light" />
      <CatchButton href={mainSiteHref(guestHelp.href)} label={guestHelp.label} size="sm" variant="ghost" />
    </>}
    headerTitle={title}
    navLabel={siteFooterCopy.nav}
    note={publicSiteCopy.footerOperator}
    tagline={siteFooterCopy.tagline}
  />;
}
