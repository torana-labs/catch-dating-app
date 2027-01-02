import {
  type ChangeEvent,
  type FocusEvent,
  type KeyboardEvent,
  type ReactNode,
  lazy,
  Suspense,
  useId,
  useState,
} from "react";
import type {CatchPhoneCountryCode} from "../phone";
import type {CatchFieldPhoneCopy} from "./CatchFieldPhone";
import {CatchToggleInput} from "./CatchToggleInput";
import styles from "./CatchField.module.css";

/*
 * The phone lane (the country sheet and its list) loads only where a phone
 * field renders, not with every field; the number check's country metadata
 * waits until that field is touched (loadCatchPhone). A server
 * render waits for it; in the browser the inert lane below holds its place.
 */
const CatchFieldPhoneLane = lazy(() => import("./CatchFieldPhone").then((module) => ({default: module.CatchFieldPhone})));

function CatchFieldPhoneLoading({id, inputHint, onFocused}: {id: string; inputHint?: string; onFocused: (focused: boolean) => void}) {
  return (
    <span className={styles.affixLane} data-phone="">
      <span aria-hidden="true" className={styles.phoneChip} />
      <input className={styles.control} id={id} onBlur={() => onFocused(false)} onFocus={() => onFocused(true)} placeholder={inputHint}
        readOnly type="tel" value="" />
    </span>
  );
}

/** Flutter `CatchFieldLabelTextMode`; hidden labels keep their accessible name. */
export type CatchFieldLabelTextMode = "visible" | "hidden";

/** Flutter `CatchTextInputMode`: whether the value can be edited or focused. */
export type CatchTextInputMode = "editable" | "readOnly" | "inactive";

/**
 * Keyboard and value kind, named after Flutter's `TextInputType`. `number`
 * and `decimal` only choose the keyboard, as in Flutter, so codes keep their
 * leading zeros; give `min` or `max` to get a native number value.
 * `date` and `time` are web pickers with no Flutter keyboard equivalent.
 */
export type CatchFieldKeyboardType =
  | "text"
  | "emailAddress"
  | "phone"
  | "url"
  | "number"
  | "decimal"
  | "datetime"
  | "date"
  | "time";

/** Native attributes the web form needs that have no Flutter counterpart. */
interface CatchFieldNativeProps {
  autoComplete?: string;
  id?: string;
  required?: boolean;
}

interface CatchFieldCommonProps extends CatchFieldNativeProps {
  /** Replaces the helper text and marks the field invalid. */
  errorText?: string | null;
  helperText?: string | null;
  inputMode?: CatchTextInputMode;
  labelMode?: CatchFieldLabelTextMode;
  /** Says beside the label that the answer may be left out. Mark the exception: not where every answer may. */
  optional?: boolean;
  /** The field label. */
  title: string;
}

export interface CatchFieldInputProps extends CatchFieldCommonProps {
  inputHint?: string;
  keyboardType?: CatchFieldKeyboardType;
  max?: number | string;
  /** One line by default; more, or null for unbounded, renders a text area. */
  maxLines?: number | null;
  maxLength?: number;
  min?: number | string;
  /** Text area height in lines; defaults to maxLines, else three. */
  minLines?: number;
  onBlur?: (value: string) => void;
  onChanged?: (value: string) => void;
  /** Enter in a single-line field. */
  onSubmitted?: (value: string) => void;
  pattern?: string;
  /** Fixed text before the value, such as a "+91" dialling code; read with the field. */
  prefixText?: string;
  recipe: "input";
  /** Fixed text after the value, such as a unit. */
  suffixText?: string;
  value?: string;
}

export interface CatchFieldSelectProps<T> extends CatchFieldCommonProps {
  /** An empty first choice that selects null. */
  hintText?: string;
  itemLabelBuilder: (item: T) => string;
  /** The option key; required when values are not strings. */
  itemValueBuilder?: (item: T) => string;
  onBlur?: () => void;
  onChanged?: (value: T | null) => void;
  recipe: "select";
  /** The controlled choice; without it the select keeps its own, empty at first. */
  value?: T | null;
  values: readonly T[];
}

