import type {HTMLAttributes, ReactNode} from "react";
import {CatchPageBody} from "./CatchPageBody";

export interface CatchPageMainProps
  extends Omit<HTMLAttributes<HTMLElement>, "className" | "style"> {
  children: ReactNode;
}

/**
 * The one main region of a page made of full-width parts: it adds no gutter
 * and no inset, because its bands and page bodies bring their own.
 */
export function CatchPageMain({children, ...props}: CatchPageMainProps) {
  return <CatchPageBody {...props} as="main" gutter={false} pb="s0" pt="s0">{children}</CatchPageBody>;
}
