import type {HTMLAttributes, ReactNode} from "react";
import {CatchRoot} from "@catch/web-ui";

/** Every website page sits on the day root: white ground, ink and the body type. */
export function PageShell({children}: {children: ReactNode}) {
  return <CatchRoot theme="day">{children}</CatchRoot>;
}

export function WebsitePageMain({
  children,
  ...props
}: Omit<HTMLAttributes<HTMLElement>, "className"> & {
  children: ReactNode;
}) {
  return <main {...props}>{children}</main>;
}
