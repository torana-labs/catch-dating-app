import {CatchButton, CatchRoot} from "@catch/web-ui";
import {Fragment, useMemo} from "react";
import type {PlaybookPageDocument} from "../../../content/playbook/playbookContract";
import type {CaptureSlots} from "../../../shared/media/captureSlot";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {matchPlaybookRoute, playbookPathForContentKey} from "../model/playbookRoutes";
import {playbookFormsPreviewToolSlot, playbookLeadForms} from "../model/playbookLeadForms";
import {PlaybookPhoneBar} from "./PlaybookPhoneBar";
import {playbookSectionNode} from "./PlaybookSections";
import {AskOutmoreBand} from "../../askOutmore/ui/AskOutmoreBand";
import {GuestPhoneBar} from "../../marketing/ui/GuestPhoneBar";
import {FoundingPlacesStrip} from "../../marketing/ui/FoundingPlacesStrip";
import {usePlaybookPageController, type PlaybookLeadFormSlots, type PlaybookPageController} from "../controllers/usePlaybookPageController";
import {usePlaybookTryItReveal} from "../controllers/usePlaybookTryItReveal";

/**
 * The site header in the page's variant (guest, host or the one-job
 * minimal), with its breadcrumb row, the page's own primary action when it
 * names one, and the founding-host strip on the pages that ask for it. Its
 * way to a place is the trial page, so that page's own strip has none.
 */
function PlaybookHeader({page, controller}: {page: PlaybookPageDocument; controller: PlaybookPageController}) {
  const {header} = page;
  const action = header.action ? controller.action(header.action, "header") : undefined;
  return (
    <PublicSiteHeader
      actions={action ? <CatchButton href={action.href} label={action.label} onPressed={action.onPressed} size="sm" /> : undefined}
      breadcrumbs={header.breadcrumbs ? {
        current: header.breadcrumbs.current,
        links: header.breadcrumbs.links.map((link) => ({label: link.label, href: controller.href(link.to)})),
      } : undefined}
      offer={header.foundingPlaces ? (
        <FoundingPlacesStrip href={page.route === "host_start" ? undefined : controller.href({route: "host_start"})} page={page.id} />
      ) : undefined}
      variant={header.variant}
    />
  );
}

/**
 * A page of the website redesign, drawn from its content file: the site
 * header in the page's variant, its sections in order through the kit's
 * components (./PlaybookSections), then the site footer in the page's
 * variant, or with the page's own columns, and the page's numbered notes, and the phone bar where
 * the page turns it on. `page` is validated and has its
 * brand tokens resolved (loadPlaybookPage); `captures` are the marketing
 * capture slots its media names. On the Forms page's owner preview
 * (./usePlaybookTryItReveal.ts) it draws the page with its try band and the
 * form tool, after hydration.
 */
export function PlaybookPage({page: written, captures, leadForms: slots = playbookLeadForms}: {
  page: PlaybookPageDocument;
  captures: CaptureSlots;
  leadForms?: PlaybookLeadFormSlots;
}) {
  const preview = usePlaybookTryItReveal(written);
  const page = preview ?? written;
  const leadForms = useMemo(() => preview ? {...slots, tool: playbookFormsPreviewToolSlot} : slots, [preview, slots]);
  const controller = usePlaybookPageController(page, leadForms);
  const context = {page, controller, captures};
  // Host, pricing and product pages take questions after their own; a page with none, after its last band.
  const askPath = playbookPathForContentKey(page.id);
  const group = askPath ? matchPlaybookRoute(askPath)?.route.group : undefined;
  const asks = askPath !== null && (group === "host" || group === "product");
  const askAfter = asks ? page.sections.filter((section) => section.type === "faq").at(-1) ?? page.sections.at(-1) : undefined;
  const footnotes = page.footer.footnotes?.map((footnote, index) => `${index + 1}. ${footnote.text}`);
  const columns = page.footer.columns?.map((column) => ({
    title: column.title,
    links: column.links.map((link) => ({label: link.label, href: controller.href(link.to)})),
  }));
  return (
    <CatchRoot theme="day">
      <PlaybookHeader controller={controller} page={page} />
      <WebsitePageMain>
        {page.sections.map((section) => (
          <Fragment key={section.id}>
            {playbookSectionNode(section, context)}
            {askPath && section === askAfter ? <AskOutmoreBand path={askPath} /> : null}
          </Fragment>
        ))}
      </WebsitePageMain>
      <PublicSiteFooter columns={columns} footnotes={footnotes} variant={page.footer.variant} />
      {!page.footer.phoneBar ? null : page.footer.variant === "guest" ? (
        <GuestPhoneBar href={controller.href({route: "visitor_discovery"})} source={`playbook_${page.id}`} />
      ) : <PlaybookPhoneBar action={page.header.action ? controller.link(page.header.action) : undefined} pageId={page.id} />}
    </CatchRoot>
  );
}
