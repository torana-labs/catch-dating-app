import {CatchField} from "./CatchField";
import {typedFieldProps, type CatchTypedFieldProps} from "./catchTypedField";

export interface CatchTimeFieldProps extends CatchTypedFieldProps {
  /** A time of day on the 24-hour clock, as 18:30. */
  value: string | null;
  /** Hears the time, or null while there is no whole one. Null locks the field. */
  onChanged: ((value: string | null) => void) | null;
}

/** Flutter's CatchTimeField on the web: a time of day people pick in the browser's own picker. */
export function CatchTimeField({value, onChanged, ...field}: CatchTimeFieldProps) {
  return <CatchField {...typedFieldProps(field)} inputMode={onChanged === null ? "inactive" : "editable"}
    keyboardType="time" onChanged={(next) => onChanged?.(next || null)} recipe="input" value={value ?? ""} />;
}
