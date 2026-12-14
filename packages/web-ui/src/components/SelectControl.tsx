import type {SelectHTMLAttributes} from "react";

/** The native select under the admin segmented control on narrow screens; headless, part of catch.chip.field. */
interface FieldControlValidationProps {
  descriptionId?: string;
  invalid?: boolean;
}

export interface SelectControlProps
  extends Omit<
      SelectHTMLAttributes<HTMLSelectElement>,
      "aria-describedby" | "aria-invalid"
    >,
    FieldControlValidationProps {}

export function SelectControl({
  descriptionId,
  invalid = false,
  ...props
}: SelectControlProps) {
  return (
    <select
      {...props}
      aria-describedby={descriptionId}
      aria-invalid={invalid || undefined}
    />
  );
}
