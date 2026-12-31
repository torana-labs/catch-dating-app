import {
  CatchAppCaptureImage,
  CatchArticleBody,
  type CatchBandAction,
  catchBandColor,
  type CatchBandGround,
  CatchBandHeader,
  CatchButton,
  CatchCardGrid,
  type CatchCardGridCity,
  CatchComparisonTable,
  CatchCtaSection,
  CatchFaqSection,
  CatchFeatureTile,
  CatchFlowLayout,
  CatchFormStepList,
  CatchGroundCard,
  CatchHeroSection,
  CatchIndexRow,
  CatchPageTabBar,
  CatchPricingSection,
  CatchScreenPreview,
  CatchSplitSection,
  CatchStack,
  CatchStorySection,
  CatchSurface,
  CatchTabSection,
  CatchText,
} from "@catch/web-ui";
import dynamic from "next/dynamic";
import type {ComponentType, ReactNode} from "react";
import {playbookCopy} from "../../../content/playbook/playbookCopy";
import {
  playbookGrounds,
  playbookOpensWhatsApp,
  type PlaybookAction,
  type PlaybookGround,
  type PlaybookMedia,
  type PlaybookPageDocument,
  type PlaybookSectionOf,
} from "../../../content/playbook/playbookContract";
import {captureFragment, captureSlot, type CaptureSlots} from "../../../shared/media/captureSlot";
import {useStoreBadges} from "../../marketing/controllers/useAppDownloadCtas";
import type {BoundPlaybookSectionType} from "../model/playbookBindings";
import {AppDownloadQr} from "../../marketing/ui/AppDownloadQr";
import type {PlaybookCustomSectionProps} from "./custom/customSections";
import {LeadAlternative} from "./LeadAlternative";
import {brand} from "../../../content/brand";
import {citiesPageCopy} from "../../../content/citiesPage";
import {whatsappChatCopy} from "../../../content/site";
import {websiteCities} from "../../../content/markets";
import {publishedHostStories} from "../../../content/stories/hostStories";
import {hostStoryCards} from "../../marketing/model/hostStoryCards";
import {playbookHref} from "../model/playbookHrefs";
import {playbookCtaLabel, type PlaybookPageController} from "../controllers/usePlaybookPageController";
import {useHostQuestionHref} from "../../../shared/site";
import {trackSiteCtaClick} from "../../../shared/site/siteTracking";

// The contract's grounds are exactly the kit's: a ground added to either
// side fails here until the other has it too.
type SameSet<A, B> = [A] extends [B] ? ([B] extends [A] ? true : never) : never;
const groundParity: SameSet<PlaybookGround, CatchBandGround> = true;
void groundParity;
void playbookGrounds;

/** What every section binding gets besides its own section. */
export interface PlaybookSectionContext {
  readonly page: PlaybookPageDocument;
  readonly controller: PlaybookPageController;
  readonly captures: CaptureSlots;
}

type Binding<T extends BoundPlaybookSectionType> = ComponentType<{section: PlaybookSectionOf<T>; context: PlaybookSectionContext}>;

/** The kit's footnote mark on a proof line: its number, linking to the note under the page. */
function footnoteMark(page: PlaybookPageDocument, id: string | undefined) {
  if (!id) return undefined;
  const index = (page.footer.footnotes ?? []).findIndex((footnote) => footnote.id === id);
  return {label: String(index + 1)};
}

/** A white card of links, one row each: the guides on the playbooks page, with their reading times. */
function LinksCard({card}: {card: Extract<PlaybookMedia, {kind: "links"}>}) {
  return (
    <CatchGroundCard ground="white">
      <CatchStack gap={8}>
        <CatchText as="h2" variant="title-bar">{card.title}</CatchText>
        <CatchStack gap={0}>
          {card.items.map((item) => (
            <CatchIndexRow density="roomy" href={playbookHref(item.to)} key={item.title} subtitle={item.note} title={item.title} wrap />
          ))}
        </CatchStack>
      </CatchStack>
    </CatchGroundCard>
  );
}

