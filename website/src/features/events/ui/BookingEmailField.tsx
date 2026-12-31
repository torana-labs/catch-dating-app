import {CatchField} from "@catch/web-ui";
import {bookingEmailCopy as copy} from "@content/bookingEmail";

/** Where a guest wants emails about their booking; they can leave it empty. */
export function BookingEmailField({id, value, enabled, onChanged}: {
  id: string;
  value: string;
  enabled: boolean;
  onChanged: (value: string) => void;
}) {
  return (
    <CatchField autoComplete="email" helperText={copy.hint} id={id} inputMode={enabled ? "editable" : "inactive"} keyboardType="emailAddress"
      maxLength={320} onChanged={(next) => onChanged(next)} recipe="input" title={copy.label} value={value} />
  );
}
