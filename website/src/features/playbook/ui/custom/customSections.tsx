import type {ComponentType} from "react";
import type {PlaybookSectionOf} from "../../../../content/playbook/playbookContract";
import type {CaptureSlots} from "../../../../shared/media/captureSlot";
import {FounderNote} from "../../../marketing/ui/FounderNote";
import {DemoNightBand} from "../../../demoNight/ui/DemoNightBand";
import {FoundingPlacesBand} from "../../../marketing/ui/FoundingPlacesBand";
import {AppLaunchNotice} from "../../../marketing/ui/AppLaunchNotice";
import {LastEventReport} from "../../../marketing/ui/LastEventReport";
import {NoShowCalculator} from "../../../marketing/ui/NoShowCalculator";
import {PricingFeeCalculator} from "../../../marketing/ui/PricingFeeCalculator";
import {HostTrialStart} from "../../../hostStart/ui/HostTrialStart";
import {HostCompareSection} from "./HostCompareSection";
import {PricingCapBand, PricingExamplesBand, PricingFeeBand, PricingIncludedBand, PricingOrganisationsBand} from "../../../marketing/ui/PricingBands";
import type {PlaybookPageController} from "../../controllers/usePlaybookPageController";
import type {ReadyPlaybookCustomComponent} from "../../model/readyCustomSections";

/**
 * What a custom section component gets: the section it sits in (a custom
 * section, or the pricing section whose calculator slot it fills), its words
 * by key, and the page's controller and captures.
 */
export interface PlaybookCustomSectionProps {
  readonly section: PlaybookSectionOf<"custom"> | PlaybookSectionOf<"pricing">;
  readonly labels: Readonly<Record<string, string>>;
  readonly controller: PlaybookPageController;
  readonly captures: CaptureSlots;
}

/**
 * /pricing/'s fee band (pricingCalculator): the page headline over the rate,
 * how the fee works and the calculator, all from the shared fee model, with
 * the trial and WhatsApp actions from its labels. In a pricing section's
 * calculator slot it is the calculator alone.
 */
function PricingCalculatorSection({section, labels, controller}: PlaybookCustomSectionProps) {
  if (section.type !== "custom") return <PricingFeeCalculator />;
  const actions = controller.actions([
    {label: labels.start, to: {route: "host_start"}, emphasis: "primary"},
    {label: labels.talk, to: {kind: "whatsapp", message: labels.talkMessage}, emphasis: "secondary"},
  ], section.id);
  return <PricingFeeBand actions={actions ?? []} id={section.id} kicker={section.kicker ?? ""} title={section.pageTitle ? section.title : undefined} />;
}

/** /pricing/'s cap band (pricingCap): its words beside the cap chart the fee model works out. */
function PricingCapSection({section}: PlaybookCustomSectionProps) {
  if (section.type !== "custom" || !section.title) return null;
  return <PricingCapBand ground={section.ground} id={section.id} kicker={section.kicker} lead={section.lead} title={section.title} />;
}

/** /pricing/'s "Included" band (pricingIncluded): every label but `label` (the group's name) is a feature tag, in page order. */
function PricingIncludedSection({section, labels}: PlaybookCustomSectionProps) {
  if (section.type !== "custom" || !section.title) return null;
  const items = (section.labels ?? []).filter((item) => item.key !== "label").map((item) => item.text);
  return <PricingIncludedBand ground={section.ground} id={section.id} items={items} kicker={section.kicker} label={labels.label ?? section.title} lead={section.lead} title={section.title} />;
}

/** /pricing/'s worked examples (pricingExamples): its header over the fee on six kinds of night, from the fee model, with the foot line from its labels. */
function PricingExamplesSection({section, labels}: PlaybookCustomSectionProps) {
  if (section.type !== "custom" || !section.title) return null;
  return <PricingExamplesBand foot={labels.foot} ground={section.ground} id={section.id} kicker={section.kicker} title={section.title} />;
}

/** /pricing/'s organizations band (pricingOrganisations): its words beside the walkthrough request page and the weddings page. */
function PricingOrganisationsSection({section, labels, controller}: PlaybookCustomSectionProps) {
  if (section.type !== "custom" || !section.title) return null;
  const actions = controller.actions([
    {label: labels.walkthrough, to: {route: "host_walkthrough"}, emphasis: "primary"},
    {label: labels.weddings, to: {route: "weddings"}, emphasis: "secondary"},
  ], section.id) ?? [];
  return <PricingOrganisationsBand actions={actions} ground={section.ground} id={section.id} kicker={section.kicker} lead={section.lead} title={section.title} />;
}