/**
 * One media item as the kit draws it: a capture of the real app in its device
 * frame, a photo, a card of links or a QR code. App screens are never drawn: they come only from
 * the capture pipeline (docs/marketing_app_media_pipeline.md). A capture
 * carries its caption, except in a hero, which never captions its screen
 * (the lead already says it). A hero's screen loads with the page; every
 * other one loads as the reader scrolls near it. A closing band's phone
 * bleeds: it runs off the band's bottom edge and draws no caption.
 */
function PlaybookMediaView({media, captures, hero = false, bleed = false}: {media: PlaybookMedia; captures: CaptureSlots; hero?: boolean; bleed?: boolean}) {
  if (media.kind === "capture") {
    const capture = captureSlot(captures, media.slot, hero ? "eager" : "lazy");
    if (!capture) return null;
    const tablet = capture.width > capture.height;
    return (
      <CatchAppCaptureImage {...capture} alt={media.alt ?? capture.alt} bleed={bleed} caption={hero || bleed ? undefined : capture.caption}
        device={capture.device ?? (tablet ? "tablet" : "phone")} size={tablet ? "fill" : hero ? "hero" : "md"} />
    );
  }
  if (media.kind === "qr") {
    const href = playbookHref(media.to);
    const url = href.startsWith("/") ? `${brand.web.origin}${href}` : href;
    return <CatchScreenPreview flat kind="card" qr={url} semanticsLabel={media.label} title={media.label} />;
  }
  if (media.kind === "links") return <LinksCard card={media} />;
  return <CatchScreenPreview image={media.asset} kind="photo" semanticsLabel={media.alt} tag={media.note} />;
}

function media(section: {media?: PlaybookMedia}, captures: CaptureSlots): ReactNode {
  return section.media ? <PlaybookMediaView captures={captures} media={section.media} /> : undefined;
}

/**
 * Tiles in 2, 3 or 4 grid columns, or six across (a row of equal tiles that
 * stacks below the expanded width), as the How it works step grid is.
 */
function TileGrid({columns, compactColumns, children}: {columns: number | undefined; compactColumns?: 1 | 2; children: ReactNode}) {
  if (columns === 6) return <CatchStack collapseBelow="expanded" direction="row" equal gap={16}>{children}</CatchStack>;
  return <CatchStack columns={columns === 2 || columns === 4 ? columns : 3} compactColumns={compactColumns}>{children}</CatchStack>;
}

/** True when any of the actions opens a WhatsApp chat: the reply line goes beside it. */
function opensWhatsApp(items: readonly (PlaybookAction | undefined)[] | undefined): boolean {
  return Boolean(items?.some((item) => item && playbookOpensWhatsApp(item.to)));
}

/** "We reply on WhatsApp, usually within an hour." beside WhatsApp actions; the line is the renderer's, never page copy. */
function WhatsAppReply() {
  return <CatchText tone="secondary" variant="body-meta">{playbookCopy.whatsappReply}</CatchText>;
}

function withWhatsAppReply(line: string | undefined, items: readonly (PlaybookAction | undefined)[] | undefined): string | undefined {
  if (!opensWhatsApp(items)) return line;
  return line ? `${line} ${playbookCopy.whatsappReply}` : playbookCopy.whatsappReply;
}

function ActionRow({actions, whatsapp = false}: {actions: readonly CatchBandAction[] | undefined; whatsapp?: boolean}) {
  if (!actions?.length) return null;
  return (
    <CatchStack gap={8}>
      <CatchStack direction="row" gap={12} wrap>
        {actions.map((action, index) => (
          <CatchButton href={action.href} key={`${action.label}-${index}`} label={action.label} newTab={action.newTab} onPressed={action.onPressed}
            variant={action.variant ?? (index === 0 ? "primary" : "secondary")} />
        ))}
      </CatchStack>
      {whatsapp ? <WhatsAppReply /> : null}
    </CatchStack>
  );
}

