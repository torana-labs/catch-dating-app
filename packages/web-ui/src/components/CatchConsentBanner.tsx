"use client";

import {Fragment, useEffect, useRef, useState} from "react";
import {CatchAccordion} from "./CatchAccordion";
import {CatchButton} from "./CatchButton";
import {CatchCheckboxInput} from "./CatchCheckboxInput";
import {CatchStack} from "./CatchStack";
import {CatchText} from "./CatchText";
import styles from "./CatchConsentBanner.module.css";

export interface CatchConsentBannerAction {
  label: string;
  onPressed: () => void;
  /** The label on a phone, where the choices share one row; the whole label shows without it. */
  shortLabel?: string;
}

/** One kind of optional cookie the visitor can tick under Customize. */
export interface CatchConsentBannerCategory {
  id: string;
  label: string;
  /** What this kind records, said in a line. */
  description: string;
  /**
   * A category this one includes. While this one is ticked, that one is
   * ticked too and cannot be cleared on its own.
   */
  includes?: string;
}

export interface CatchConsentBannerCustomize {
  /** The first layer's button, such as "Customize". */
  label: string;
  /** The Customize view's heading. */
  title: string;
  /** What is always on, said in a line above the choices. */
  essential: string;
  categories: readonly CatchConsentBannerCategory[];
  /** The ticks the view opens with: none before a first choice, the choice in force afterwards. */
  selected: readonly string[];
  saveLabel: string;
  backLabel: string;
  onSave: (selected: readonly string[]) => void;
}

export interface CatchConsentBannerProps {
  /** Names the banner as a region, such as "Cookie choices". */
  label: string;
  /** The one line shown before any choice is made. */
  summary: string;
  /** One short line in the summary's place on a phone. */
  shortSummary?: string;
  /** The choice in force, shown when the banner is reopened. */
  status?: string;
  /** The disclosure's label, such as "Details". */
  detailsLabel: string;
  /** The full statement, behind the disclosure: on the first layer, or under Customize on a phone. */
  details: string;
  /** The one filled button: allow every optional kind. */
  allow: CatchConsentBannerAction;
  /**
   * Every optional kind off, in one tap on the first layer. The same size as
   * allow and outlined: a button, never a faint label or a link.
   */
  reject: CatchConsentBannerAction;
  /** Finer choices, one kind at a time. */
  customize: CatchConsentBannerCustomize;
  /** Moves focus to the banner when it opens, as when it is reopened from the footer. */
  takeFocus?: boolean;
}

const openAttribute = "data-catch-consent-open";
const heightProperty = "--catch-consent-banner-height";
/** The least height the banner may shrink to: its buttons, its padding and the text that must stay in view. */
const floorProperty = "--catch-consent-banner-floor";

/** The ticks, with each ticked category's included one added, in category order. */
function withIncluded(selected: readonly string[], categories: readonly CatchConsentBannerCategory[]) {
  const ticked = new Set(selected);
  for (const category of categories) if (ticked.has(category.id) && category.includes) ticked.add(category.includes);
  return categories.map((category) => category.id).filter((id) => ticked.has(id));
}

/** Customize's ticks, and for each included category whether it was ticked before the one including it. */
interface Ticks {
  ticked: readonly string[];
  before: Readonly<Record<string, boolean>>;
}

const opened = (selected: readonly string[], categories: readonly CatchConsentBannerCategory[]): Ticks =>
  ({ticked: withIncluded(selected, categories), before: {}});

/**
 * The ticks after one box changes. Ticking a category that includes another
 * remembers whether that one was ticked; unticking it puts that one back as
 * it was. Pure, so React may run it as often as it likes.
 */
