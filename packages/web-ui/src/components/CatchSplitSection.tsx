"use client";

import {useId, type HTMLAttributes, type ReactNode} from "react";
import {catchBandActions, catchBandColor, catchBandKickerAccent, type CatchBandAction} from "./catchBandParts";
import type {CatchTextTone} from "./catchCoreVocabulary";
import {CatchBandHeader, type CatchKickerAccent} from "./CatchBandHeader";
import {CatchButton} from "./CatchButton";
import {CatchIcon} from "./CatchIcon";
import {CatchMarker} from "./CatchMarker";
import {CatchStack} from "./CatchStack";
import {CatchStepCards} from "./CatchStepCards";
import {CatchStepList, type CatchStepRowData} from "./CatchStepList";
import {CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";
import type {Ground} from "./palette";
import styles from "./CatchSplitSection.module.css";

/** How the two columns line up: start (the kit's top) or center. */
export type CatchSplitSectionAlign = "start" | "center";

/** A titled group of lines, with an optional marker such as "01" and a link. */
export interface CatchSplitSectionGroup {
  title: string;
  marker?: string;
  list: readonly string[];
  /**
   * Where the group leads. Without `label` the title itself is the link, with
   * an arrow; give a label only when it says something the title doesn't.
   */
  link?: {href: string; label?: string};
}

/** One item of a checklist: a title and a line under it. */
export interface CatchSplitSectionCheck {
  title: string;
  body?: string;
}

/** A white card of the second column: a title over its lines, such as rules quoted from the terms. */
export interface CatchSplitSectionCard {
  title: string;
  list: readonly string[];
}

/** A figure with what it means (the kit's sos), drawn large in a tinted box, in coral on the ink ground. */
export interface CatchSplitSectionMetric {
  value: string;
  /** Makes the figure a link, such as `tel:112`. */
  href?: string;
  label: string;
  note?: string;
}

export interface CatchSplitSectionProps extends Omit<HTMLAttributes<HTMLElement>, "children" | "className" | "color" | "style" | "title"> {
  /** The headline. Resolved copy; the caller localizes it. */
  title: string;
  /** Defaults to 2. */
  level?: 1 | 2;
  kicker?: string;
  kickerTone?: CatchTextTone;
  /** The kicker's accent on white, paper and ink; defaults to the kit's (indigo, coral on ink). A color ground takes its secondary ink. */
  kickerAccent?: CatchKickerAccent;
  lead?: string;
  /** Ticked lines under the lead. */
  ticks?: readonly string[];
  /**
   * Numbered steps, drawn as the canvas's step cards (.pg .steps): a display
   * number beside the title and body on a translucent card. Steps with
   * markers, such as times, are a timeline and draw as a CatchStepList. They
   * take the second column when there is no media, and sit under the copy
   * beside the media otherwise.
   */
  steps?: readonly CatchStepRowData[];
  /** A checklist of ticked tiles; placed like the steps. */
  checks?: readonly CatchSplitSectionCheck[];
  /** Titled groups of lines under the lead. */
  groups?: readonly CatchSplitSectionGroup[];
  /** White cards in the second column when there is no media, steps or checks. */
  cards?: readonly CatchSplitSectionCard[];
  /** A figure with what it means, under the groups. */
  metric?: CatchSplitSectionMetric;
  /** A closing paragraph. */
  body?: string;
  actions?: readonly CatchBandAction[];
  /** The second column, usually a CatchScreenPreview. */
  media?: ReactNode;
  /** The media runs to the band's bottom edge (the kit's flush). Needs media. */
  flush?: boolean;
  /**
   * Below 840px the media comes straight after the lead, before the ticks and
   * the rest of the copy: for a page whose form is what people come for. Keep
   * actions out of the copy then, so focus still follows what is seen.
   */
  mediaAfterLead?: boolean;
  /** Defaults to center; a flush band always lines its columns up at the end. */
  align?: CatchSplitSectionAlign;
  /** The band's Website v2 ground; text takes its inks, and ink the dark theme. Defaults to the plain band. */
  ground?: Ground;
}

/**
 * A two-column website band (the playbook kit's split, timeline and
 * checklist): a CatchBandHeader, ticked lines, groups, a metric, a closing
 * paragraph and D20 actions beside a media slot, or beside numbered steps or
 * a checklist or white cards when there is no media. A timeline is steps with time markers
 * beside flush media on the ink ground; a checklist is checks on the paper
 * ground. The columns stack below 840px in source order. The band is a
 * section named by its headline; give it an id to make it an anchor.
 */
export function CatchSplitSection({
  title,
  level = 2,
  kicker,
  kickerTone,
  kickerAccent,
  lead,
  ticks,
  steps,
  checks,
  groups,
  cards,
  metric,
  body,
  actions,
  media,
  flush = false,
  mediaAfterLead = false,
  align = "center",
  ground,
  ...rest
}: CatchSplitSectionProps) {
  const titleId = `${useId()}-title`;
  const tickLines = ticks?.filter((line) => line.trim() !== "") ?? [];
  const hasSteps = steps != null && steps.length > 0;
  const hasChecks = checks != null && checks.length > 0;
  const timeline = hasSteps && steps.some((step) => step.marker != null);
  const stepList = !hasSteps ? null : timeline ? <CatchStepList steps={steps} /> : (
    <CatchStepCards headingLevel={level === 1 ? 2 : 3} on={ground === "ink" ? "night" : ground == null || ground === "white" || ground === "paper" ? "day" : "colour"} steps={steps} />
  );
  // A tile never takes its band's own color: paper on a white or plain band, white on every other.
  const checkGround = ground == null || ground === "white" ? "paper" : "white";
  const checkList = hasChecks ? (
    <ul className={styles.checks}>
      {checks.map((check, index) => (
        <li className={styles.check} data-catch-theme="light" data-ground={checkGround} key={`${index}:${check.title}`}>
          <CatchMarker kind="check" size={12} tone="success" />
          <span className={styles.checkCopy}>
            <CatchText variant="title-row">{check.title}</CatchText>
            {check.body ? <CatchText tone="secondary" variant="body-small">{check.body}</CatchText> : null}
          </span>
        </li>
      ))}
    </ul>
  ) : null;
  const cardList = cards && cards.length > 0 ? (
    <CatchStack gap={16}>
      {cards.map((card, index) => (
        <div className={styles.card} data-catch-theme="light" data-ground="white" key={`${index}:${card.title}`}>
          <CatchText as={level === 1 ? "h2" : "h3"} variant="title-bar">{card.title}</CatchText>
          <ul className={styles.cardLines}>
            {card.list.map((line, position) => (
              <li key={`${position}:${line}`}><CatchText variant="body">{line}</CatchText></li>
            ))}
          </ul>
        </div>
      ))}
    </CatchStack>
  ) : null;
  const end = media ?? (stepList || checkList ? <CatchStack gap={24}>{stepList}{checkList}</CatchStack> : cardList);
  const isFlush = flush && media != null;
  const copy = (
    <CatchStack className={styles.copy} gap={24}>
      <CatchBandHeader kicker={kicker} kickerAccent={catchBandKickerAccent(kickerAccent, ground, "indigo")} kickerTone={kickerTone} lead={lead} level={level} size="section" title={title} titleId={titleId} />
      {tickLines.length > 0 ? (
        <ul className={styles.ticks}>
          {tickLines.map((line, index) => (
            <li className={styles.tick} key={`${index}:${line}`}>
              <CatchMarker kind="check" />
              <CatchText variant="body">{line}</CatchText>
            </li>
          ))}
        </ul>
      ) : null}
      {groups && groups.length > 0 ? (
        <CatchStack gap={24}>
          {groups.map((group, index) => (
            <div className={styles.group} key={`${index}:${group.title}`}>
              <CatchText as={level === 1 ? "h2" : "h3"} className={styles.groupTitle} variant="title-bar">
                {group.marker ? <span className={styles.marker}>{group.marker}</span> : null}
                {group.link && !group.link.label ? (
                  <a className={styles.titleLink} href={group.link.href}>
                    {group.title}<span aria-hidden="true" className={styles.titleArrow}><CatchIcon name="forward" size={18} /></span>
                  </a>
                ) : group.title}
              </CatchText>
              <ul className={styles.lines}>
                {group.list.map((line, position) => (
                  <li key={`${position}:${line}`}><CatchText tone="secondary" variant="body">{line}</CatchText></li>
                ))}
              </ul>
              {group.link?.label ? <span className={styles.link}><CatchButton href={group.link.href} label={group.link.label} recipe="text" tone="neutral" /></span> : null}
            </div>
          ))}
        </CatchStack>
      ) : null}
      {metric ? (
        <div className={styles.metric} data-on={ground === "ink" ? "night" : undefined}>
          <CatchText className={styles.metricValue} numeric variant="display-lg">
            {metric.href ? <a className={styles.metricLink} href={metric.href}>{metric.value}</a> : metric.value}
          </CatchText>
          <span className={styles.metricCopy}>
            <CatchText variant="body">{metric.label}</CatchText>
            {metric.note ? <CatchText tone="secondary" variant="body-meta">{metric.note}</CatchText> : null}
          </span>
        </div>
      ) : null}
      {media != null ? stepList : null}
      {media != null ? checkList : null}
      {body ? <CatchText as="p" tone="secondary" variant="body">{body}</CatchText> : null}
      {catchBandActions(actions)}
    </CatchStack>
  );
  return (
    <CatchSurface
      {...rest}
      aria-labelledby={titleId}
      as="section"
      block="band"
      color={catchBandColor(ground)}
      data-flush={isFlush ? "" : undefined}
      padding={isFlush ? "none" : undefined}
    >
      {end != null ? (
        <CatchStack
          align={isFlush ? "end" : align}
          className={isFlush ? styles.flush : mediaAfterLead && media != null ? styles.mediaAfterLead : undefined}
          collapseBelow="expanded"
          direction="row"
          equal
          gap={64}
        >
          <div className={styles.text}>{copy}</div>
          <div className={styles.end}>{end}</div>
        </CatchStack>
      ) : copy}
    </CatchSurface>
  );
}
