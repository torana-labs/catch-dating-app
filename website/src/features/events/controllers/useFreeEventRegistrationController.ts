import {useMutation} from "@tanstack/react-query";
import {type FormEvent, useEffect, useId, useRef, useState} from "react";
import {eventDetailCopy} from "../../../content/events";
import {beginPublicEventPhoneVerification, registerPublicEvent,
  watchPublicFormAuthState, type User, type PublicEventPhoneVerification} from "../../../shared/firebase/firebase";
import type {FormStatus as FormStatusModel} from "../../../shared/forms/types";
import {guestErrorText} from "../../../shared/errors/guestErrorText";
import {phoneCodeProblem} from "@catch/web-data/errors";
import {useCatchResendCooldown} from "@catch/web-ui";
import {isPhoneCode, phoneCodeResendSeconds} from "@content/phoneField";
import {eventInviteToken} from "../../../shared/eventInviteAttribution";
import {catchPhoneE164} from "@catch/web-ui/phone";
import {activePhoneCountry} from "@content/markets";
import {bookingEmailCopy} from "@content/bookingEmail";
import {bookingEmail} from "../model/bookingEmail";

export function useFreeEventRegistrationController(eventId: string, inviteTokenOverride?: string | null, initialDisplayName = "") {
  const reactId = useId();
  const recaptchaContainerId = `event-registration-recaptcha-${reactId.replace(/:/gu, "")}`;
  const verificationRef = useRef<PublicEventPhoneVerification | null>(null);
  const identity = useRef<{user: User | null; epoch: number; mounted: boolean}>({user: null, epoch: 0, mounted: false});
  const [verified, setVerified] = useState(false);
  const [displayName, setDisplayName] = useState(initialDisplayName);
  const [email, setEmail] = useState("");
  /** The account already has a proven address, so its emails have somewhere to go. */
  const [emailKnown, setEmailKnown] = useState(false);
  const [phoneNumber, setPhoneNumber] = useState("");
  const [code, setCode] = useState("");
  const [whatsappUpdates, setWhatsappUpdates] = useState(false);
  const [smsUpdates, setSmsUpdates] = useState(false);
  const [stage, setStage] = useState<"details" | "code" | "success">("details");
  const [registeredScope, setRegisteredScope] = useState<{eventId: string; attendeeId: string} | null>(null);
  // The request in flight, so one that an account change overtook never frees the next.
  const busy = useRef<object | null>(null);
  const {resendIn, start: startCooldown, clear: clearCooldown} = useCatchResendCooldown(phoneCodeResendSeconds);
  const {mutateAsync, isPending: pending, reset} = useMutation({retry: false, gcTime: 0,
    mutationFn: (action: () => Promise<void>) => action()});
  const [status, setStatus] = useState<FormStatusModel>({message: "", tone: ""});
  const copy = eventDetailCopy.hero.webRegistration;
  const inviteToken = inviteTokenOverride ?? eventInviteToken();

  useEffect(() => {
    identity.current.mounted = true;
    const stop = watchPublicFormAuthState((user) => {
      const previous = identity.current.user;
      if (previous?.uid === user?.uid && previous?.phoneNumber === user?.phoneNumber) return;
      identity.current.user = user;
      identity.current.epoch++;
      setVerified(Boolean(user?.phoneNumber));
      setPhoneNumber(user?.phoneNumber ?? "");
      setEmailKnown(Boolean(user?.emailVerified && user.email));
      setRegisteredScope(null);
      setStatus({message: "", tone: ""});
      setStage("details");
      setCode("");
      clearCooldown();
      // This form's own first sign-in happens while its code is being checked:
      // the booking goes straight on, so the form stays busy until it answers.
      if (previous || !busy.current) {
        busy.current = null;
        reset();
      }
      // OTP sign-in may finish while confirm() is awaiting. Keep its challenge
      // until that continuation can check the exact returned account.
      if (previous) {
        verificationRef.current?.clear();
        verificationRef.current = null;
        setDisplayName("");
        setEmail("");
        setWhatsappUpdates(false);
        setSmsUpdates(false);
      }
    });
    return () => {
      identity.current = {...identity.current, mounted: false, epoch: identity.current.epoch + 1};
      verificationRef.current?.clear();
      stop();
    };
  }, [reset, clearCooldown]);
  function dropVerification() {
    verificationRef.current?.clear();
    verificationRef.current = null;
  }
  function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    return submit(false);
  }
  /** Sends another code to the same number, once the wait is over. */
  function resendCode() {
    return resendIn > 0 ? Promise.resolve() : submit(true);
  }
  /** Back to the details to change the number; everything typed stays. */
  function changePhone() {
    if (busy.current) return;
    dropVerification();
    setCode(""); setStage("details"); setStatus({message: "", tone: ""}); clearCooldown();
  }
  async function submit(resend: boolean) {
    if (busy.current || stage === "success") return;
    const name = displayName.trim();
    const phone = catchPhoneE164(phoneNumber, activePhoneCountry) ?? "";
    if (name.length < 1) {
      setStatus({message: copy.missingName, tone: "is-error"});
      return;
    }
    if (!phone) {
      setStatus({message: copy.invalidPhone, tone: "is-error"});
      return;
    }
    const updatesTo = emailKnown ? undefined : bookingEmail(email);
    if (updatesTo === null) {
      setStatus({message: bookingEmailCopy.invalid, tone: "is-error"});
      return;
    }
    if (stage === "code" && !resend && !isPhoneCode(code)) {
      setStatus({message: copy.invalidCode, tone: "is-error"});
      return;
    }

    let epoch = identity.current.epoch;
    const current = () => identity.current.mounted && epoch === identity.current.epoch;
    const request = {};
    busy.current = request;
    setStatus({message: "", tone: ""});
    await mutateAsync(async () => {
    try {
      if (resend || stage === "details" && !identity.current.user?.phoneNumber) {
        // The code already sent keeps working until the next one is on its way.
        const next = await beginPublicEventPhoneVerification(
          phone,
          recaptchaContainerId
        );
        if (!current()) { next.clear(); return; }
        dropVerification();
        verificationRef.current = next;
        setStage("code");
        setCode("");
        startCooldown();
        setStatus({message: copy.codeSent, tone: "is-success"});
        return;
      }
      if (stage === "code") {
        const verification = verificationRef.current;
        if (!verification) {
          setStatus({message: copy.verificationExpired, tone: "is-error"});
          return;
        }
        const user = await verification.confirm(code);
        if (!identity.current.mounted ||
            epoch !== identity.current.epoch && identity.current.user?.uid !== user.uid ||
            identity.current.user && identity.current.user.uid !== user.uid ||
            user.phoneNumber !== phone) return;
        identity.current.user = user;
        epoch = identity.current.epoch;
      }
      if (!current() || !identity.current.user?.phoneNumber) return;
      const response = await registerPublicEvent({
        eventId,
        displayName: name,
        ...(updatesTo ? {email: updatesTo} : {}),
        organizerUpdates: {
          whatsapp: whatsappUpdates,
          sms: smsUpdates,
          termsVersion: "organizer-updates-v1",
        },
        inviteToken,
      });
      if (!current()) return;
      dropVerification();
      setStage("success");
      setRegisteredScope(response.status === "waitlisted" ? null :
        {eventId: response.eventId, attendeeId: response.attendeeId});
      setStatus({
        message: response.status === "alreadyRegistered" ?
          copy.alreadyRegistered : response.status === "waitlisted" ?
            copy.waitlisted : copy.success,
        tone: "is-success",
      });
    } catch (error) {
      if (!current()) return;
      // An expired code can't be tried again: Resend is offered at once.
      if (phoneCodeProblem(error) === "verificationExpired") {
        dropVerification();
        setCode("");
        clearCooldown();
      }
      setStatus({message: registrationError(error), tone: "is-error"});
    } finally {
      if (busy.current === request) busy.current = null;
    }
    });
  }

  return {reactId, recaptchaContainerId, displayName, setDisplayName,
    email, setEmail, emailKnown, phoneNumber, setPhoneNumber, code, setCode, whatsappUpdates, setWhatsappUpdates,
    smsUpdates, setSmsUpdates, stage, registeredScope, pending, status,
    verified, handleSubmit, changePhone, resendCode, resendIn};
}

function registrationError(error: unknown): string {
  const copy = eventDetailCopy.hero.webRegistration;
  return guestErrorText(error, {...copy, unavailable: copy.eventUnavailable, generic: copy.genericError});
}