function toggled(state: Ticks, id: string, value: boolean, categories: readonly CatchConsentBannerCategory[]): Ticks {
  const included = categories.find((category) => category.id === id)?.includes;
  if (value) {
    const before = included && !(included in state.before) ? {...state.before, [included]: state.ticked.includes(included)} : state.before;
    return {ticked: withIncluded([...state.ticked, id], categories), before};
  }
  let next = state.ticked.filter((item) => item !== id);
  if (!included || !(included in state.before)) return {ticked: withIncluded(next, categories), before: state.before};
  if (!state.before[included]) next = next.filter((item) => item !== included);
  const before = Object.fromEntries(Object.entries(state.before).filter(([key]) => key !== included));
  return {ticked: withIncluded(next, categories), before};
}

/**
 * The cookie consent banner. The first layer is one summary line, the full
 * statement under a native disclosure so it reads without a script, Allow as
 * the one filled button, Reject under it at the same size, and Customize. On
 * a phone it keeps the page in view instead: a short line, then Allow, Reject
 * and Customize in one row, Allow and Reject still the same size, with the
 * statement under Customize.
 * Customize swaps in one checkbox per optional kind, none ticked before a
 * first choice. A card at the corner on wide pages; on phones a sheet docked
 * to the bottom edge, with the page padded by the banner's height so nothing
 * stays covered.
 *
 * The buttons never scroll away: when space runs out the text above them
 * scrolls, fading at its lower edge while more is below, and the banner grows
 * past its usual cap before Allow and Reject, or a wide first layer's Details
 * row, would leave the screen.
 */
