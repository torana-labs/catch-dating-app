"use client";

import {useId, useState, type HTMLAttributes, type ReactNode} from "react";
import {catchBandActions, catchBandColor, catchBandKickerAccent, type CatchBandAction, type CatchBandLink} from "./catchBandParts";
import type {CatchTextTone} from "./catchCoreVocabulary";
import {CatchBadge} from "./CatchBadge";
import {CatchBandHeader, type CatchKickerAccent} from "./CatchBandHeader";
import {CatchButton} from "./CatchButton";
import {CatchIcon} from "./CatchIcon";
import type {CatchIconName} from "../icons/catchIconRoles";
import {CatchEmptyState} from "./CatchEmptyState";
import {CatchHeroImage} from "./CatchHeroImage";
import {CatchLinkedText} from "./CatchLinkedText";
import {CatchOrganizerCard, type CatchOrganizerCardProps} from "./CatchOrganizerCard";
import {CatchPlanCard, type CatchPlanCardProps} from "./CatchPlanCard";
import {CatchReviewItem, type CatchReviewItemProps} from "./CatchReviewItem";
import {CatchStack} from "./CatchStack";
import {CatchStoryCard, type CatchStoryCardProps} from "./CatchStoryCard";
import {CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";
import type {CatchActivityKind} from "./activityArtwork";
import {EventBackdropImage} from "./EventBackdropImage";
import {formatActivityKinds, type Format, type Ground} from "./palette";
import {useCatchPicture} from "./catchPictureContext";
import styles from "./CatchCardGrid.module.css";

/** The card each item draws: plan, organizer, city, review, story, person, entry tile or format card. */
export type CatchCardGridKind = "plan" | "org" | "city" | "review" | "story" | "person" | "entry" | "format";

/**
 * Columns on a page at least 840px wide; one column below, except entry
 * tiles (two on phones, three between) and a rail (a sideways scroller).
 */
export type CatchCardGridColumns = 3 | 4 | 5 | 6;

/** grid: rows of cards. rail: one row that scrolls sideways below 840px, each card about four fifths of the band (the canvas's .rail). */
export type CatchCardGridLayout = "grid" | "rail";

/** Every item carries a stable id, its React key. */
type Keyed<T> = T & {id: string};

/** A city: its status tag, name and line, and an action. Live cities take the white ground and a success tag. */
export interface CatchCardGridCity {
  id: string;
  title: string;
  /** The tag, such as "Open" or "Launching soon". */
  status: string;
  live?: boolean;
  body?: string;
  /** Drawn as a small D20 button: primary on a live city, secondary otherwise, unless named. */
  action?: CatchBandAction;
}

/** A person: a square photo (or the no-photo fill), the name, a role and a line. */
export interface CatchCardGridPerson {
  id: string;
  name: string;
  role?: string;
  line?: string;
  image?: string;
  imageAlt?: string;
}

/**
 * An entry tile (the homepage's "Whoever you are" tiles): a link on a color
 * or ink ground with an icon, a title at its foot and one line.
 */
export interface CatchCardGridEntry {
  id: string;
  title: string;
  body: string;
  href: string;
  ground: Ground;
  icon: CatchIconName;
}

/**
 * A format card (the homepage's "Start with what you feel like doing"): a
 * color mat holding a real plan's photo, or the format's activity artwork
 * without one, then a title, a line and a link label. The whole card is a link.
 */
export interface CatchCardGridFormat {
  id: string;
  title: string;
  body: string;
  /** The link label under the line, such as "Run clubs in Mumbai". */
  more: string;
  href: string;
  /** The mat's color. */
  ground: Ground;
  /** The activity artwork's format, drawn when there is no photo. */
  format: Format;
  photoUrl?: string | null;
}

/** A chip link under the cards, with its color dot (the canvas's .chip2). */
export interface CatchCardGridChip {
  label: string;
  href: string;
  /** The dot's color; a chip without one is the label alone. */
  dot?: Ground;
}

/** A titled row of chip links after the chips, such as the host landing's "By organization". */
export interface CatchCardGridChipGroup {
  title: string;
  chips: readonly CatchCardGridChip[];
}

/** What an empty grid shows instead of cards. */
export interface CatchCardGridEmpty {
  title: string;
  message?: string;
  /** Buttons, such as one that clears the filters. */
  actions?: ReactNode;
}

/** The kind and its items, typed together: each kind takes its own card's data. */
export type CatchCardGridItems =
  | {kind: "plan"; items: readonly Keyed<CatchPlanCardProps>[]}
  | {kind: "org"; items: readonly Keyed<CatchOrganizerCardProps>[]}
  | {kind: "review"; items: readonly Keyed<CatchReviewItemProps>[]}
  | {kind: "story"; items: readonly Keyed<CatchStoryCardProps>[]}
  | {kind: "city"; items: readonly CatchCardGridCity[]}
  | {kind: "person"; items: readonly CatchCardGridPerson[]}
  | {kind: "entry"; items: readonly CatchCardGridEntry[]}
  | {kind: "format"; items: readonly CatchCardGridFormat[]};

interface CatchCardGridBaseProps extends Omit<HTMLAttributes<HTMLElement>, "children" | "className" | "color" | "style" | "title"> {
  /** The headline. Without one, give the band a label. Resolved copy. */
  title?: string;
  /** The band's accessible name when it has no headline. */
  label?: string;
  /** Defaults to 2; 1 when the grid opens its page, as a directory does. */
  level?: 1 | 2;
  kicker?: string;
  kickerTone?: CatchTextTone;
  /** The kicker's accent on white, paper and ink; defaults to the kit's (pink, coral on ink). A color ground takes its secondary ink. */
  kickerAccent?: CatchKickerAccent;
  lead?: string;
  /** Defaults to start. */
  align?: "start" | "center";
  /** The filter controls between the header and the cards; the page owns their state and passes the filtered items. */
  filters?: ReactNode;
  /** A last cell after the cards, such as the mint tile for an organizer who isn't listed yet. */
  last?: ReactNode;
  /** Shown in place of the cards when there are no items. */
  empty?: CatchCardGridEmpty;
  /** D20 buttons under the cards. */
  actions?: readonly CatchBandAction[];
  /**
   * The link to everything the cards stand for, such as "See all 14 plans in
   * Mumbai", under the cards where a reader finishes scanning; never beside
   * the heading (21 Nov 2026).
   */
  moreLink?: CatchBandLink;
  /** Chip links under the cards, such as more formats. */
  chips?: readonly CatchCardGridChip[];
  /** Titled rows of chip links after the chips, each list named by its title. */
  chipGroups?: readonly CatchCardGridChipGroup[];
  /** A row under the cards and chips, before the actions, such as a thin week's notify bar. The page owns its state. */
  footer?: ReactNode;
  /** Defaults to 3. */
  columns?: CatchCardGridColumns;
  /**
   * How few columns a grid steps down to: 2 is for small cards, such as a
   * long list of cities, at least 9rem each. Defaults to 1. Entry tiles and
   * rails keep their own steps.
   */
  compactColumns?: 1 | 2;
  /** Defaults to grid. */
  layout?: CatchCardGridLayout;
  /** The band's Website v2 ground; text takes its inks, and ink the dark theme. Defaults to the plain band. */
  ground?: Ground;
}

export type CatchCardGridProps = CatchCardGridBaseProps & CatchCardGridItems;

function CityCard({city, heading}: {city: CatchCardGridCity; heading: "h2" | "h3"}) {
  const ground = city.live ? "white" : "paper";
  return (
    <div className={styles.city} data-catch-theme="light" data-ground={ground}>
      <CatchBadge label={city.status} size="sm" tone={city.live ? "success" : "warning"} />
      <CatchText as={heading} variant="title-bar">{city.title}</CatchText>
      {city.body ? <CatchText as="p" tone="secondary" variant="body-small">{city.body}</CatchText> : null}
      {city.action ? (
        <span className={styles.action}>
          <CatchButton
            href={city.action.href}
            label={city.action.label}
            newTab={city.action.newTab}
            onPressed={city.action.onPressed}
            size="sm"
            variant={city.action.variant ?? (city.live ? "primary" : "secondary")}
          />
        </span>
      ) : null}
    </div>
  );
}

function PersonCard({person, heading}: {person: CatchCardGridPerson; heading: "h2" | "h3"}) {
  return (
    <div className={styles.person} data-catch-theme="light">
      <span className={styles.portrait}><CatchHeroImage imageUrl={person.image} semanticLabel={person.imageAlt} showScrim={false} /></span>
      <span className={styles.personCopy}>
        <CatchText as={heading} variant="title-bar">{person.name}</CatchText>
        {person.role ? <CatchText as="p" tone="secondary" variant="body-small">{person.role}</CatchText> : null}
        {person.line ? <CatchText as="p" tone="secondary" variant="body-small">{person.line}</CatchText> : null}
      </span>
    </div>
  );
}

function EntryCard({entry, heading}: {entry: CatchCardGridEntry; heading: "h2" | "h3"}) {
  return (
    <a className={styles.entry} data-catch-theme={entry.ground === "ink" ? "dark" : "light"} data-ground={entry.ground} href={entry.href}>
      <CatchIcon className={styles.entryIcon} name={entry.icon} size={24} />
      <CatchText as={heading} className={styles.cardTitle} variant="title-bar">{entry.title}</CatchText>
      <CatchText as="p" className={styles.entryBody} variant="body-meta">{entry.body}</CatchText>
    </a>
  );
}

function FormatCard({card, heading}: {card: CatchCardGridFormat; heading: "h2" | "h3"}) {
  const picture = useCatchPicture();
  const photo = card.photoUrl?.trim();
  const [failedUrl, setFailedUrl] = useState<string | null>(null);
  return (
    <a className={styles.format} href={card.href}>
      <span className={styles.mat} data-ground={card.ground}>
        <span className={styles.matInner}>
          {photo && failedUrl !== photo ? <img alt="" decoding="async" loading="lazy" onError={() => setFailedUrl(photo)}
            {...picture(photo, "(width < 600px) 70vw, 25vw")} src={photo} /> : (
            <EventBackdropImage activityKind={formatActivityKinds[card.format][0] as CatchActivityKind} mirrored />
          )}
        </span>
      </span>
      <CatchText as={heading} className={`${styles.cardTitle} ${styles.formatTitle}`} variant="title-bar">{card.title}</CatchText>
      <CatchText as="p" className={styles.formatBody} tone="secondary" variant="body-small">{card.body}</CatchText>
      <CatchText as="span" className={styles.more} variant="body-meta">{card.more}</CatchText>
    </a>
  );
}

function cards(props: CatchCardGridItems, heading: "h2" | "h3"): {id: string; node: ReactNode}[] {
  switch (props.kind) {
    case "plan":
      return props.items.map(({id, ...item}) => ({id, node: <CatchPlanCard {...item} />}));
    case "org":
      return props.items.map(({id, ...item}) => ({id, node: <CatchOrganizerCard {...(item as CatchOrganizerCardProps)} />}));
    case "review":
      return props.items.map(({id, ...item}) => ({id, node: <CatchReviewItem variant="card" {...item} />}));
    case "story":
      return props.items.map(({id, ...item}) => ({id, node: <CatchStoryCard level={heading === "h2" ? 2 : 3} {...item} />}));
    case "city":
      return props.items.map((city) => ({id: city.id, node: <CityCard city={city} heading={heading} />}));
    case "person":
      return props.items.map((person) => ({id: person.id, node: <PersonCard heading={heading} person={person} />}));
    case "entry":
      return props.items.map((entry) => ({id: entry.id, node: <EntryCard entry={entry} heading={heading} />}));
    case "format":
      return props.items.map((card) => ({id: card.id, node: <FormatCard card={card} heading={heading} />}));
  }
}

/**
 * A band of cards (the playbook kit's card grid): an optional
 * CatchBandHeader, a filters slot, a row of links, then plan, organizer,
 * city, review, story or person cards, up to `columns` across and as many
 * as fit on a narrower page (each card keeps its kind's minimum width), an empty state when there are none, an optional
 * footer row the page fills (such as a notify bar), and D20 actions.
 * Entry tiles and format cards are the homepage's (six tiles across, then
 * three, then two as the grid narrows; five format cards in a rail), with chip links under them, and a
 * header can carry one button across from it.
 * Plans, organizers, reviews and stories draw through their library cards
 * (CatchPlanCard, CatchOrganizerCard, CatchReviewItem, CatchStoryCard).
 * It is presentational: the page fetches and filters, and passes the items.
 * The band is a section named by its headline, or by its label without one.
 */
export function CatchCardGrid(props: CatchCardGridProps) {
  const {
    title, label, level = 2, kicker, kickerTone, kickerAccent, lead, align = "start", filters, last, empty, actions, moreLink, chips, chipGroups, footer,
    columns = 3, compactColumns = 1, layout = "grid", ground, kind, items, ...rest
  } = props;
  const titleId = `${useId()}-title`;
  const heading = title ? (level === 1 ? "h2" : "h3") : "h2";
  const list = cards({kind, items} as CatchCardGridItems, heading);
  return (
    <CatchSurface
      {...rest}
      aria-label={title ? undefined : label}
      aria-labelledby={title ? titleId : undefined}
      as="section"
      block="band"
      color={catchBandColor(ground)}
      data-kind={kind}
    >
      {title ? <CatchBandHeader align={align} kicker={kicker} kickerAccent={catchBandKickerAccent(kickerAccent, ground, "pink")} kickerTone={kickerTone} lead={lead} level={level} size={level === 1 ? "hero" : "section"} title={title} titleId={titleId} /> : null}
      {filters != null ? <div className={styles.filters} data-align={align}>{filters}</div> : null}
      {list.length > 0 ? (
        <div className={styles.frame}>
          <ul className={styles.grid} data-columns={columns} data-compact-columns={compactColumns === 2 ? 2 : undefined} data-kind={kind} data-layout={layout}>
            {list.map((card) => <li className={styles.cell} key={card.id}>{card.node}</li>)}
            {last ? <li className={styles.cell}>{last}</li> : null}
          </ul>
        </div>
      ) : empty ? (
        <CatchEmptyState actions={empty.actions} announce="polite" message={empty.message} surface title={empty.title} />
      ) : null}
      {moreLink && list.length > 0 ? <CatchLinkedText parts={[{label: moreLink.label, href: moreLink.href, arrow: true}]} tone="primary" variant="body-small" /> : null}
      {chips && chips.length > 0 ? <ChipList chips={chips} /> : null}
      {chipGroups?.filter((group) => group.chips.length > 0).map((group, index) => (
        <div className={styles.chipGroup} key={group.title}>
          <CatchText as="p" className={styles.chipGroupTitle} id={`${titleId}-chips-${index}`} variant="label-kicker">{group.title}</CatchText>
          <ChipList chips={group.chips} labelledBy={`${titleId}-chips-${index}`} />
        </div>
      ))}
      {footer}
      {catchBandActions(actions)}
    </CatchSurface>
  );
}

/** Chip links in a wrapping row: a colored dot when the chip names one, then its label. */
function ChipList({chips, labelledBy}: {chips: readonly CatchCardGridChip[]; labelledBy?: string}) {
  return (
    <ul aria-labelledby={labelledBy} className={styles.chips}>
      {chips.map((chip) => (
        <li key={chip.href}>
          <a className={styles.chip} href={chip.href}>
            {chip.dot ? <span aria-hidden="true" className={styles.dot} data-ground={chip.dot} /> : null}
            {chip.label}
          </a>
        </li>
      ))}
    </ul>
  );
}