const HeroBinding: Binding<"hero"> = ({section, context}) => {
  const {controller, captures, page} = context;
  // A photo or a card of links stands inside the band, on its ground; a screen hangs from the band's foot.
  const inset = section.media?.kind === "photo" || section.media?.kind === "links";
  const screen = section.media?.kind === "capture" ? section.media.slot : undefined;
  const fragments = screen
    ? (section.fragments ?? []).flatMap((slot) => captureFragment(captures, slot, screen) ?? [])
    : [];
  return (
    <CatchHeroSection
      actions={controller.actions(section.actions, section.id)}
      fragments={fragments}
      ground={section.ground}
      id={section.id}
      kicker={section.kicker}
      labels={section.tags}
      lead={section.lead}
      link={section.aside ? controller.link(section.aside) : undefined}
      media={section.media ? <PlaybookMediaView hero captures={captures} media={section.media} /> : undefined}
      mediaInset={inset}
      note={withWhatsAppReply(section.note, [...section.actions, section.aside])}
      proof={section.proof?.map((line) => ({text: line.text, footnote: footnoteMark(page, line.footnote)}))}
      title={section.title}
    />
  );
};

const TilesBinding: Binding<"tiles"> = ({section, context}) => {
  const titleId = `${section.id}-title`;
  return (
    <CatchSurface aria-labelledby={titleId} as="section" block="band" color={catchBandColor(section.ground)} id={section.id}>
      <CatchStack gap={24}>
        <CatchBandHeader align={section.align} ground={section.ground} kicker={section.kicker} lead={section.lead}
          level={section.pageTitle ? 1 : 2} title={section.title} titleId={titleId} />
        {/* A page that opens on four tiles across keeps them two in a row on a phone, so its button stays near the first screen. */}
        <TileGrid columns={section.columns} compactColumns={section.pageTitle && section.columns === 4 ? 2 : undefined}>
          {section.items.map((item) => (
            <CatchFeatureTile body={item.body} figure={item.figure} figureNote={item.figureNote} fix={item.fix} ground={item.ground}
              key={item.title} kicker={item.kicker} level={section.pageTitle ? 2 : 3} link={item.link ? {href: context.controller.href(item.link.to), label: item.link.label && context.controller.label({label: item.link.label, to: item.link.to})} : undefined}
              list={item.list} then={item.then} title={item.title} />
          ))}
        </TileGrid>
        <ActionRow actions={context.controller.actions(section.actions, section.id)} whatsapp={opensWhatsApp(section.actions)} />
        {section.foot ? <CatchText tone="secondary" variant="body-meta">{section.foot}</CatchText> : null}
      </CatchStack>
    </CatchSurface>
  );
};

/** A split's second column when it holds a form: the form, behind a switch when the band names a second way to do the same thing. */
function splitForm(section: PlaybookSectionOf<"split">, leadForm: NonNullable<PlaybookSectionOf<"split">["leadForm"]>, context: PlaybookSectionContext): ReactNode {
  const form = context.controller.leadForm(leadForm, section.id, "split", section.pageTitle ? 2 : undefined) ?? undefined;
  return section.alternative ? <LeadAlternative alternative={section.alternative} form={form} /> : form;
}

const SplitBinding: Binding<"split"> = ({section, context}) => (
  <CatchSplitSection
    actions={context.controller.actions(section.actions, section.id)}
    cards={section.cards}
    body={withWhatsAppReply(section.body, section.actions)}
    ground={section.ground}
    groups={section.groups?.map((group) => ({
      title: group.title,
      marker: group.label,
      list: group.list,
      // One link per group until CatchSplitSectionGroup takes more (playbookBindings: splitGroupLinks).
      // Without words of its own, the group's title is the link.
      link: group.links?.[0] ? {href: context.controller.href(group.links[0].to), label: group.links[0].label} : undefined,
    }))}
    id={section.id}
    kicker={section.kicker}
    lead={section.lead}
    level={section.pageTitle ? 1 : 2}
    media={section.leadForm ? splitForm(section, section.leadForm, context) : media(section, context.captures)}
    // A tool's own page: on a phone its form comes before the details.
    mediaAfterLead={section.pageTitle && section.leadForm?.requestKind === "tool"}
    metric={section.callout ? {value: section.callout.figure, label: section.callout.text, href: section.callout.call && `tel:${section.callout.call}`} : undefined}
    steps={section.steps?.map((step) => ({marker: step.label, title: step.title, body: step.body}))}
    ticks={section.ticks}
    title={section.title}
  />
);

const TimelineBinding: Binding<"timeline"> = ({section, context}) => (
  <CatchSplitSection
    ground={section.ground}
    id={section.id}
    kicker={section.kicker}
    lead={section.lead}
    media={media(section, context.captures)}
    steps={section.steps.map((step) => ({marker: step.time, title: step.title, body: step.body}))}
    title={section.title}
  />
);

