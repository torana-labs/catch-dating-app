"use client";

import {useState, type FormEvent, type ReactNode} from "react";
import type {CatchPhoneCountryCode} from "../phone";
import {CatchButton} from "./CatchButton";
import {CatchCodeInput} from "./CatchCodeInput";
import {CatchField} from "./CatchField";
import type {CatchFieldPhoneCopy} from "./CatchFieldPhone";
import {CatchForm} from "./CatchForm";
import {CatchIndexRow} from "./CatchIndexRow";
import {CatchSection} from "./CatchSection";
import {CatchStack} from "./CatchStack";
import {CatchText} from "./CatchText";

/** What the code step says. The apps share the lower half (`phoneCodeCopy` in @catch/web-data/phone). */
export interface CatchPhoneCodeStepCopy {
  /** The phone field's label. */
  phone: string;
  phoneHint?: string;
  /** A line under the phone field. */
  phoneNote?: string;
  /** The first button: sends the code, or goes on when the number is already verified. */
  send: string;
  /** The code's label. */
  code: string;
  /** The second button: checks the code. */
  verify: string;
  /** The label over the number the code went to. */
  sentTo: string;
  changeNumber: string;
  /** Change's accessible name. */
  changeNumberLabel: string;
  resend: string;
  /** The wait before Resend, with `{time}` such as 0:28. */
  resendIn: string;
}

export interface CatchPhoneCodeStepProps {
  /** Which half is showing. */
  step: "phone" | "code";
  copy: CatchPhoneCodeStepCopy;
  fieldCopy: CatchFieldPhoneCopy;
  countryCode: CatchPhoneCountryCode;
  phone: string;
  onPhoneChanged: (value: string) => void;
  /** A problem with the number itself, drawn by its field. */
  phoneError?: string | null;
  /** The number is already verified on this account, so it shows but can't change. */
  phoneVerified?: boolean;
  onPhoneBlur?: () => void;
  code: string;
  /** Digits only, six at most. */
  onCodeChanged: (value: string) => void;
  /** The phone half's submit. */
  onSend: (event: FormEvent<HTMLFormElement>) => void;
  /** The code half's submit. */
  onVerify: (event: FormEvent<HTMLFormElement>) => void;
  /** Sends another code to the same number. */
  onResend: () => void;
  /** Back to the phone half; the number stays. */
  onChangeNumber: () => void;
  /** Seconds until Resend is offered (useCatchResendCooldown); 0 offers it. */
  resendIn: number;
  pending: boolean;
  /** What went wrong. It leaves as soon as the answer is edited or sent again. */
  error?: string | null;
  /** News that isn't a problem, such as that the code went out. */
  message?: string | null;
  /** The element the invisible reCAPTCHA draws in. It stays through both halves, so Resend works. */
  recaptchaId: string;
  /** The page's own fields above the phone number, such as a name. */
  leading?: ReactNode;
  /** The page's own fields under the phone number, such as message choices. */
  children?: ReactNode;
  /** Another way in, under the phone half's button. */
  otherWays?: ReactNode;
  /** Under the buttons of both halves, such as the terms line. */
  footer?: ReactNode;
  /** A prefix for the fields' ids. */
  id?: string;
  /** Outlined fields, for a sheet. */
  boxed?: boolean;
}

/** 0:28: minutes and two-digit seconds, as the apps count down. */
const countdown = (seconds: number) => `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;
const noop = () => undefined;

/**
 * The one phone-and-code step: a phone number, then its six-digit code, with
 * paste and SMS autofill, a resend wait, a way back to change the number, and
 * errors that leave once the answer changes. It draws its own form, so put
 * page fields in `leading` and `children`, never a form around it. The page
 * sends and checks the code.
 */
export function CatchPhoneCodeStep({
  step, copy, fieldCopy, countryCode, phone, onPhoneChanged, phoneError, phoneVerified = false, onPhoneBlur, code, onCodeChanged,
  onSend, onVerify, onResend, onChangeNumber, resendIn, pending, error, message, recaptchaId, leading, children, otherWays,
  footer, id, boxed = false,
}: CatchPhoneCodeStepProps) {
  const [edited, setEdited] = useState(false);
  const shownError = error && !edited && !pending ? error : null;
  const note = shownError ?? (pending || error ? null : message) ?? null;
  const asks = (action: (event: FormEvent<HTMLFormElement>) => void) => (event: FormEvent<HTMLFormElement>) => {
    event.preventDefault();
    if (pending) return;
    setEdited(false);
    action(event);
  };
  const said = <CatchText as="p" role="status" tone={shownError ? "danger" : "secondary"} variant="body-small">{note}</CatchText>;
  const button = (label: string) =>
    <CatchButton fullWidth label={label} onPressed={noop} status={pending ? "loading" : "idle"} type="submit" />;
  return (
    <CatchStack>
      <CatchForm data-fields={boxed ? "boxed" : undefined} noValidate onSubmit={asks(step === "code" ? onVerify : onSend)}
        pending={pending}>
        {step === "code" ? (
          <CatchStack gap={12} key="code">
            <CatchSection container="tile">
              <CatchIndexRow density="compact" subtitle={copy.sentTo} title={phone}
                trailing={<CatchButton label={copy.changeNumber} onPressed={pending ? null : () => {setEdited(false); onChangeNumber();}}
                  semanticsLabel={copy.changeNumberLabel} size="sm" variant="quiet" />} />
            </CatchSection>
            <CatchStack gap={6}>
              <CatchText aria-hidden tone="secondary" variant="body-small">{copy.code}</CatchText>
              {/* Enter submits the form itself, so the code is checked once. */}
              <CatchCodeInput autofocus onChanged={(value) => {setEdited(true); onCodeChanged(value);}} onSubmitted={noop}
                contractExemption="The phone code is Firebase Auth's sign-in code, not a callable field."
                semanticsLabel={copy.code} status={shownError ? "error" : "ready"} value={code} />
              {said}
            </CatchStack>
            {button(copy.verify)}
            {resendIn > 0 ? (
              <CatchText align="center" as="p" tone="secondary" variant="body-small">
                {copy.resendIn.replace("{time}", countdown(resendIn))}
              </CatchText>
            ) : (
              <CatchStack align="center">
                <CatchButton label={copy.resend} onPressed={pending ? null : () => {setEdited(false); onResend();}} size="sm"
                  variant="quiet" />
              </CatchStack>
            )}
            {footer}
          </CatchStack>
        ) : (
          <CatchStack gap={12} key="phone">
            {leading}
            <CatchField copy={fieldCopy} countryCode={countryCode} errorText={phoneError} helperText={copy.phoneNote} id={id ? `${id}-phone` : undefined}
              inputHint={copy.phoneHint} inputMode={phoneVerified || pending ? "inactive" : "editable"} onBlur={onPhoneBlur}
              onChanged={(value) => {setEdited(true); onPhoneChanged(value);}} recipe="phone" title={copy.phone} value={phone} />
            {children}
            {button(copy.send)}
            {otherWays}
            {said}
            {footer}
          </CatchStack>
        )}
      </CatchForm>
      <CatchStack id={recaptchaId} />
    </CatchStack>
  );
}
