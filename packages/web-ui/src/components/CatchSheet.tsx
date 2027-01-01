"use client";

import {type ReactNode, useEffect, useId, useRef} from "react";
import {CatchText} from "./CatchText";
import styles from "./CatchSheet.module.css";

export interface CatchSheetProps {
  open: boolean;
  /** The reader dismissed the sheet: Escape or the backdrop. */
  onClose: () => void;
  title: string;
  subtitle?: string;
  children: ReactNode;
  /** The button that ends the sheet. It stays in view while the rest scrolls. */
  footer?: ReactNode;
}

/**
 * Flutter's CatchSheet on the web: a native modal dialog on the viewport's
 * bottom edge, within the content width. It is as tall as what it holds, up to
 * 90% of the viewport.
 */
export function CatchSheet({open, onClose, title, subtitle, children, footer}: CatchSheetProps) {
  const dialog = useRef<HTMLDialogElement>(null);
  const titleId = useId();

  useEffect(() => {
    const element = dialog.current;
    if (!element) return;
    if (open && !element.open) element.showModal();
    if (!open && element.open) element.close();
  }, [open]);

  return (
    <dialog
      aria-labelledby={titleId}
      className={styles.sheet}
      data-footer={footer != null || undefined}
      onCancel={(event) => {
        event.preventDefault();
        onClose();
      }}
      onClick={(event) => {
        if (event.target === event.currentTarget) onClose();
      }}
      onKeyDown={(event) => {
        // Escape on keydown, so the caller's state, not the browser, closes the sheet.
        if (event.key !== "Escape") return;
        event.preventDefault();
        onClose();
      }}
      ref={dialog}
    >
      <div className={styles.surface}>
        <div className={styles.scroll}>
          <span aria-hidden="true" className={styles.grabber} />
          <div className={styles.header}>
            <CatchText as="h2" id={titleId} tone="primary" variant="title-bar">{title}</CatchText>
            {subtitle ? <CatchText as="p" tone="secondary" variant="body-small">{subtitle}</CatchText> : null}
          </div>
          <div className={styles.body}>{children}</div>
        </div>
        {footer != null ? <div className={styles.footer}>{footer}</div> : null}
      </div>
    </dialog>
  );
}
