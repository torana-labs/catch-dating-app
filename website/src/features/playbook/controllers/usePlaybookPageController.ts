import type {CatchBandAction, CatchBandLink} from "@catch/web-ui";
import {useMemo, type ReactNode} from "react";
import {interpolateContent as fill} from "../../../content/interpolate";
import {
  playbookOpensWhatsApp,
  type PlaybookAction,
  type PlaybookDestination,
  type PlaybookLeadForm,
  type PlaybookPageDocument,
} from "../../../content/playbook/playbookContract.ts";
import {slugForTracking, trackSiteCtaClick} from "../../../shared/site/siteTracking";
import {useVisitorCity} from "../../marketing/controllers/useVisitorCity";
import {playbookHref} from "../model/playbookHrefs.ts";

/** What a lead form slot is given: the form's words and where it sits, for its tagged capture. */
export interface PlaybookLeadFormProps {
  readonly form: PlaybookLeadForm;
  readonly pageId: string;
  readonly sectionId: string;
  /** The band it sits in: a split's second column, or a closing band's capture. */
  readonly placement: "split" | "cta";
  /** The heading level of a tool card's title: 2 right under the page's own title, 3 otherwise. */
  readonly titleLevel?: 2 | 3;
}

/**
 * The lead forms a page may show, by the request kind its content names
 * (`guide`). A form renders only when its kind's slot is filled and the slot
 * draws it, so no page shows a form that submits to nowhere; the page's
 * actions carry the WhatsApp way beside it, or alone. ./playbookLeadForms.ts
 * fills the slots of the kinds the website lead intake takes.
 */
export type PlaybookLeadFormSlots = {readonly [Kind in PlaybookLeadForm["requestKind"]]?: (props: PlaybookLeadFormProps) => ReactNode};

/** The analytics label of one action: the page, the section and the action's words. */
export function playbookCtaLabel(pageId: string, sectionId: string, label: string): string {
  return ["playbook", slugForTracking(pageId), slugForTracking(sectionId), slugForTracking(label)].join("_");
}

export interface PlaybookPageController {
  readonly href: (to: PlaybookDestination) => string;
  /** A link's words: `{city}` in the label of a new-to-the-city link is the visitor's city. */
  readonly label: (link: {readonly label: string; readonly to: PlaybookDestination}) => string;
  /** An action as the kit's band button: its link, its weight, and its tagged click. WhatsApp opens in a new tab. */
  readonly action: (item: PlaybookAction, sectionId: string) => CatchBandAction;
  readonly actions: (items: readonly PlaybookAction[] | undefined, sectionId: string) => CatchBandAction[] | undefined;
  /** An action drawn as a plain link, where the kit has no click to tag. */
  readonly link: (item: PlaybookAction) => CatchBandLink;
  /** The section's lead form, or null while its kind's slot is empty or cannot draw it. */
  readonly leadForm: (form: PlaybookLeadForm | undefined, sectionId: string, placement: PlaybookLeadFormProps["placement"], titleLevel?: PlaybookLeadFormProps["titleLevel"]) => ReactNode;
}

/** CTA analytics, route and WhatsApp destinations and lead-form slots for one page. */
export function usePlaybookPageController(page: PlaybookPageDocument, leadForms: PlaybookLeadFormSlots = {}): PlaybookPageController {
  const city = useVisitorCity();
  return useMemo(() => {
    const href = (to: PlaybookDestination) => playbookHref(to, city.slug);
    const label = (link: {readonly label: string; readonly to: PlaybookDestination}) =>
      "kind" in link.to && link.to.kind === "newToCity" ? fill(link.label, {city: city.label}) : link.label;
    const action = (item: PlaybookAction, sectionId: string): CatchBandAction => {
      const to = href(item.to);
      return {
        label: label(item),
        href: to,
        newTab: playbookOpensWhatsApp(item.to),
        onPressed: () => trackSiteCtaClick(playbookCtaLabel(page.id, sectionId, item.label), to),
        ...(item.emphasis ? {variant: item.emphasis} : {}),
      };
    };
    return {
      href,
      label,
      action,
      actions: (items, sectionId) => items?.map((item) => action(item, sectionId)),
      link: (item) => ({label: label(item), href: href(item.to)}),
      leadForm: (form, sectionId, placement, titleLevel) => {
        const slot = form ? leadForms[form.requestKind] : undefined;
        return form && slot ? slot({form, pageId: page.id, sectionId, placement, ...(titleLevel ? {titleLevel} : {})}) : null;
      },
    };
  }, [city, leadForms, page.id]);
}