/** /pricing/'s founding places (foundingPlaces): its words over every city's open places, from the live counters; nothing while none is open. */
function FoundingPlacesSection({section}: PlaybookCustomSectionProps) {
  if (section.type !== "custom" || !section.title) return null;
  return <FoundingPlacesBand ground={section.ground} id={section.id} kicker={section.kicker} lead={section.lead} title={section.title} />;
}

/** /about/'s founder note (founderNote): its words and the person live in content/founder.ts; nothing until both name and photo are supplied. */
function FounderNoteSection({section}: PlaybookCustomSectionProps) {
  return <FounderNote ground={section.ground} id={section.id} />;
}

/** /tools/no-show-calculator/'s calculator (noShowCalculator): the host's own numbers in, what no-shows cost out, with its words from its labels. */
function NoShowCalculatorSection({section, labels}: PlaybookCustomSectionProps) {
  if (section.type !== "custom") return null;
  return <NoShowCalculator ground={section.ground} id={section.id} kicker={section.kicker} labels={labels} lead={section.lead} pageTitle={section.pageTitle} title={section.title} />;
}

/** /app/'s launch notice (appLaunchNotice): the homepage's app notice form, with a city picker; its city label from its labels. */
function AppLaunchNoticeSection({section, labels}: PlaybookCustomSectionProps) {
  if (section.type !== "custom") return null;
  return <AppLaunchNotice ground={section.ground} id={section.id} kicker={section.kicker} labels={labels} lead={section.lead} title={section.title} />;
}

/**
 * /product/reports-and-payouts/'s numbers-only report (lastEventReport): the
 * host's last event and current tool's fee in, its sales, show-up rate and
 * the two fees out, all worked out in the page, with its words from its labels.
 */
function LastEventReportSection({section, labels}: PlaybookCustomSectionProps) {
  if (section.type !== "custom") return null;
  return <LastEventReport ground={section.ground} id={section.id} kicker={section.kicker} labels={labels} lead={section.lead} pageTitle={section.pageTitle} title={section.title} />;
}

/** /host/start/'s first band (hostTrialStart): the trial, the founding offer while places are open, and the Host app. */
function HostTrialStartSection({section, labels, controller}: PlaybookCustomSectionProps) {
  if (section.type !== "custom" || !section.title) return null;
  return <HostTrialStart founding={{kicker: labels.foundingKicker, title: labels.foundingTitle}} ground={section.ground} id={section.id}
    kicker={section.kicker} lead={section.lead} pageHref={controller.href({route: "host_start", anchor: section.id})} title={section.title} />;
}

/** /host/demo/'s ready-made nights (demoNights): a quiz, a run or a supper a visitor starts as a practice session; its own words are content/demoNight.ts's. */
function DemoNightsSection({section, controller}: PlaybookCustomSectionProps) {
  if (section.type !== "custom" || !section.title) return null;
  return <DemoNightBand ground={section.ground} id={section.id} kicker={section.kicker} lead={section.lead} startHref={controller.href({route: "host_start"})} title={section.title} />;
}

/**
 * The closed registry of custom section components, by the key a page names
 * (`"component": "noShowCalculator"`, or a pricing section's
 * `"calculator": "pricingCalculator"`). Each is added with its own PR, beside
 * its key in ./readyCustomSections.ts.
 */
export const playbookCustomSections: {readonly [K in ReadyPlaybookCustomComponent]: ComponentType<PlaybookCustomSectionProps>} = {
  pricingCalculator: PricingCalculatorSection,
  pricingExamples: PricingExamplesSection,
  pricingCap: PricingCapSection,
  pricingIncluded: PricingIncludedSection,
  pricingOrganisations: PricingOrganisationsSection,
  foundingPlaces: FoundingPlacesSection,
  noShowCalculator: NoShowCalculatorSection,
  appLaunchNotice: AppLaunchNoticeSection,
  lastEventReport: LastEventReportSection,
  hostCompare: HostCompareSection,
  hostTrialStart: HostTrialStartSection,
  founderNote: FounderNoteSection,
  demoNights: DemoNightsSection,
};