const ChecklistBinding: Binding<"checklist"> = ({section, context}) => (
  <CatchSplitSection
    // Beside a long list the headline starts level with the first point.
    align={section.items.length >= 6 ? "start" : undefined}
    actions={context.controller.actions(section.actions, section.id)}
    checks={section.items}
    ground={section.ground}
    id={section.id}
    kicker={section.kicker}
    lead={section.lead}
    title={section.title}
  />
);

/** "Something else? Ask us on WhatsApp": where a host asks what the page's questions leave out, with the page's topic typed. */
function AskElsewhere({pageId, sectionId}: {pageId: string; sectionId: string}) {
  const href = useHostQuestionHref();
  return (
    <CatchStack align="center" direction="row" gap={8} wrap>
      <CatchText variant="body">{whatsappChatCopy.elsewhere}</CatchText>
      <CatchButton href={href} label={whatsappChatCopy.ask} newTab
        onPressed={() => trackSiteCtaClick(playbookCtaLabel(pageId, sectionId, whatsappChatCopy.ask), href)} size="sm" trailingIcon="forward" variant="quiet" />
    </CatchStack>
  );
}

/** The questions band's foot: the page's own action, or on a host page's last questions a person to ask. */
function faqFooter(section: PlaybookSectionOf<"faq">, context: PlaybookSectionContext): ReactNode {
  if (section.action) return <ActionRow actions={[context.controller.action(section.action, section.id)]} whatsapp={opensWhatsApp([section.action])} />;
  const last = context.page.sections.filter((other) => other.type === "faq").at(-1);
  return context.page.header.variant === "host" && last === section ? <AskElsewhere pageId={context.page.id} sectionId={section.id} /> : undefined;
}

const FaqBinding: Binding<"faq"> = ({section, context}) => (
  <CatchFaqSection
    footer={faqFooter(section, context)}
    ground={section.ground}
    id={section.id}
    items={section.items.map((item, index) => ({id: `${section.id}-${index + 1}`, question: item.question, answer: item.answer}))}
    kicker={section.kicker}
    title={section.title}
  />
);

/** The closing band's capture: the lead form while its slot is filled, and the WhatsApp reply line beside a WhatsApp action. */
function CtaCapture({form, whatsapp}: {form: ReactNode; whatsapp: boolean}) {
  if (!form && !whatsapp) return null;
  return <CatchStack gap={8}>{form}{whatsapp ? <WhatsAppReply /> : null}</CatchStack>;
}

const CtaBinding: Binding<"cta"> = ({section, context}) => {
  // The guest app's badges or Catch Host's, as the page names; none when it names neither.
  const badges = useStoreBadges(`playbook_${context.page.id}_${section.id}`, section.storeBadges ?? "guest");
  return (
    <CatchCtaSection
      actions={context.controller.actions(section.actions, section.id)}
      capture={<CtaCapture form={context.controller.leadForm(section.leadForm, section.id, "cta")} whatsapp={opensWhatsApp(section.actions)} />}
      form={section.card ? (
        <CatchFeatureTile body={section.card.body} ground="white" link={{href: context.controller.href(section.card.link.to), label: section.card.link.label}}
          title={section.card.title} />
      ) : undefined}
      ground={section.ground}
      id={section.id}
      kicker={section.kicker}
      lead={section.lead}
      flush={section.media?.kind === "capture"}
      media={section.media ? <PlaybookMediaView bleed captures={context.captures} media={section.media} /> : undefined}
      stores={section.storeBadges ? badges : undefined}
      // Wide pages offer the app as the QR code that opens this band on the phone, as every app band does.
      storesWide={section.storeBadges ? (
        <AppDownloadQr app={section.storeBadges} value={`${brand.web.origin}${context.controller.href({route: context.page.route, anchor: section.id})}`} />
      ) : undefined}
      title={section.title}
    />
  );
};

