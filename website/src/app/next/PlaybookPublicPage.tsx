"use client";
import type {PlaybookPageDocument} from "../../content/playbook/playbookContract";
import dynamic from "next/dynamic";
import {playbookStructuredData} from "../../features/playbook/model/playbookStructuredData";
import {MarketingConsentBanner} from "../../features/marketing/ui/MarketingConsentBanner";
import {publicJsonLd} from "../../shared/next/publicJsonLd";
import {PageShell} from "../../shared/site";
import {useLocation} from "react-router";
import {withCaptures} from "./withCaptures";
import {useHashScroll, useMarketingAnalytics} from "../usePageLifecycle";

// Its sections and their captures load only on a playbook page: this file is in every public page's code.
const PlaybookPage = dynamic(() => withCaptures(import("../../features/playbook/ui/PlaybookPage").then(m => m.PlaybookPage)));

/**
 * A redesign page on the Next render: the copy is in the server HTML, with
 * its FAQPage and BreadcrumbList structured data. The server resolved and
 * validated the page (resolvePublicRoute), so a page without content never
 * reaches here.
 */
export function PlaybookPublicPage({page, canonicalPath}: {page: PlaybookPageDocument; canonicalPath: string}) {
  const location = useLocation();
  useHashScroll("playbook", location.hash);
  useMarketingAnalytics("playbook", location.pathname);
  const structured = playbookStructuredData(page, canonicalPath);
  return (
    <PageShell>
      {structured ? <script type="application/ld+json" dangerouslySetInnerHTML={{__html: publicJsonLd(structured)}} /> : null}
      <PlaybookPage page={page} />
      <MarketingConsentBanner serverRendered />
    </PageShell>
  );
}