/**
 * Flutter `CatchField.toggle`: a setting's title, an optional body line under
 * it, and the switch at the end of the row. The title is the switch's label,
 * so a click on the title flips it.
 */
export interface CatchFieldToggleProps extends Omit<CatchFieldCommonProps, "labelMode" | "optional"> {
  /** Flutter `body`: a line under the title. */
  body?: string | null;
  /** Null disables the switch, as in Flutter. */
  onChanged: ((value: boolean) => void) | null;
  recipe: "toggle";
  value: boolean;
}

/**
 * A mobile number (issue #2144): the same box as `input`, with the country's
 * dialling code in a grey chip that opens the country list. The field reports
 * the whole number, dialling code first ("+91 98765 43210"), so a form checks
 * it with one call (@catch/web-ui/phone). It says nothing under the box until
 * the number is wrong and the reader has left it.
 */
export interface CatchFieldPhoneProps extends CatchFieldCommonProps {
  copy: CatchFieldPhoneCopy;
  /** The site's country: a number starts in it, and it heads the list. */
  countryCode: CatchPhoneCountryCode;
  inputHint?: string;
  onBlur?: (value: string) => void;
  onChanged?: (value: string) => void;
  onSubmitted?: (value: string) => void;
  recipe: "phone";
  /** The number, dialling code first, or "" while empty. */
  value?: string;
}

export type CatchFieldProps<T = string> =
  | CatchFieldInputProps
  | CatchFieldSelectProps<T>
  | CatchFieldToggleProps
  | CatchFieldPhoneProps;

const countedEnd = 20;

const nativeKeyboard: Record<CatchFieldKeyboardType, {type: string; inputMode?: "decimal" | "email" | "numeric" | "tel" | "url"}> = {
  text: {type: "text"},
  emailAddress: {type: "email", inputMode: "email"},
  phone: {type: "tel", inputMode: "tel"},
  url: {type: "url", inputMode: "url"},
  number: {type: "text", inputMode: "numeric"},
  decimal: {type: "text", inputMode: "decimal"},
  datetime: {type: "datetime-local"},
  date: {type: "date"},
  time: {type: "time"},
};

/**
 * A labelled form field in one recipe of Flutter's `CatchField`: `input` for
 * text (a text area when it spans lines), `select` for one of a list,
 * `toggle` for a setting that is on or off and `phone` for a mobile number. The
 * label stands over a 48px box, as in the apps; a toggle is a row. The caller
 * passes resolved copy.
 */
