import {createElement, type ReactNode} from "react";
import {lazyPart, type LazyPart} from "../../../shared/lazyPart";
import {playbookTryItTool, websiteReadyTryItCommands} from "../../tryIt/model/tryItModel";
import {AppLinkCapture} from "../../marketing/ui/AppLinkCapture";
import {playbookLeadFormNode} from "../ui/PlaybookLeadForm";
import type {PlaybookLeadFormProps, PlaybookLeadFormSlots} from "../controllers/usePlaybookPageController";

/** A feature's `...Node` function as a part whose code loads only on the page that draws it. */
const toolPart = <P extends object>(load: () => Promise<(props: P) => ReactNode>): LazyPart<P> =>
  lazyPart(async () => {
    const node = await load();
    return (props: P) => node(props);
  });
const GuestImportPart = toolPart(async () => (await import("../../guestImportTryIt/ui/GuestImportTool")).guestImportToolNode);
const PastSalesPart = toolPart(async () => (await import("../../pastSalesTryIt/ui/PastSalesTool")).pastSalesToolNode);
const NightPlanPart = toolPart(async () => (await import("../../tryIt/ui/NightPlanTryIt")).nightPlanTryItNode);
const TryItPart = toolPart(async () => (await import("../../tryIt/ui/TryItTool")).tryItToolNode);
const WalkthroughPart = toolPart(async () => (await import("../../walkthroughs/ui/WalkthroughBooking")).walkthroughBookingNode);
const ReferralSignInPart = toolPart(async () => (await import("../../referral/ui/ReferralSignIn")).referralSignInNode);

/** Loads every tool, for a test that draws a page and reads it at once. */
export async function preloadPlaybookTools(): Promise<void> {
  await Promise.all([GuestImportPart, PastSalesPart, NightPlanPart, TryItPart, WalkthroughPart, ReferralSignInPart].map((part) => part.preload()));
}

/** A form starts empty on every page: its part is keyed by page, band and form. */
const formKey = ({form, pageId, sectionId}: Pick<PlaybookLeadFormProps, "form" | "pageId" | "sectionId">) => `${pageId}-${sectionId}-${form.id}`;

/**
 * A tool form's slot: the page's try-it tool (features/tryIt), running its
 * command, when the page has one whose command is website-ready
 * (tryItModel: playbookTryItTools, websiteReadyTryItCommands); otherwise
 * nothing. A tool form reads a link (`input` url or text) or, for the guest
 * list tool (features/guestImportTryIt) and Reports' export upload
 * (features/pastSalesTryIt), a file; the plan-a-night tool (`input` text)
 * draws its own format and head count fields. Never a number. `ready` is
 * the website-ready commands (websiteReadyTryItCommands).
 */
const toolFormSlot = (ready: readonly string[]) => ({form, pageId, sectionId, placement}: PlaybookLeadFormProps) => {
  const tool = (form.input ?? "tel") === "tel" ? null : playbookTryItTool(pageId, ready);
  const key = formKey({form, pageId, sectionId});
  if (tool === "guests") return form.input === "file" ? createElement(GuestImportPart, {key, form, pageId, sectionId}) : null;
  if (tool === "report") return form.input === "file" ? createElement(PastSalesPart, {key, form, placement, pageId, sectionId}) : null;
  if (tool === "night") return form.input === "text" ? createElement(NightPlanPart, {key, form, pageId, sectionId}) : null;
  return tool && form.input !== "file" ? createElement(TryItPart, {key, form, tool, placement, pageId, sectionId}) : null;
};
const playbookToolFormNode = toolFormSlot(websiteReadyTryItCommands);

/**
 * The tool slot on the Forms page's owner preview (?tryit=forms,
 * ./usePlaybookTryItReveal.ts): form.import-from-link counts as website-ready
 * there, and only there, so its hidden tool can be tried on the live site
 * before it ships. Every other tool is as playbookLeadForms draws it.
 */
export const playbookFormsPreviewToolSlot = toolFormSlot([...websiteReadyTryItCommands, "form.import-from-link"]);

/** The /refer/ form: the referral lead form with its sign-in (features/referral) above it. */
function playbookReferralFormNode(props: PlaybookLeadFormProps) {
  return playbookLeadFormNode(props, createElement(ReferralSignInPart));
}

/**
 * An app link request's slot: the site's one "Text me the link" capture
 * (features/marketing), its words from content/appDownload.ts and the
 * page's form id as its entry. Keyed by page, band and form.
 */
function playbookAppLinkFormNode({form, pageId, sectionId}: PlaybookLeadFormProps) {
  return createElement(AppLinkCapture, {formId: form.id, key: formKey({form, pageId, sectionId})});
}

/**
 * The walkthrough page's form: the slot picker (features/walkthroughs), which
 * books an open time with getWalkthroughSlots and bookWalkthrough. When no
 * time can be booked (none open, booking closed, or the slots cannot be
 * read) the page's request form stands below it.
 */
function playbookWalkthroughFormNode(props: PlaybookLeadFormProps) {
  return createElement(WalkthroughPart, {...props, key: formKey(props), fallback: playbookLeadFormNode(props)});
}

/**
 * The lead forms that have a backend, by request kind: send me the setup
 * guide, list your space, get a demo link, text me the app link and refer a
 * host post to the website lead intake (/api/join-waitlist), the referral
 * with the sign-in that credits it above (features/referral); a walkthrough
 * books a time with the slot picker; a tool form runs its page's try-it
 * command. Kinds left out keep to the page's WhatsApp actions.
 */
export const playbookLeadForms: PlaybookLeadFormSlots = {
  guide: playbookLeadFormNode,
  venue: playbookLeadFormNode,
  demo: playbookLeadFormNode,
  walkthrough: playbookWalkthroughFormNode,
  app_link: playbookAppLinkFormNode,
  tool: playbookToolFormNode,
  referral: playbookReferralFormNode,
};