const ScreenBinding: Binding<"screen"> = ({section, context}) => {
  const titleId = `${section.id}-title`;
  return (
    <CatchSurface aria-labelledby={section.title ? titleId : undefined} as="section" block="band" color={catchBandColor(section.ground)} id={section.id}>
      <CatchStack gap={24}>
        {section.title ? (
          <CatchBandHeader ground={section.ground} kicker={section.kicker} lead={section.lead} title={section.title} titleId={titleId} />
        ) : null}
        <PlaybookMediaView captures={context.captures} media={section.media} />
        {section.caption ? <CatchText tone="secondary" variant="body-meta">{section.caption}</CatchText> : null}
      </CatchStack>
    </CatchSurface>
  );
};

const PricingBinding: Binding<"pricing"> = ({section, context}) => (
  <CatchPricingSection
    actions={context.controller.actions(section.actions, section.id)}
    calculator={section.calculator ? <CustomSlot component={section.calculator} context={context} section={section} /> : undefined}
    cap={section.cap}
    examples={section.examples}
    ground={section.ground}
    id={section.id}
    kicker={section.kicker}
    rate={section.price}
    title={section.title}
    trial={section.trial}
  />
);

const StoryBinding: Binding<"story"> = ({section, context}) => (
  <CatchStorySection
    avatar={{initials: section.initials, ground: section.avatarGround}}
    ground={section.ground}
    id={section.id}
    kicker={section.kicker}
    link={section.link ? context.controller.link(section.link) : undefined}
    media={section.media ? <PlaybookMediaView captures={context.captures} media={section.media} /> : undefined}
    meta={section.meta}
    metrics={section.metrics?.map((metric) => ({
      label: metric.label,
      value: metric.value,
      source: metric.source,
      footnote: footnoteMark(context.page, metric.footnote),
    }))}
    quote={section.quote}
    title={section.name}
  />
);

const TabsBinding: Binding<"tabs"> = ({section, context}) => (
  <CatchTabSection
    align={section.align}
    ground={section.ground}
    id={section.id}
    items={section.items.map((item, index) => ({
      id: `${section.id}-${index + 1}`,
      label: item.label,
      accent: item.accent,
      time: item.time,
      title: item.title,
      subtitle: item.subtitle,
      body: item.body,
      list: item.list,
      tips: item.tips,
      media: item.media ? <PlaybookMediaView captures={context.captures} media={item.media} /> : undefined,
    }))}
    kicker={section.kicker}
    layout={section.layout}
    lead={section.lead}
    defaultSelected={section.defaultItem === undefined ? undefined : `${section.id}-${section.defaultItem + 1}`}
    tabsLabel={playbookCopy.tabsLabel}
    title={section.title}
  />
);

const TableBinding: Binding<"table"> = ({section}) => (
  <CatchComparisonTable
    checked={section.checked}
    columns={section.columns}
    ground={section.ground}
    highlightColumn={section.highlightColumn}
    id={section.id}
    kicker={section.kicker}
    lead={section.lead}
    rowHeader={section.rowHeader}
    rows={section.rows.map((row) => ({
      label: row.label,
      cells: row.cells.map((cell) => cell.status ? {text: cell.text ?? "", status: cell.status} : cell.text ?? ""),
    }))}
    source={section.source}
    title={section.title}
  />
);

const ArticleBinding: Binding<"article"> = ({section, context}) => (
  <CatchArticleBody
    aside={section.aside ? (
      <CatchGroundCard as="aside" ground={section.aside.ground}>
        <CatchStack gap={12}>
          <CatchText as={section.pageTitle ? "h2" : "h3"} variant="title-bar">{section.aside.title}</CatchText>
          <CatchText as="p" variant="body">{section.aside.body}</CatchText>
          <ActionRow actions={context.controller.actions(section.aside.actions, section.id)} whatsapp={opensWhatsApp(section.aside.actions)} />
        </CatchStack>
      </CatchGroundCard>
    ) : undefined}
    id={section.id}
    kicker={section.kicker}
    lead={section.lead}
    level={section.pageTitle ? 1 : 2}
    meta={section.meta}
    sections={section.sections.map((part, index) => ({
      id: `${section.id}-${index + 1}`,
      title: part.heading,
      stage: part.stage,
      paragraphs: part.paragraphs,
      list: part.list,
      tip: part.tip ? {label: playbookCopy.articleTipLabel, text: part.tip} : undefined,
    }))}
    title={section.title}
    tocLabel={playbookCopy.articleTocLabel}
  />
);