export function CatchConsentBanner({allow, customize, details, detailsLabel, label, reject, shortSummary, status, summary, takeFocus = false}: CatchConsentBannerProps) {
  const banner = useRef<HTMLElement>(null);
  const scroller = useRef<HTMLDivElement>(null);
  const footer = useRef<HTMLDivElement>(null);
  const [customizing, setCustomizing] = useState(false);
  const [ticks, setTicks] = useState<Ticks>(() => opened(customize.selected, customize.categories));
  const [more, setMore] = useState(false);

  useEffect(() => {
    const element = banner.current;
    if (!element) return undefined;
    const root = document.documentElement;
    root.setAttribute(openAttribute, "");
    const measure = () => root.style.setProperty(heightProperty, `${element.offsetHeight}px`);
    measure();
    const observer = typeof ResizeObserver === "function" ? new ResizeObserver(measure) : null;
    observer?.observe(element);
    if (takeFocus) element.focus();
    return () => {
      observer?.disconnect();
      root.removeAttribute(openAttribute);
      root.style.removeProperty(heightProperty);
    };
  }, [takeFocus]);

  // Keeps the buttons whole: the banner may not shrink below them, and the
  // text says when more of it is below.
  useEffect(() => {
    const element = banner.current, text = scroller.current, actions = footer.current;
    if (!element || !text || !actions) return undefined;
    const fit = () => {
      const box = getComputedStyle(element);
      // A wide first layer keeps its Details row in view, so the full statement stays one tap away;
      // a phone's, and Customize, keep two lines, the rest scrolling under them.
      const keep = customizing ? null : text.querySelector("details > summary");
      const kept = keep instanceof HTMLElement && keep.offsetHeight > 0
        ? keep.offsetTop + keep.offsetHeight + parseFloat(getComputedStyle(text).paddingBottom)
        : 2 * (parseFloat(getComputedStyle(text.firstElementChild ?? text).lineHeight) || 0);
      const floor = actions.offsetHeight + parseFloat(box.paddingTop) + parseFloat(box.paddingBottom) +
        (parseFloat(box.rowGap) || 0) + Math.min(text.scrollHeight, kept);
      element.style.setProperty(floorProperty, `${Math.ceil(floor)}px`);
      setMore(text.scrollTop + text.clientHeight < text.scrollHeight - 1);
    };
    fit();
    // Setting the floor resizes what is observed, so a resize waits for the next frame rather
    // than measuring again in the same one, which the browser reports as a resize loop.
    let frame = 0;
    const refit = () => {
      cancelAnimationFrame(frame);
      frame = requestAnimationFrame(fit);
    };
    const observer = typeof ResizeObserver === "function" ? new ResizeObserver(refit) : null;
    for (const node of [element, text, actions, ...Array.from(text.children)]) observer?.observe(node);
    text.addEventListener("scroll", fit, {passive: true});
    return () => {
      cancelAnimationFrame(frame);
      observer?.disconnect();
      text.removeEventListener("scroll", fit);
      element.style.removeProperty(floorProperty);
    };
  }, [customizing]);

  // Switching views moves focus to the banner, so a keyboard user is never left on a removed button.
  const show = (next: boolean) => {
    if (next) setTicks(opened(customize.selected, customize.categories));
    setCustomizing(next);
    banner.current?.focus();
  };
  const toggle = (id: string, value: boolean) => setTicks((current) => toggled(current, id, value, customize.categories));
  const {ticked} = ticks;
  const lockedBy = new Set(customize.categories
    .filter((category) => category.includes && ticked.includes(category.id))
    .map((category) => category.includes as string));

  const statement = (
    <CatchAccordion items={[{title: detailsLabel, body: <CatchText tone="secondary" variant="body-small">{details}</CatchText>}]} size="sm" />
  );

  return (
    <aside aria-label={label} className={styles.banner} data-view={customizing ? "customize" : "first"} ref={banner} tabIndex={-1}>
      {/* Each view is keyed, so its buttons are new elements and none carries over the other view's styling. */}
      {customizing ? (
        <Fragment key="customize">
          <div className={styles.text} data-more={more || undefined} ref={scroller}>
            <CatchText as="h2" variant="title-row">{customize.title}</CatchText>
            <CatchText as="p" tone="secondary" variant="body-small">{customize.essential}</CatchText>
            {customize.categories.map((category) => (
              // A category another includes is locked on, not unavailable: its words keep their colors.
              <div className={styles.category} data-locked={lockedBy.has(category.id) || undefined} key={category.id}>
                <CatchCheckboxInput description={category.description} label={category.label}
                  onChanged={lockedBy.has(category.id) ? null : (value) => toggle(category.id, value)}
                  value={ticked.includes(category.id)} />
              </div>
            ))}
            <div className={styles.phoneOnly}>{statement}</div>
          </div>
          <div className={styles.footer} ref={footer}>
            <CatchStack gap={8}>
              <CatchButton fullWidth label={customize.saveLabel} onPressed={() => customize.onSave(ticked)} size="md" variant="primary" />
              <CatchButton fullWidth label={customize.backLabel} onPressed={() => show(false)} size="md" variant="quiet" />
            </CatchStack>
          </div>
        </Fragment>
      ) : (
        <Fragment key="first">
          <div className={styles.text} data-more={more || undefined} ref={scroller}>
            <div className={shortSummary ? styles.wideOnly : undefined}><CatchText as="p" variant="body-small">{summary}</CatchText></div>
            {shortSummary ? <div className={styles.phoneOnly}><CatchText as="p" variant="body-small">{shortSummary}</CatchText></div> : null}
            {status ? <CatchText as="p" tone="secondary" variant="body-small">{status}</CatchText> : null}
            <div className={styles.wideOnly}>{statement}</div>
          </div>
          <div className={styles.footer} ref={footer}>
            <div className={styles.choices}>
              <div className={allow.shortLabel ? styles.wideOnly : undefined}>
                <CatchButton fullWidth label={allow.label} onPressed={allow.onPressed} size="md" variant="primary" />
              </div>
              {allow.shortLabel ? (
                <div className={styles.phoneOnly}>
                  <CatchButton fullWidth label={allow.shortLabel} onPressed={allow.onPressed} size="md" variant="primary" />
                </div>
              ) : null}
              <div><CatchButton fullWidth label={reject.label} onPressed={reject.onPressed} size="md" variant="secondary" /></div>
              <div><CatchButton fullWidth label={customize.label} onPressed={() => show(true)} size="md" variant="quiet" /></div>
            </div>
          </div>
        </Fragment>
      )}
    </aside>
  );
}
