import {useMutation} from "@tanstack/react-query";
import {useEffect, useId, useRef, useState, type FormEvent} from "react";
import {signInCopy} from "../../../content/account";
import type {FormStatus} from "../../../shared/forms/types";
import type {PublicEventPhoneVerification} from "../../../shared/firebase/firebase";
import {interpolateContent as fill} from "@content/interpolate";
import {signedInHintKey, writeLocal} from "../model/signInModel";
import {catchPhoneE164} from "@catch/web-ui/phone";
import {useCatchResendCooldown} from "@catch/web-ui";
import {phoneCodeProblem} from "@catch/web-data/errors";
import {activePhoneCountry} from "@content/markets";
import {isPhoneCode, phoneCodeCopy, phoneCodeResendSeconds} from "@content/phoneField";
import {useSignInClient} from "../model/signInClientContext";
import {reportSignInFailure, type SignInStep} from "../model/signInFailure";

export type SignInStage = "start" | "code";
export {phoneCodeResendSeconds as signInResendCooldownSeconds} from "@content/phoneField";
const quiet: FormStatus = {message: "", tone: ""};

/**
 * The one sign-in sheet's state, as in the apps: a phone number, then a
 * six-digit code. It signs in to, or links the phone to, the same Firebase
 * UID the apps use; there are no passwords. Firebase loads only when a code
 * is sent (`useSignInClient`). The number stays until sign-in finishes, so
 * closing and reopening keeps the draft.
 */
export function useSignInSheetController({onSignedIn}: {onSignedIn?: () => void} = {}) {
  const id = useId();
  const client = useSignInClient();
  const recaptchaId = `sign-in-${id.replace(/:/gu, "")}`;
  const [stage, setStage] = useState<SignInStage>("start");
  const [phone, setPhone] = useState("");
  const [code, setCode] = useState("");
  const [status, setStatus] = useState<FormStatus>(quiet);
  const {resendIn, start: startCooldown, clear: clearCooldown} = useCatchResendCooldown(phoneCodeResendSeconds);
  const mutation = useMutation({retry: false, gcTime: 0, mutationFn: (work: () => Promise<void>) => work()});
  const pending = mutation.isPending;
  const challenge = useRef<PublicEventPhoneVerification | null>(null);
  const mounted = useRef(true);
  const busy = useRef(false);
  useEffect(() => {
    mounted.current = true;
    return () => {mounted.current = false; challenge.current?.clear(); challenge.current = null;};
  }, []);

  async function run(step: SignInStep, work: () => Promise<void>) {
    if (busy.current) return;
    busy.current = true;
    setStatus(quiet);
    try {await mutation.mutateAsync(work);} catch (error) {
      reportSignInFailure(step, error);
      if (!mounted.current) return;
      setStatus({message: signInError(error), tone: "is-error"});
      // An expired code can't be tried again: Resend is offered at once.
      if (phoneCodeProblem(error) === "verificationExpired") {dropChallenge(); setCode(""); clearCooldown();}
    } finally {busy.current = false;}
  }
  function dropChallenge() {challenge.current?.clear(); challenge.current = null;}
  function signedIn() {
    writeLocal(signedInHintKey, "1");
    dropChallenge(); clearCooldown();
    setStage("start"); setCode(""); setStatus(quiet);
    onSignedIn?.();
  }
  function changePhone() {
    if (busy.current) return;
    dropChallenge();
    setCode(""); setStage("start"); setStatus(quiet); clearCooldown();
  }
  async function sendCode(event?: FormEvent) {
    event?.preventDefault();
    const number = catchPhoneE164(phone, activePhoneCountry);
    if (!number) {setStatus({message: phoneCodeCopy.invalidPhone, tone: "is-error"}); return;}
    await run("send-code", async () => {
      // The code already sent keeps working until the next one is on its way.
      const next = await client.beginPhoneVerification(number, recaptchaId);
      if (!mounted.current) {next.clear(); return;}
      dropChallenge();
      challenge.current = next; setStage("code"); setCode(""); startCooldown();
      setStatus({message: fill(signInCopy.codeSent, {phone: number}), tone: "is-success"});
    });
  }
  async function verify(event?: FormEvent) {
    event?.preventDefault();
    if (!isPhoneCode(code)) {setStatus({message: phoneCodeCopy.malformedCode, tone: "is-error"}); return;}
    await run("verify", async () => {
      if (!challenge.current) throw new Error(phoneCodeCopy.verificationExpired);
      await challenge.current.confirm(code);
      if (mounted.current) signedIn();
    });
  }
  function reset() {changePhone();}

  return {recaptchaId, stage, phone, setPhone, code, setCode: (value: string) => setCode(value.replace(/\D/gu, "").slice(0, 6)),
    status, pending, sendCode, verify, changePhone, reset,
    /** Seconds until "Resend code" is offered on the code step; 0 once it is. */
    resendIn,
    resend: () => resendIn > 0 ? Promise.resolve() : sendCode()};
}
export type SignInSheetController = ReturnType<typeof useSignInSheetController>;

function signInError(error: unknown): string {
  const problem = phoneCodeProblem(error);
  if (problem) return phoneCodeCopy[problem];
  // The account-linking boundary explains its own refusals in plain words.
  if (error instanceof Error && !("code" in error) && error.message) return error.message;
  return signInCopy.failed;
}