/**
 * The market's cities as the cities page draws them, in catalog order: an
 * open city links its page, a city not open yet the homepage's launch
 * notice. A paused city is left out, as it is from the city picker.
 */
function playbookCityCards(): CatchCardGridCity[] {
  return websiteCities.filter((city) => city.status !== "paused").map((city) => {
    const live = city.status === "live";
    return {
      id: city.slug,
      title: city.label,
      live,
      status: live ? citiesPageCopy.open : citiesPageCopy.soon,
      action: live ?
        {href: `/${encodeURIComponent(city.slug)}/`, label: citiesPageCopy.seeWhatsOn} :
        {href: `/?${new URLSearchParams({city: city.slug})}#whats-on`, label: citiesPageCopy.getNotified},
    };
  });
}

/**
 * A cards band through CatchCardGrid. Its bound sources are the market's
 * cities and the published host stories; a page naming any other source, or
 * a stories band with no story published, is held back (./playbookBindings).
 */
const CardsBinding: Binding<"cards"> = ({section, context}) => (
  <CatchCardGrid
    actions={context.controller.actions(section.actions, section.id)}
    columns={section.columns === 4 ? 4 : 3}
    // Every city of the market is a long list of small cards: two in a row on a phone.
    compactColumns={section.source.kind === "cities" ? 2 : 1}
    empty={section.empty ? {title: section.empty.title, message: section.empty.body} : undefined}
    ground={section.ground}
    id={section.id}
    kicker={section.kicker}
    lead={section.lead}
    level={section.pageTitle ? 1 : 2}
    title={section.title}
    {...(section.source.kind === "stories" ?
      {kind: "story" as const, items: hostStoryCards(publishedHostStories, playbookCopy.storyFigure)} :
      {kind: "city" as const, items: playbookCityCards()})}
  />
);

/**
 * The closed custom registry (calculators, comparisons and the rest), whose
 * code loads only on a page with a custom section. The page is checked for a
 * missing component before it renders.
 */
const CustomPart = dynamic(() => import("./custom/customSections").then(({playbookCustomSections}) =>
  function CustomPart({component, ...props}: PlaybookCustomSectionProps & {component: string}) {
    const Component = (playbookCustomSections as Partial<Record<string, ComponentType<PlaybookCustomSectionProps>>>)[component];
    if (!Component) throw new Error(`Playbook custom section ${component} has no component yet.`);
    return <Component {...props} />;
  }));

function CustomSlot({component, section, context}: {component: string; section: PlaybookCustomSectionProps["section"]; context: PlaybookSectionContext}) {
  const labels = Object.fromEntries((section.type === "custom" ? section.labels ?? [] : []).map((label) => [label.key, label.text]));
  return <CustomPart captures={context.captures} component={component} controller={context.controller} labels={labels} section={section} />;
}

/** A custom section through the closed registry. */
const CustomBinding: Binding<"custom"> = ({section, context}) => <CustomSlot component={section.component} context={context} section={section} />;

/**
 * Section type → the @catch/web-ui component that draws it. Types listed in
 * pendingPlaybookSectionTypes (./playbookBindings) have no component yet;
 * this map must bind every other type, and only those.
 */
export const playbookSectionBindings: {readonly [T in BoundPlaybookSectionType]: Binding<T>} = {
  hero: HeroBinding,
  tiles: TilesBinding,
  split: SplitBinding,
  timeline: TimelineBinding,
  checklist: ChecklistBinding,
  faq: FaqBinding,
  cta: CtaBinding,
  screen: ScreenBinding,
  pricing: PricingBinding,
  story: StoryBinding,
  tabs: TabsBinding,
  table: TableBinding,
  article: ArticleBinding,
  custom: CustomBinding,
  cards: CardsBinding,
};

/** One section through its binding. The page is checked for pending bindings before it renders. */
export function playbookSectionNode(section: PlaybookPageDocument["sections"][number], context: PlaybookSectionContext): ReactNode {
  const Binding = (playbookSectionBindings as Partial<Record<string, Binding<BoundPlaybookSectionType>>>)[section.type];
  if (!Binding) throw new Error(`Playbook section type ${section.type} has no component yet.`);
  return <Binding context={context} key={section.id} section={section as never} />;
}
