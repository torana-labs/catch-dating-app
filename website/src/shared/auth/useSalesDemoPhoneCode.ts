import {useRef} from "react";
import {useCatchPhoneCode} from "@catch/web-ui";
import {catchPhoneE164} from "@catch/web-ui/phone";
import {phoneCodeProblem} from "@catch/web-data/errors";
import {activePhoneCountry} from "@content/markets";
import {phoneCodeCopy, phoneCodeResendSeconds} from "@content/phoneField";
import {claimAccountLinkingErrorMessage} from "./claimAccountLinking";
import type {SalesDemoAuth, SalesDemoPhoneChallenge} from "./salesDemoAuth";

/** The shared phone-and-code step's state for a sales demo page, with the page's words for each failure. */
export function useSalesDemoPhoneCode(auth: SalesDemoAuth, recaptchaId: string, failed: {send: string; verify: string}) {
  const challenge = useRef<SalesDemoPhoneChallenge | null>(null);
  const drop = () => {challenge.current?.clear(); challenge.current = null;};
  return useCatchPhoneCode({
    normalize: (typed) => catchPhoneE164(typed, activePhoneCountry),
    send: async (phone) => {
      const next = await auth.beginPhone(phone, recaptchaId);
      drop();
      challenge.current = next;
    },
    verify: async (code) => {
      if (!challenge.current) throw new Error(phoneCodeCopy.verificationExpired);
      await challenge.current.confirm(code);
    },
    drop,
    explain: (error, step) => {
      const problem = phoneCodeProblem(error);
      return problem ? phoneCodeCopy[problem] : claimAccountLinkingErrorMessage(error, failed[step]);
    },
    isExpired: (error) => phoneCodeProblem(error) === "verificationExpired",
    invalidPhone: phoneCodeCopy.invalidPhone,
    malformedCode: phoneCodeCopy.malformedCode,
    resendSeconds: phoneCodeResendSeconds,
  });
}
