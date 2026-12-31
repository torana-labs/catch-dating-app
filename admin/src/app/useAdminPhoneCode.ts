import {useCatchPhoneCode} from "@catch/web-ui";
import {phoneCodeProblem} from "@catch/web-data/errors";
import {phoneCodeCopy, phoneCodeResendSeconds} from "@catch/web-data/phone";
import {confirmPhoneSignInCode, requestPhoneSignInCode, resetPhoneSignIn} from "../shared/api/firebase";
import {errorText} from "../shared/errors/errorText";

const failed = {
  send: "The code was not sent. Check the phone number and try again.",
  verify: "That code was not accepted. Check it, or ask for a new one.",
};

const words = {...phoneCodeCopy, phone: "Phone number", phoneHint: "90000 00000", code: "Verification code",
  changeNumber: "Use another phone", changeNumberLabel: "Use another phone"};

/** Admin's phone sign-in on the shared phone-and-code step: `field` and `copy` spread onto CatchPhoneCodeStep. */
export function useAdminPhoneCode() {
  const {field, reset} = useCatchPhoneCode({
    // The check's country metadata loads here, off the initial bundle.
    normalize: async (typed) => (await import("@catch/web-ui/phone")).catchPhoneE164(typed, "IN"),
    send: requestPhoneSignInCode,
    verify: confirmPhoneSignInCode,
    drop: resetPhoneSignIn,
    explain: (error, step) => {
      const problem = phoneCodeProblem(error);
      return problem ? phoneCodeCopy[problem] : errorText(error, failed[step]);
    },
    isExpired: (error) => phoneCodeProblem(error) === "verificationExpired",
    invalidPhone: phoneCodeCopy.invalidPhone,
    malformedCode: phoneCodeCopy.malformedCode,
    resendSeconds: phoneCodeResendSeconds,
  });
  return {
    field: {...field, countryCode: "IN" as const, recaptchaId: "admin-phone-recaptcha",
      copy: {...words, send: field.pending ? "Sending code" : "Send verification code",
        verify: field.pending ? "Verifying" : "Verify and sign in"}},
    reset,
  };
}
