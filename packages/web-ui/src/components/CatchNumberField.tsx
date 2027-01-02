"use client";

import {useId, useLayoutEffect, useRef, useState} from "react";
import {CatchField} from "./CatchField";
import {typedFieldProps, type CatchTypedFieldProps} from "./catchTypedField";
import {groupedNumber, typedNumber, typeNumber, type CatchCurrency} from "./catchNumberText";

export interface CatchNumberFieldProps extends CatchTypedFieldProps {
  value: number | null;
  /** Hears the number, or null while the box is empty. Null locks the field. */
  onChanged: ((value: number | null) => void) | null;
  /** What the number counts, after it: "km", "%". */
  unit?: string;
  /** How many digits may follow the point. */
  decimals?: number;
  /** Whether the number may be below zero. */
  signed?: boolean;
  /** An example in the empty box. */
  hint?: string;
  onSubmitted?: () => void;
}

/** The box a CatchMoneyField draws too: its currency before the number, and the number's digits in groups. */
export function CatchNumberBox({value, onChanged, unit, decimals = 0, signed = false, hint, onSubmitted, currency, ...field}:
  CatchNumberFieldProps & {currency?: CatchCurrency}) {
  const ownId = useId();
  const id = field.id ?? ownId;
  const shape = {decimals, signed, currency};
  const [text, setText] = useState(() => groupedNumber(value, shape));
  // Half-typed text such as "5." already reads as this number, so it stays.
  const read = typedNumber(text);
  const shown = read === value ? text : groupedNumber(value, shape);
  const caret = useRef<number | null>(null);
  const [, draw] = useState(0);
  // The browser puts the caret at the end when the commas move or a letter is refused.
  useLayoutEffect(() => {
    const at = caret.current;
    caret.current = null;
    const input = document.getElementById(id);
    if (at !== null && input instanceof HTMLInputElement && input === document.activeElement) input.setSelectionRange(at, at);
  });
  const type = (next: string) => {
    const input = document.getElementById(id);
    const typed = typeNumber(shown, next, input instanceof HTMLInputElement ? input.selectionEnd ?? next.length : next.length, shape);
    caret.current = typed.caret;
    setText(typed.text);
    draw((count) => count + 1);
    const number = typedNumber(typed.text);
    if (number !== value) onChanged?.(number);
  };
  return (
    <CatchField
      {...typedFieldProps(field)}
      id={id}
      inputHint={hint}
      inputMode={onChanged === null ? "inactive" : "editable"}
      keyboardType={decimals > 0 ? "decimal" : "number"}
      onChanged={type}
      onSubmitted={onSubmitted}
      prefixText={currency?.symbol.trim()}
      recipe="input"
      suffixText={unit}
      value={shown}
    />
  );
}

/**
 * Flutter's CatchNumberField on the web: a number a person types, with its unit in the box. It reports the number, or
 * null while the box is empty, never text. Only digits go in, a point where decimals allows one, and a minus where
 * signed does. The page says what is wrong with a number outside its limits. Money is a CatchMoneyField, and a small
 * count people step through is a CatchStepper.
 */
export function CatchNumberField(props: CatchNumberFieldProps) {
  return <CatchNumberBox {...props} />;
}
