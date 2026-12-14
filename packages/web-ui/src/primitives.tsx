import type {HTMLAttributes, ReactNode} from "react";

export function classNames(...values: Array<string | false | null | undefined>) {
  return values.filter(Boolean).join(" ");
}

export interface UiLabelProps extends HTMLAttributes<HTMLElement> {
  as?: "div" | "span";
  children: ReactNode;
}

export function UiLabel({as: Element = "span", children, ...props}: UiLabelProps) {
  return <Element {...props}>{children}</Element>;
}
