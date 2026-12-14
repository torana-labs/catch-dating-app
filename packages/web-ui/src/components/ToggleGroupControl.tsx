import type {HTMLAttributes} from "react";

/** Headless labelled-group semantics for a one-of-many choice group; part of catch.chip.field. */
export type ToggleGroupControlProps =
  Omit<HTMLAttributes<HTMLDivElement>, "aria-label" | "aria-labelledby" | "role"> &
  (
    | {"aria-label": string; "aria-labelledby"?: never}
    | {"aria-label"?: never; "aria-labelledby": string}
  );

export function ToggleGroupControl(props: ToggleGroupControlProps) {
  return <div {...props} role="group" />;
}
