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
  /** The choice in force, shown when the banner is reopened. */
  status?: string;
  /** The disclosure's label, such as "Details". */
  detailsLabel: string;
  /** The full statement, behind the disclosure. */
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

/** The ticks, with each ticked category's included one added, in category order. */
function withIncluded(selected: readonly string[], categories: readonly CatchConsentBannerCategory[]) {
  const ticked = new Set(selected);
  for (const category of categories) if (ticked.has(category.id) && category.includes) ticked.add(category.includes);
  return categories.map((category) => category.id).filter((id) => ticked.has(id));
}

/**
 * The cookie consent banner. The first layer is one summary line, the full
 * statement under a native disclosure so it reads without a script, Allow as
 * the one filled button, Reject under it at the same size, and Customize.
 * Customize swaps in one checkbox per optional kind, none ticked before a
 * first choice. A card at the corner on wide pages; on phones a sheet docked
 * to the bottom edge, with the page padded by the banner's height so nothing
 * stays covered.
 */
export function CatchConsentBanner({allow, customize, details, detailsLabel, label, reject, status, summary, takeFocus = false}: CatchConsentBannerProps) {
  const banner = useRef<HTMLElement>(null);
  const [customizing, setCustomizing] = useState(false);
  const [ticked, setTicked] = useState<readonly string[]>(() => withIncluded(customize.selected, customize.categories));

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

  // Switching views moves focus to the banner, so a keyboard user is never left on a removed button.
  const show = (next: boolean) => {
    if (next) {
      before.current.clear();
      setTicked(withIncluded(customize.selected, customize.categories));
    }
    setCustomizing(next);
    banner.current?.focus();
  };
  // Ticking a category that includes another remembers whether that one was
  // ticked before; unticking it puts that one back as it was.
  const before = useRef(new Map<string, boolean>());
  const toggle = (id: string, value: boolean) => setTicked((current) => {
    const included = customize.categories.find((category) => category.id === id)?.includes;
    if (value) {
      if (included && !before.current.has(included)) before.current.set(included, current.includes(included));
      return withIncluded([...current, id], customize.categories);
    }
    let next = current.filter((item) => item !== id);
    if (included && before.current.has(included)) {
      if (!before.current.get(included)) next = next.filter((item) => item !== included);
      before.current.delete(included);
    }
    return withIncluded(next, customize.categories);
  });
  const lockedBy = new Set(customize.categories
    .filter((category) => category.includes && ticked.includes(category.id))
    .map((category) => category.includes as string));

  return (
    <aside aria-label={label} className={styles.banner} ref={banner} tabIndex={-1}>
      {/* Each view is keyed, so its buttons are new elements and none carries over the other view's styling. */}
      {customizing ? (
        <Fragment key="customize">
          <CatchText as="h2" variant="title-row">{customize.title}</CatchText>
          <CatchText as="p" tone="secondary" variant="body-small">{customize.essential}</CatchText>
          {/* One gap between the options and before the buttons, at every width. */}
          <CatchStack gap={12}>
            {customize.categories.map((category) => (
              <CatchCheckboxInput description={category.description} key={category.id} label={category.label}
                onChanged={lockedBy.has(category.id) ? null : (value) => toggle(category.id, value)}
                value={ticked.includes(category.id)} />
            ))}
            <div className={styles.actions}>
              <CatchButton fullWidth label={customize.saveLabel} onPressed={() => customize.onSave(ticked)} size="md" variant="primary" />
              <CatchButton fullWidth label={customize.backLabel} onPressed={() => show(false)} size="md" variant="quiet" />
            </div>
          </CatchStack>
        </Fragment>
      ) : (
        <Fragment key="first">
          <CatchText as="p" variant="body-small">{summary}</CatchText>
          {status ? <CatchText as="p" tone="secondary" variant="body-small">{status}</CatchText> : null}
          <CatchAccordion items={[{title: detailsLabel, body: <CatchText tone="secondary" variant="body-small">{details}</CatchText>}]} size="sm" />
          <div className={styles.actions}>
            <CatchButton fullWidth label={allow.label} onPressed={allow.onPressed} size="md" variant="primary" />
            <CatchButton fullWidth label={reject.label} onPressed={reject.onPressed} size="md" variant="secondary" />
            <CatchButton fullWidth label={customize.label} onPressed={() => show(true)} size="md" variant="quiet" />
          </div>
        </Fragment>
      )}
    </aside>
  );
}
