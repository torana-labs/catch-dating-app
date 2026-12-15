"use client";

import {useEffect, useRef} from "react";
import {CatchAccordion} from "./CatchAccordion";
import {CatchButton} from "./CatchButton";
import {CatchStack} from "./CatchStack";
import {CatchText} from "./CatchText";
import styles from "./CatchConsentBanner.module.css";

export interface CatchConsentBannerChoice {
  label: string;
  onPressed: () => void;
}

export interface CatchConsentBannerProps {
  /** Names the banner as a region, such as "Cookie choices". */
  label: string;
  /** The one line shown before any choice is made. */
  summary: string;
  /** The disclosure's label, such as "Details". */
  detailsLabel: string;
  /** The full statement, behind the disclosure. */
  details: string;
  /** The choices, least data first. Every choice takes the same weight: none is promoted. */
  choices: readonly CatchConsentBannerChoice[];
  /** Moves focus to the banner when it opens, as when it is reopened from the footer. */
  takeFocus?: boolean;
}

const openAttribute = "data-catch-consent-open";
const heightProperty = "--catch-consent-banner-height";

/**
 * The cookie consent banner: one summary line, the full statement under a
 * native disclosure so it reads without a script, and equal-weight choices.
 * A card at the corner on wide pages; on phones a sheet docked to the bottom
 * edge, with the page padded by the banner's height so nothing stays covered.
 */
export function CatchConsentBanner({choices, details, detailsLabel, label, summary, takeFocus = false}: CatchConsentBannerProps) {
  const banner = useRef<HTMLElement>(null);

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

  return (
    <aside aria-label={label} className={styles.banner} ref={banner} tabIndex={-1}>
      <CatchText as="p" variant="body-small">{summary}</CatchText>
      <CatchAccordion items={[{title: detailsLabel, body: <CatchText tone="secondary" variant="body-small">{details}</CatchText>}]} size="md" />
      <CatchStack direction="row" gap={8} wrap>
        {choices.map((choice) => (
          <CatchButton key={choice.label} label={choice.label} onPressed={choice.onPressed} size="sm" variant="secondary" />
        ))}
      </CatchStack>
    </aside>
  );
}
