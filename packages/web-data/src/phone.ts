/** What a phone field says; the shape `@catch/web-ui`'s phone field takes. */
export interface PhoneFieldCopy {
  readonly country: string;
  readonly search: string;
  readonly noMatches: string;
  readonly close: string;
  readonly problems: {readonly tooShort: string; readonly tooLong: string; readonly notMobile: string};
}

/**
 * What every phone field on the web says (issue #2144). `{country}` is the
 * country's name. Nothing shows under the box until the number is wrong.
 */
export const phoneFieldCopy: PhoneFieldCopy = {
  country: "Country code",
  search: "Search countries",
  noMatches: "No country matches",
  close: "Close",
  problems: {
    tooShort: "That's too short for a mobile number in {country}.",
    tooLong: "That's too long for a mobile number in {country}.",
    notMobile: "That isn't a mobile number in {country}.",
  },
};

/** What the code step says on every page: whose number it went to, sending again, and what can go wrong. */
export const phoneCodeCopy = {
  sentTo: "Phone",
  changeNumber: "Change",
  changeNumberLabel: "Change phone number",
  resendIn: "Didn’t get it? Resend in {time}",
  resend: "Resend code",
  invalidPhone: "Enter a valid mobile number.",
  malformedCode: "Enter the six-digit code.",
  invalidCode: "That code is incorrect. Try again.",
  verificationExpired: "That code expired. Request a new one.",
  tooManyRequests: "Too many attempts. Wait a few minutes, then try again.",
} as const;

/** Seconds before another code may be sent: the apps' CatchMotion.authOtpResendCooldown. */
export const phoneCodeResendSeconds = 60;

/** Digits in a phone code. */
export const phoneCodeLength = 6;

/** Whether this is a whole code, ready to check. */
export const isPhoneCode = (code: string): boolean => /^[0-9]{6}$/u.test(code);
