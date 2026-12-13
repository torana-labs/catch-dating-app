import type {ButtonHTMLAttributes} from "react";

/** One headless pressed-button option of a choice group; part of catch.chip.field. */
export interface ToggleButtonControlProps
  extends Omit<ButtonHTMLAttributes<HTMLButtonElement>, "aria-pressed" | "type"> {
  selected: boolean;
}

export function ToggleButtonControl({
  selected,
  ...props
}: ToggleButtonControlProps) {
  return (
    <button
      {...props}
      aria-pressed={selected}
      data-selected={selected || undefined}
      type="button"
    />
  );
}
