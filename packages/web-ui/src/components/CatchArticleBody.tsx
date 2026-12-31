"use client";

import {useEffect, useId, useState, type HTMLAttributes, type ReactNode} from "react";
import type {CatchTextTone} from "./catchCoreVocabulary";
import {CatchBandHeader} from "./CatchBandHeader";
import {CatchIcon} from "./CatchIcon";
import {CatchMarker} from "./CatchMarker";
import {CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";
import {useCatchSizeSwitch} from "./catchSizeSwitch";
import styles from "./CatchArticleBody.module.css";

/** A highlighted tip under a section's text: an optional bold label, then the tip. */
export interface CatchArticleBodyTip {
  label?: string;
  text: string;
}

/** A stage of the article that a section opens, such as "On the morning", with an optional line under it. Without a title it is the rule alone, for a section that is a stage of its own. */
export interface CatchArticleBodyStage {
  title?: string;
  lead?: string;
}

/** One section of the article: its anchor id, heading, paragraphs, ticked list and tip. */
export interface CatchArticleBodySection {
  /** Unique on the page; the contents link to it. */
  id: string;
  title: string;
  /** Drawn above the heading, under a rule: this section and those after it belong to the stage. */
  stage?: CatchArticleBodyStage;
  paragraphs?: readonly string[];
  list?: readonly string[];
  tip?: CatchArticleBodyTip;
}

export interface CatchArticleBodyProps extends Omit<HTMLAttributes<HTMLElement>, "children" | "className" | "color" | "style" | "title"> {
  /** The article's headline. Resolved copy; the caller localizes it. */
  title: string;
  /** Defaults to 1: an article is its page's main heading. */
  level?: 1 | 2;
  kicker?: string;
  kickerTone?: CatchTextTone;
  lead?: string;
  /** A line under the lead, such as the reading time. */
  meta?: string;
  sections: readonly CatchArticleBodySection[];
  /** The contents' accessible name and heading, such as "In this guide". Without it there are no contents. */
  tocLabel?: string;
  /** Under the contents in the sticky column, such as a call-to-action card. */
  aside?: ReactNode;
}

/**
 * The section being read: the last one whose top has passed a line a third of
 * the way down the window, so the contents list can mark where the reader is.
 * Before any section reaches that line it is the first.
 */
function useSectionInView(ids: readonly string[]): string | undefined {
  const [current, setCurrent] = useState<string | undefined>(ids[0]);
  const key = ids.join(" ");
  useEffect(() => {
    const list = key ? key.split(" ") : [];
    if (list.length === 0 || typeof window === "undefined") return undefined;
    const update = () => {
      const line = window.innerHeight / 3;
      let found = list[0];
      for (const sectionId of list) {
        const top = document.getElementById(sectionId)?.getBoundingClientRect().top;
        if (top !== undefined && top <= line) found = sectionId;
      }
      setCurrent(found);
    };
    update();
    window.addEventListener("scroll", update, {passive: true});
    window.addEventListener("resize", update);
    return () => {
      window.removeEventListener("scroll", update);
      window.removeEventListener("resize", update);
    };
  }, [key]);
  return current;
}

/**
 * The body of a guide or article page (the playbook kit's article): a
 * CatchBandHeader with a meta line, then sections, each an anchored
 * section named by its heading with paragraphs, a ticked list and a tip;
 * beside a 320px column, sticky on a wide page, holding the contents (links
 * to each section) and an aside slot. Below 840px the contents sit under the
 * headline instead, closed until tapped, and the aside follows the text. Without contents or an aside the text
 * is one centered 760px column. The article is named by its headline.
 */
export function CatchArticleBody({title, level = 1, kicker, kickerTone, lead, meta, sections, tocLabel, aside, ...rest}: CatchArticleBodyProps) {
  const id = useId();
  const titleId = `${id}-title`;
  const heading = level === 1 ? "h2" : "h3";
  const hasSide = Boolean(tocLabel) || aside != null;
  const current = useSectionInView(tocLabel ? sections.map((section) => section.id) : []);
  const bySize = useCatchSizeSwitch();
  const links = (
    <ol className={styles.links}>
      {sections.map((section) => (
        <li key={section.id}>
          <a aria-current={section.id === current ? "location" : undefined} className={styles.link} href={`#${section.id}`}>{section.title}</a>
        </li>
      ))}
    </ol>
  );
  const side = (contents: ReactNode) => <div className={styles.side}>{contents}{aside}</div>;
  const sideContents = tocLabel ? (
    <nav aria-label={tocLabel} className={styles.toc}>
      <CatchText as="p" tone="secondary" variant="label-kicker">{tocLabel}</CatchText>
      {links}
    </nav>
  ) : null;
  return (
    <CatchSurface {...rest} aria-labelledby={titleId} as="article" block="band">
      <div className={styles.article} data-side={hasSide ? "" : undefined}>
        <div className={styles.main}>
          <CatchBandHeader kicker={kicker} kickerTone={kickerTone} lead={lead} level={level} title={title} titleId={titleId} />
          {meta ? <CatchText as="p" className={styles.meta} tone="secondary" variant="body-meta">{meta}</CatchText> : null}
          {tocLabel ? bySize("expanded", (
            <details className={styles.contents}>
              <summary className={styles.summary}>
                <CatchText variant="label-action">{tocLabel}</CatchText>
                <span aria-hidden="true" className={styles.chevron}><CatchIcon name="disclosure" size={16} /></span>
              </summary>
              <nav aria-label={tocLabel}>{links}</nav>
            </details>
          ), null) : null}
          {sections.map((section) => (
            <section aria-labelledby={`${id}-${section.id}`} className={styles.section} id={section.id} key={section.id}>
              {section.stage ? (
                <div className={styles.stage} data-rule={section.stage.title ? undefined : ""}>
                  {section.stage.title ? <CatchText as="p" variant="title-bar">{section.stage.title}</CatchText> : null}
                  {section.stage.lead ? <CatchText as="p" tone="secondary" variant="body">{section.stage.lead}</CatchText> : null}
                </div>
              ) : null}
              <CatchText as={heading} id={`${id}-${section.id}`} variant="section-title">{section.title}</CatchText>
              {section.paragraphs?.map((paragraph, index) => (
                <CatchText as="p" className={styles.paragraph} key={`${index}:${paragraph.slice(0, 24)}`} variant="body-lead">{paragraph}</CatchText>
              ))}
              {section.list && section.list.length > 0 ? (
                <ul className={styles.list}>
                  {section.list.map((line, index) => (
                    <li className={styles.line} key={`${index}:${line}`}>
                      <CatchMarker kind="check" />
                      <CatchText variant="body">{line}</CatchText>
                    </li>
                  ))}
                </ul>
              ) : null}
              {section.tip ? (
                <p className={styles.tip}>
                  {section.tip.label ? <CatchText as="strong" variant="label-action">{section.tip.label} </CatchText> : null}
                  <CatchText variant="body">{section.tip.text}</CatchText>
                </p>
              ) : null}
            </section>
          ))}
        </div>
        {/* With an aside the column stays on a phone, without its contents; with none it goes. */}
        {!hasSide ? null : aside == null ? bySize("expanded", null, side(sideContents)) : side(sideContents ? bySize("expanded", null, sideContents) : null)}
      </div>
    </CatchSurface>
  );
}