export function CatchField<T = string>(props: CatchFieldProps<T>) {
  const generatedId = useId();
  const id = props.id ?? `catch-field-${generatedId}`;
  const supportId = `${id}-support`;
  const affixIds = {prefix: `${id}-prefix`, suffix: `${id}-suffix`};
  const optionalId = `${id}-optional`;
  const [focused, setFocused] = useState(false);
  const [uncontrolledLength, setUncontrolledLength] = useState(0);
  const [phoneTyped, setPhoneTyped] = useState("");
  const [phoneProblem, setPhoneProblem] = useState<string | null>(null);
  // Focus that landed on the inert lane (a sheet focuses its first field as it
  // opens) moves to the real field when it arrives, not to the page.
  const [phoneLoadingFocused, setPhoneLoadingFocused] = useState(false);
  const inputMode = props.inputMode ?? "editable";
  const error = props.errorText?.trim() ? props.errorText.trim() : phoneProblem;
  const support = error ?? (props.helperText?.trim() ? props.helperText.trim() : null);
  const labelHidden = props.recipe !== "toggle" && props.labelMode === "hidden";

  if (props.recipe === "toggle") {
    const body = props.body?.trim() ? props.body.trim() : null;
    const bodyId = `${id}-body`;
    const describedBy = [body ? bodyId : null, support ? supportId : null].filter(Boolean).join(" ");
    const editable = inputMode === "editable" && props.onChanged !== null;
    return (
      <div className={styles.field} data-input-mode={editable ? "editable" : "readOnly"}
        data-recipe="toggle" data-status={error ? "error" : undefined}>
        <span className={styles.toggleCopy}>
          <label className={styles.toggleTitle} htmlFor={id}>{props.title}</label>
          {body ? <span className={styles.toggleBody} id={bodyId}>{body}</span> : null}
        </span>
        <CatchToggleInput describedBy={describedBy || undefined} id={id}
          onChanged={editable ? props.onChanged : null} value={props.value} />
        {support ? (
          <div className={styles.support}>
            <p className={styles.supportText} data-tone={error ? "danger" : "neutral"}
              id={supportId} role={error ? "alert" : undefined}>{support}</p>
          </div>
        ) : null}
      </div>
    );
  }

  const focusHandlers = {
    onFocus: () => setFocused(true),
  };
  const optional = props.optional === true && !labelHidden;
  const describedBy = (affixes: (string | null)[]) =>
    [optional ? optionalId : null, ...affixes, support ? supportId : null].filter(Boolean).join(" ") || undefined;

  let control: ReactNode;
  let counter: string | null = null;
  let counterVisible = false;
  if (props.recipe === "phone") {
    const phone = props;
    const value = phone.value ?? phoneTyped;
    control = (
      <Suspense fallback={<CatchFieldPhoneLoading id={id} inputHint={phone.inputHint} onFocused={setPhoneLoadingFocused} />}>
      <CatchFieldPhoneLane
        autoComplete={phone.autoComplete}
        autoFocus={phoneLoadingFocused}
        copy={phone.copy}
        countryCode={phone.countryCode}
        describedBy={describedBy([])}
        disabled={inputMode === "inactive"}
        id={id}
        inputHint={phone.inputHint}
        invalid={error !== null}
        onBlur={(blurred) => {setFocused(false); phone.onBlur?.(blurred);}}
        onFocus={() => setFocused(true)}
        onProblem={setPhoneProblem}
        onSubmitted={phone.onSubmitted}
        onValue={(next) => {if (phone.value === undefined) setPhoneTyped(next); phone.onChanged?.(next);}}
        readOnly={inputMode === "readOnly"}
        required={phone.required}
        value={value}
      />
      </Suspense>
    );
  } else if (props.recipe === "input") {
    const multiline = props.maxLines !== 1 && props.maxLines !== undefined;
    const length = props.value !== undefined ? props.value.length : uncontrolledLength;
    // A line counts only its last letters before the limit, a text area from the start, as in the apps.
    if (props.maxLength !== undefined && (multiline || props.maxLength - length <= countedEnd)) {
      counter = `${length} / ${props.maxLength}`;
      counterVisible = focused || error !== null;
    }
    const prefix = props.prefixText?.trim() ? props.prefixText : undefined;
    const suffix = props.suffixText?.trim() ? props.suffixText : undefined;
    const common = {
      "aria-describedby": describedBy([prefix ? affixIds.prefix : null, suffix ? affixIds.suffix : null]),
      "aria-invalid": error ? true : undefined,
      autoComplete: props.autoComplete,
      className: styles.control,
      disabled: inputMode === "inactive",
      id,
      maxLength: props.maxLength,
      placeholder: props.inputHint,
      readOnly: inputMode === "readOnly",
      required: props.required,
      value: props.value,
      ...focusHandlers,
      onBlur: (event: FocusEvent<HTMLInputElement | HTMLTextAreaElement>) => {
        setFocused(false);
        props.onBlur?.(event.currentTarget.value);
      },
      onChange: (event: ChangeEvent<HTMLInputElement | HTMLTextAreaElement>) => {
        if (props.value === undefined) setUncontrolledLength(event.currentTarget.value.length);
        props.onChanged?.(event.currentTarget.value);
      },
    };
    if (multiline) {
      control = (
        <textarea
          {...common}
          rows={props.minLines ?? props.maxLines ?? 3}
        />
      );
    } else {
      const keyboard = nativeKeyboard[props.keyboardType ?? "text"];
      const numericRange = props.min !== undefined || props.max !== undefined;
      control = (
        <input
          {...common}
          inputMode={keyboard.inputMode}
          max={props.max}
          min={props.min}
          onKeyDown={(event: KeyboardEvent<HTMLInputElement>) => {
            if (event.key === "Enter" && props.onSubmitted) props.onSubmitted(event.currentTarget.value);
          }}
          pattern={props.pattern}
          type={numericRange && keyboard.inputMode !== undefined && ["numeric", "decimal"].includes(keyboard.inputMode)
            ? "number"
            : keyboard.type}
        />
      );
    }
    if (prefix || suffix) {
      // Flutter draws prefixText and suffixText inline with the value, in the
      // secondary ink; the input is described by both.
      control = (
        <span className={styles.affixLane}>
          {prefix ? <span className={styles.affix} id={affixIds.prefix}>{prefix}</span> : null}
          {control}
          {suffix ? <span className={styles.affix} id={affixIds.suffix}>{suffix}</span> : null}
        </span>
      );
    }
  } else {
    const select = props;
    const keyOf = select.itemValueBuilder ?? ((item: T) => String(item));
    const controlled = select.value !== undefined;
    const selectedKey = select.value === null || select.value === undefined ? "" : keyOf(select.value);
    // An unset value needs an empty choice unless one of the values is empty.
    const showsEmptyChoice = select.hintText !== undefined ||
      (selectedKey === "" && !select.values.some((item) => keyOf(item) === ""));
    control = (
      <span className={styles.selectLane}>
        <select
          aria-describedby={describedBy([])}
          aria-invalid={error ? true : undefined}
          autoComplete={select.autoComplete}
          className={styles.control}
          disabled={inputMode === "inactive"}
          id={id}
          defaultValue={controlled ? undefined : selectedKey}
          required={select.required}
          value={controlled ? selectedKey : undefined}
          {...focusHandlers}
          onBlur={() => {
            setFocused(false);
            select.onBlur?.();
          }}
          onChange={(event) => {
            const next = select.values.find((item) => keyOf(item) === event.currentTarget.value);
            select.onChanged?.(next ?? null);
          }}
        >
          {showsEmptyChoice ? (
            <option value="">{select.hintText ?? ""}</option>
          ) : null}
          {select.values.map((item) => {
            const key = keyOf(item);
            return <option key={key} value={key}>{select.itemLabelBuilder(item)}</option>;
          })}
        </select>
        <svg aria-hidden="true" className={styles.chevron} focusable="false" viewBox="0 0 16 16">
          <path d="M4 6l4 4 4-4" />
        </svg>
      </span>
    );
  }

  return (
    <div
      className={styles.field}
      data-field=""
      data-input-mode={inputMode}
      data-recipe={props.recipe}
      data-status={error ? "error" : undefined}
    >
      {labelHidden ? <label className={styles.hiddenLabel} htmlFor={id}>{props.title}</label> : (
        <span className={styles.caption}>
          <label htmlFor={id}>{props.title}</label>
          {/* Beside the label, not in it, so the field keeps its name; a screen reader hears it as the description. */}
          {optional ? <span className={styles.optional} id={optionalId}>Optional</span> : null}
        </span>
      )}
      {control}
      {support || counter ? (
        <div className={styles.support}>
          {support ? (
            <p
              className={styles.supportText}
              data-tone={error ? "danger" : "neutral"}
              id={supportId}
              role={error ? "alert" : undefined}
            >
              {support}
            </p>
          ) : null}
          {/* The counter keeps its row while hidden: a focus change must not
              move the controls below, or a click whose press and release
              land on different elements is lost. */}
          {counter ? (
            <span aria-hidden="true" className={styles.counter}
              data-visible={counterVisible || undefined}>{counter}</span>
          ) : null}
        </div>
      ) : null}
    </div>
  );
}
