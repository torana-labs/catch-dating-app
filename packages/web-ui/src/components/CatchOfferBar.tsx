"use client";

import type {ReactNode} from "react";
import {CatchGroundProvider} from "./CatchGroundProvider";
import {CatchIcon} from "./CatchIcon";
import {CatchText} from "./CatchText";
import styles from "./CatchOfferBar.module.css";

export interface CatchOfferBarProps {
  /** Names the region. */
  label: string;
  /** The offer's opening words, in the bar's yellow. They may hold a CatchOfferBarChoice. */
  lead: ReactNode;
  /** The rest of the sentence. */
  children: ReactNode;
  /** What is left of the offer, such as "38 of 50 places left". */
  note?: ReactNode;
  /** Where the offer is taken up. Leave it out on the page that already is that place. */
  action?: {href: string; label: string; onPressed?: () => void};
}

/**
 * One offer, in one quiet line above a page's header: flat ink from edge to
 * edge, centered, with a plain link rather than a button so it never competes
 * with the page's own first action.
 */
export function CatchOfferBar({action, children, label, lead, note}: CatchOfferBarProps) {
  return (
    <aside aria-label={label} className={styles.bar}>
      <CatchGroundProvider ground="night" theme="night">
        <div className={styles.row}>
          <CatchText as="div" className={styles.text} variant="body-small"><span className={styles.lead}>{lead}</span> {children}</CatchText>
          {note != null ? <CatchText as="p" className={styles.text} variant="body-small">{note}</CatchText> : null}
          {action ? (
            <CatchText as="p" className={styles.text} variant="body-small">
              <a className={styles.action} href={action.href} onClick={action.onPressed}>{action.label}</a>
            </CatchText>
          ) : null}
        </div>
      </CatchGroundProvider>
    </aside>
  );
}

export interface CatchOfferBarChoiceProps {
  /** The word shown in the sentence, such as the city. */
  value: string;
  /** What pressing it does, after the value for a screen reader: "Mumbai, change city". */
  label: string;
  open: boolean;
  onPressed: () => void;
}

/** A word in the offer the reader can change, drawn in the line it belongs to. */
export function CatchOfferBarChoice({label, onPressed, open, value}: CatchOfferBarChoiceProps) {
  return (
    <button aria-expanded={open} aria-haspopup="dialog" aria-label={`${value}, ${label}`} className={styles.choice} onClick={onPressed} type="button">
      {value}
      <span aria-hidden="true" className={styles.chevron}><CatchIcon name="expand" size={16} /></span>
    </button>
  );
}
