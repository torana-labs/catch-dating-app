import type {ReactNode} from "react";
import {CatchRoot} from "@catch/web-ui";

/** Every website page sits on the day root: white ground, ink and the body type. */
export function PageShell({children}: {children: ReactNode}) {
  return <CatchRoot theme="day">{children}</CatchRoot>;
}

/** A page's main region: its bands and bodies bring their own gutters. */
export {CatchPageMain as WebsitePageMain} from "@catch/web-ui";
