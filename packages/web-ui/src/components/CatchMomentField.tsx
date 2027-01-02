import {CatchField} from "./CatchField";
import {typedFieldProps, type CatchTypedFieldProps} from "./catchTypedField";

export interface CatchMomentFieldProps extends CatchTypedFieldProps {
  /** A moment as an ISO time in UTC: 2027-01-31T13:00:00.000Z. */
  value: string | null;
  /** Hears the moment in UTC, or null while there is no whole one. Null locks the field. */
  onChanged: ((value: string | null) => void) | null;
}

/** The moment on the reader's own clock, as the browser's picker writes it. */
function onReadersClock(iso: string | null): string {
  const at = iso === null ? Number.NaN : Date.parse(iso);
  return Number.isNaN(at) ? "" : new Date(at - new Date(at).getTimezoneOffset() * 60_000).toISOString().slice(0, 16);
}

/**
 * A day and a time in one box, for Admin's forms; the apps ask for the two apart. It shows the reader's own clock and
 * hands over the moment itself, so no page converts one into the other.
 */
export function CatchMomentField({value, onChanged, ...field}: CatchMomentFieldProps) {
  return <CatchField {...typedFieldProps(field)} inputMode={onChanged === null ? "inactive" : "editable"} keyboardType="datetime"
    onChanged={(next) => onChanged?.(next ? new Date(next).toISOString() : null)} recipe="input" value={onReadersClock(value)} />;
}
