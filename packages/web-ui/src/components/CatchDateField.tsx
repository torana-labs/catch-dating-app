import {CatchField} from "./CatchField";
import {typedFieldProps, type CatchTypedFieldProps} from "./catchTypedField";

export interface CatchDateFieldProps extends CatchTypedFieldProps {
  /** A day as 2027-01-31. */
  value: string | null;
  /** Hears the day, or null while there is no whole one. Null locks the field. */
  onChanged: ((value: string | null) => void) | null;
  /** The earliest and the latest day to pick, as 2027-01-31. */
  first?: string;
  last?: string;
  /** What the browser may fill in, such as "bday". */
  autoComplete?: string;
}

/** Flutter's CatchDateField on the web: a day people pick in the browser's own date picker. */
export function CatchDateField({value, onChanged, first, last, autoComplete, ...field}: CatchDateFieldProps) {
  return <CatchField {...typedFieldProps(field)} autoComplete={autoComplete} inputMode={onChanged === null ? "inactive" : "editable"}
    keyboardType="date" max={last} min={first} onChanged={(next) => onChanged?.(next || null)} recipe="input" value={value ?? ""} />;
}
