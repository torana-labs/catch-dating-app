"use client";

import type {ButtonHTMLAttributes} from "react";
import type {CatchIconName} from "../icons/catchIconRoles";
import {useCatch} from "./catchRootContext";
import {CatchIcon} from "./CatchIcon";
import styles from "./CatchIconAction.module.css";

/** lg 44, md 40, sm 32; the touch target never drops below 44. */
export const catchIconActionSizes = ["lg", "md", "sm"] as const;
export type CatchIconActionSize = (typeof catchIconActionSizes)[number];

export const catchIconActionShapes = ["round", "square"] as const;
export type CatchIconActionShape = (typeof catchIconActionShapes)[number];

export interface CatchIconActionProps extends Omit<ButtonHTMLAttributes<HTMLButtonElement>, "type"> {
  icon: CatchIconName;
  /** Required: what the button does, read aloud and shown on hover. */
  label: string;
  size?: CatchIconActionSize;
  shape?: CatchIconActionShape;
  /** Null disables the button. */
  onPressed?: (() => void) | null;
  /** Renders a link. */
  href?: string;
}

/** catch.icon_button: back, close, share, more and every other icon-only action. Always labelled. */
export function CatchIconAction({icon, label, size = "lg", shape = "round", onPressed, onClick, href, className, disabled, ...rest}: CatchIconActionProps) {
  const {ground} = useCatch();
  const shared = {
    "aria-label": label,
    className: className ? `${styles.button} ${className}` : styles.button,
    "data-on": ground,
    "data-shape": shape,
    "data-size": size,
    title: label,
  };
  const body = <CatchIcon name={icon} size={size === "sm" ? 16 : 20} />;
  if (href) return <a {...shared} href={href}>{body}</a>;
  return (
    <button
      {...shared}
      disabled={disabled || onPressed === null}
      onClick={(event) => {
        onClick?.(event);
        onPressed?.();
      }}
      type="button"
      {...rest}
    >
      {body}
    </button>
  );
}
