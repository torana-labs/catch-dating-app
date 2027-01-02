import {missingProfileFields} from "../../../shared/contracts/generated/profileRequirements";
import {accountCopy} from "../../../content/account";
import {useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {useEffect, useEffectEvent, useId, useRef, useState, type FormEvent} from "react";
import {beginWebsiteAccountPhoneVerification, manageWebsiteAccount,
  watchWebsiteAccountAuthState, type PublicEventPhoneVerification, type User, type WebsiteAccount} from "../../../shared/firebase/firebase";
import type {FormStatus} from "../../../shared/forms/types";
import {catchPhoneE164} from "@catch/web-ui/phone";
import {useCatchResendCooldown} from "@catch/web-ui";
import {errorCode, phoneCodeProblem} from "@catch/web-data/errors";
import {activePhoneCountry} from "@content/markets";
import {isPhoneCode, phoneCodeCopy, phoneCodeResendSeconds} from "@content/phoneField";
import {useOwnAccountRows, type OwnAccountSections} from "./useOwnAccountRows";

/** An account page section: messages come from the account read, the rest from the guest's own rows. */
export type AccountSection = "plans" | "following" | "reviews" | "messages";
/** The account with whichever sections were asked for. */
export type AccountView = WebsiteAccount & Partial<OwnAccountSections>;

/** Private account data is keyed by UID and discarded when its observer leaves. */
export function useWebsiteAccountController(scope: {organizerId?: string; eventId?: string;
  /** The account page's own-record reads; other callers read identity only. */
  sections?: readonly AccountSection[];} = {}) {
  const {organizerId, eventId, sections} = scope;
  // Organizer messaging permissions are summarized by the account read; the
  // guest's own rows come from listeners.
  const readsMessages = sections?.includes("messages") ?? false;
  const listens = sections?.some((section) => section !== "messages") ?? false;
  const id = useId();
  const queryClient = useQueryClient();
  const recaptchaId = `account-${id.replace(/:/gu, "")}`;
  const [identity, setIdentity] = useState<{user: User | null; loaded: boolean}>({user: null, loaded: false});
  const live = useRef({uid: null as string | null, epoch: 0, mounted: false});
  const challenge = useRef<PublicEventPhoneVerification | null>(null);
  const busy = useRef(false);
  const [displayName, setDisplayName] = useState("");
  const [phoneNumber, setPhoneNumber] = useState("");
  const [dateOfBirth, setDateOfBirth] = useState<string | null>(null);
  const [code, setCode] = useState("");
  const [stage, setStage] = useState<"details" | "code">("details");
  const [status, setStatus] = useState<FormStatus>({message: "", tone: ""});
  const {resendIn, start: startCooldown, clear: clearCooldown} = useCatchResendCooldown(phoneCodeResendSeconds);
  const mutation = useMutation({retry: false, gcTime: 0,
    mutationFn: (action: () => Promise<void>) => action()});
  useEffect(() => {
    live.current.mounted = true;
    const stop = watchWebsiteAccountAuthState((user) => {
      const previous = live.current.uid;
      if (previous !== (user?.uid ?? null)) {
        live.current.epoch++;
        // Keep the entered details across this form's own first OTP sign-in.
        if (previous !== null) {
          setDisplayName(""); setDateOfBirth(null); setCode(""); setStage("details");
          challenge.current?.clear(); challenge.current = null;
          setStatus({message: "", tone: ""});
        }
      }
      live.current.uid = user?.uid ?? null;
      setIdentity({user, loaded: true});
      if (user?.phoneNumber) setPhoneNumber(user.phoneNumber);
      else if (previous !== null) setPhoneNumber("");
    });
    return () => {live.current = {...live.current, mounted: false, epoch: live.current.epoch + 1}; challenge.current?.clear(); stop();};
  }, []);
  const uid = identity.user?.uid ?? null;
  const query = useQuery({queryKey: ["website-account", uid, organizerId ?? null, eventId ?? null, readsMessages],
    enabled: Boolean(uid), gcTime: 0, staleTime: 0, retry: false,
    queryFn: () => manageWebsiteAccount({action: "read", ...(organizerId ? {organizerId} : {}), ...(eventId ? {eventId} : {}),
      ...(readsMessages ? {sections: ["messages" as const]} : {})})});
  const rows = useOwnAccountRows(uid, listens);
  const read = uid && !query.error && query.data?.uid === uid ? query.data : undefined;
  const account: AccountView | undefined = read && (!listens || rows.sections) ? {...read, ...rows.sections} : undefined;
  const rowsError = listens ? rows.error : null;
  const ready = Boolean(account?.accountReady && (!account.eventAge || account.eventAge.eligible));
  // Every read rebuilds `account`; only a new person or a saved change may replace what is typed.
  // A new account has neither yet, so it clears nothing: its answer may come after the typing.
  const showSavedDetails = useEffectEvent(() => {
    if (account?.displayName) setDisplayName(account.displayName);
    if (account?.dateOfBirth) setDateOfBirth(account.dateOfBirth);
  });
  useEffect(() => {showSavedDetails();}, [account?.uid, account?.profileRevision]);

  function dropChallenge() {challenge.current?.clear(); challenge.current = null;}
  /** Back to the details to change the number; everything typed stays. */
  function restartVerification() {
    if (busy.current) return;
    dropChallenge();
    setCode(""); setStage("details"); setStatus({message: "", tone: ""}); clearCooldown();
  }
  function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    return submit(false);
  }
  /** Sends another code to the same number, once the wait is over. */
  function resendCode() {
    return resendIn > 0 ? Promise.resolve() : submit(true);
  }
  async function submit(resend: boolean) {
    if (busy.current) return;
    const name = displayName.trim();
    const phone = catchPhoneE164(phoneNumber, activePhoneCountry) ?? "";
    const missing = missingProfileFields("account", (field) =>
      field === "name" ? Boolean(name) : field === "phoneNumber" ? phone !== "" : false);
    if (missing.length > 0) {
      setStatus({message: accountCopy.invalidDetails, tone: "is-error"}); return;
    }
    if (account?.eventAge?.needsDateOfBirth && !dateOfBirth) {
      setStatus({message: accountCopy.requiredBirth, tone: "is-error"}); return;
    }
    if (stage === "code" && !resend && !isPhoneCode(code)) {
      setStatus({message: phoneCodeCopy.malformedCode, tone: "is-error"}); return;
    }
    let epoch = live.current.epoch;
    const current = () => live.current.mounted && live.current.epoch === epoch;
    busy.current = true;
    setStatus({message: "", tone: ""});
    await mutation.mutateAsync(async () => {
      try {
        if (resend || !identity.user?.phoneNumber && stage === "details") {
          // The code already sent keeps working until the next one is on its way.
          const next = await beginWebsiteAccountPhoneVerification(phone, recaptchaId);
          if (!current()) {next.clear(); return;}
          dropChallenge();
          challenge.current = next; setStage("code"); setCode(""); startCooldown();
          setStatus({message: accountCopy.codeSent, tone: "is-success"}); return;
        }
        let accountUid = live.current.uid;
        if (stage === "code") {
          if (!challenge.current) {setStatus({message: phoneCodeCopy.verificationExpired, tone: "is-error"}); return;};
          const user = await challenge.current.confirm(code);
          if (!live.current.mounted || (live.current.uid && live.current.uid !== user.uid) || user.phoneNumber !== phone) return;
          accountUid = user.uid;
          epoch = live.current.epoch;
          // The code is used up. If the account can't be read or saved now, Continue tries again without one.
          dropChallenge(); setStage("details"); setCode(""); clearCooldown();
        }
        if (!accountUid || !current()) return;
        const requestScope = {...(organizerId ? {organizerId} : {}), ...(eventId ? {eventId} : {})};
        const latest = await manageWebsiteAccount({action: "read", ...requestScope});
        if (!current() || latest.uid !== accountUid) return;
        await manageWebsiteAccount({action: "complete", ...requestScope,
          displayName: latest.displayName || name, expectedUid: accountUid, expectedProfileRevision: latest.profileRevision,
          ...(!latest.dateOfBirth && dateOfBirth ? {dateOfBirth} : {})});
        if (!current()) return;
        await queryClient.invalidateQueries({queryKey: ["website-account", accountUid]});
      } catch (error) {
        if (!current()) return;
        // An expired code can't be tried again: Resend is offered at once.
        if (phoneCodeProblem(error) === "verificationExpired") {dropChallenge(); setCode(""); clearCooldown();}
        setStatus({message: accountError(error), tone: "is-error"});
      } finally {busy.current = false;}
    });
  }
  return {id, uid, account, ready, loading: !identity.loaded || Boolean(uid && (query.isPending ||
      (listens && !rows.sections && !rowsError))),
    pending: mutation.isPending, status: query.error || rowsError ?
      {message: accountError(query.error ?? rowsError), tone: "is-error" as const} : status,
    displayName, setDisplayName, phoneNumber, setPhoneNumber, dateOfBirth, setDateOfBirth,
    code, setCode, stage, recaptchaId, verified: Boolean(identity.user?.phoneNumber),
    ageRequired: Boolean(account?.eventAge?.needsDateOfBirth),
    ageIneligible: Boolean(account?.eventAge && !account.eventAge.needsDateOfBirth && !account.eventAge.eligible),
    handleSubmit, restartVerification, resendIn, resendCode, refresh: query.refetch};
}
export type WebsiteAccountController = ReturnType<typeof useWebsiteAccountController>;
function accountError(error: unknown): string {
  const problem = phoneCodeProblem(error);
  if (problem) return phoneCodeCopy[problem];
  return errorCode(error) === "functions/aborted" ? accountCopy.accountChanged : accountCopy.failed;
}
