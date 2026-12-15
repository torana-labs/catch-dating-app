"use client";

import {createContext, forwardRef, useContext} from "react";
import type {FormHTMLAttributes, ReactNode} from "react";
import styles from "./CatchForm.module.css";

/**
 * True locks every CatchForm below its provider while the page waits on a
 * request that must not be interrupted, such as a payment or a booking. The
 * app owns when that is; the library owns what a locked form does.
 */
export const CatchFormLockContext = createContext(false);

export interface CatchFormProps extends Omit<FormHTMLAttributes<HTMLFormElement>, "className" | "style"> {
  children: ReactNode;
  /**
   * The form's own request is in flight: its controls disable and the form
   * reports busy. Leave it out for a form with no request of its own.
   */
  pending?: boolean;
}

/**
 * A page form. It never draws: the fields and buttons inside it do. While it
 * is pending, or a CatchFormLockContext provider above it is locked, one fieldset
 * disables every control in it without changing the layout. Session replay
 * never records what is typed in it.
 */
export const CatchForm = forwardRef<HTMLFormElement, CatchFormProps>(function CatchForm(
  {children, pending, ...props},
  ref,
) {
  const locked = useContext(CatchFormLockContext);
  const disabled = pending === true || locked;
  const bounded = pending !== undefined || locked;
  return (
    <form {...props} aria-busy={pending || undefined} data-clarity-mask={true} ref={ref}>
      {bounded ? <fieldset className={styles.boundary} disabled={disabled}>{children}</fieldset> : children}
    </form>
  );
});
