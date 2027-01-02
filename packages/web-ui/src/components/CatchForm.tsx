"use client";

import {createContext, forwardRef, useContext, useEffect, useImperativeHandle, useRef} from "react";
import type {FormHTMLAttributes, ReactNode} from "react";
import styles from "./CatchForm.module.css";

/**
 * True locks every CatchForm below its provider while the page waits on a
 * request that must not be interrupted, such as a payment or a booking. The
 * app owns when that is; the library owns what a locked form does.
 */
export const CatchFormLockContext = createContext(false);

/**
 * True under a CatchForm. A form must never sit inside another in the page:
 * browsers stop a nested form's submit event at the outer form, so React,
 * which listens at the document, never sees it, and the browser submits the
 * inner form itself and reloads the page. A sheet opened inside a form
 * (CatchAdaptiveSheet) reads this and draws outside the form's elements.
 */
export const CatchFormNestingContext = createContext(false);

const nestedFormMessage = "CatchForm: this form is inside another <form>. Browsers stop its submit at the outer form, so its " +
  "onSubmit never runs and the page reloads. Draw it outside the outer form: open it in a CatchAdaptiveSheet.";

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
  {children, pending, onSubmit, ...props},
  ref,
) {
  const locked = useContext(CatchFormLockContext);
  const nested = useContext(CatchFormNestingContext);
  const element = useRef<HTMLFormElement>(null);
  useImperativeHandle(ref, () => element.current as HTMLFormElement, []);
  useEffect(() => {
    // Said, not thrown: the page still works when the browser lets it through.
    if (element.current?.parentElement?.closest("form")) console.error(nestedFormMessage);
  }, []);
  const disabled = pending === true || locked;
  const bounded = pending !== undefined || locked;
  // A form drawn outside its parent form is still its child in React: its
  // submit stops here, as the browser would stop it, so the parent's own
  // submit never runs too, whether or not this form handles it.
  const submit: typeof onSubmit = nested ? (event) => {event.stopPropagation(); onSubmit?.(event);} : onSubmit;
  return (
    <form {...props} aria-busy={pending || undefined} className={styles.form} data-clarity-mask={true} onSubmit={submit} ref={element}>
      <CatchFormNestingContext.Provider value>
        {bounded ? <fieldset className={styles.boundary} disabled={disabled}>{children}</fieldset> : children}
      </CatchFormNestingContext.Provider>
    </form>
  );
});
