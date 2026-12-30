export type SelectOption = string | {label: string; value: string};

/**
 * CatchField's select `values` and `itemLabelBuilder` for an option list whose
 * values are strings; spread it onto the field.
 */
export function selectOptions(options: readonly SelectOption[]): {
  itemLabelBuilder: (value: string) => string;
  values: string[];
} {
  const labels = new Map(options.map((option) =>
    typeof option === "string" ? [option, option] : [option.value, option.label]));
  return {
    itemLabelBuilder: (value) => labels.get(value) ?? value,
    values: [...labels.keys()],
  };
}
