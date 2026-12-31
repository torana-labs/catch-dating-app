import {useEffect, useId, useReducer, useRef, useState, type FormEvent} from "react";
import {skipToken, useMutation, useQuery, useQueryClient} from "@tanstack/react-query";
import {beginPublicEventPhoneVerification, watchGuestEventDocuments,
  watchPublicFormAuthState, signOutGuestUser, type User, type PublicEventPhoneVerification} from "../../../shared/firebase/firebase";
import {guestEventCopy as copy} from "../../../content/events";
import {activeCommunityMemberships, guestEventState, nextGuestEventChangeMillis, parseEventGuestEntry,
  parseGuestEventStatus, type GuestEventSources} from "../model/guestEventState";
import {catchPhoneE164} from "@catch/web-ui/phone";
import {activePhoneCountry} from "@content/markets";
import {useCatchResendCooldown} from "@catch/web-ui";
import {phoneCodeProblem} from "@catch/web-data/errors";
import {isPhoneCode, phoneCodeCopy, phoneCodeResendSeconds} from "@content/phoneField";
import {guestErrorText} from "../../../shared/errors/guestErrorText";

type GuestEventFeed = {phase: "waiting"} | {phase: "ready"; sources: GuestEventSources} | {phase: "failed"};
const waiting: GuestEventFeed = {phase: "waiting"};

/**
 * Identity changes clear private projections. The guest's step comes from
 * listeners on the event's guest entry, their own row and their booking
 * facts, so it follows every change without a refresh; reading never
 * charges or admits.
 */
export function useGuestEventController(eventId: string) {
  const [user, setUser] = useState<User | null | undefined>();
  const [phone, setPhone] = useState("");
  const [code, setCode] = useState("");
  const [codeSent, setCodeSent] = useState(false);
  const [message, setMessage] = useState("");
  const challenge = useRef<PublicEventPhoneVerification | null>(null);
  const scope = useRef({epoch: 0, mounted: false, uid: ""});
  const cache = useQueryClient();
  const recaptchaId = `guest-${useId().replace(/[^a-zA-Z0-9_-]/gu, "")}`;
  const mutation = useMutation({retry: false, gcTime: 0,
    mutationFn: (action: () => Promise<void>) => action()});
  const reset = mutation.reset;
  const busy = useRef(false);
  const {resendIn, start: startCooldown, clear: clearCooldown} = useCatchResendCooldown(phoneCodeResendSeconds);
  useEffect(() => {
    scope.current.mounted = true;
    const stop = watchPublicFormAuthState((next) => {
      const uid = next?.phoneNumber ? next.uid : "";
      if (scope.current.uid !== uid) {
        cache.removeQueries({queryKey: ["guest-event", eventId, scope.current.uid]});
        scope.current.epoch++;
        scope.current.uid = uid;
        challenge.current?.clear(); challenge.current = null;
        setCode(""); setCodeSent(false); setMessage(""); clearCooldown(); reset();
      }
      setUser(next);
    });
    return () => {
      scope.current = {...scope.current, mounted: false, epoch: scope.current.epoch + 1};
      challenge.current?.clear(); stop();
      cache.removeQueries({queryKey: ["guest-event", eventId]});
    };
  }, [cache, eventId, reset, clearCooldown]);
  const uid = user?.phoneNumber ? user.uid : "";
  const queryKey = ["guest-event", eventId, uid];
  const [attempt, retry] = useReducer((value: number) => value + 1, 0);
  const {data: feed = waiting} = useQuery<GuestEventFeed>({queryKey, queryFn: skipToken, gcTime: 0, initialData: waiting});
  useEffect(() => {
    if (!uid) return;
    let active = true;
    let stop: (() => void) | undefined;
    const key = ["guest-event", eventId, uid];
    cache.setQueryData(key, waiting);
    const failed = () => { if (active) cache.setQueryData<GuestEventFeed>(key, {phase: "failed"}); };
    watchGuestEventDocuments(eventId, uid, (documents) => {
      if (!active) return;
      const sources: GuestEventSources = {
        entry: parseEventGuestEntry(documents.entry),
        status: parseGuestEventStatus(documents.status, uid),
        activeMemberOf: activeCommunityMemberships(documents.bookingFacts),
      };
      const ready: GuestEventFeed = {phase: "ready", sources};
      cache.setQueryData(key, ready);
    }, failed).then((next) => {
      if (active) stop = next; else next();
    }).catch(failed);
    return () => { active = false; stop?.(); };
  }, [attempt, cache, eventId, uid]);
  // The step changes by itself when the event starts or an offer expires.
  const [now, setNow] = useState(() => Date.now());
  const sources = feed.phase === "ready" ? feed.sources : null;
  useEffect(() => {
    const next = sources ? nextGuestEventChangeMillis(sources, now) : null;
    if (next === null) return;
    const timer = setTimeout(() => setNow(Date.now()),
      Math.min(Math.max(0, next - Date.now() + 50), 2_147_483_647));
    return () => clearTimeout(timer);
  }, [sources, now]);
  const viewer = sources ? guestEventState(sources, eventId, now) : null;
  function submit(event: FormEvent) {
    event.preventDefault();
    return run(false);
  }
  /** Sends another code to the same number, once the wait is over. */
  function resendCode() {
    return resendIn > 0 ? Promise.resolve() : run(true);
  }
  function dropChallenge() {challenge.current?.clear(); challenge.current = null;}
  async function run(resend: boolean) {
    if (busy.current) return;
    busy.current = true;
    const epoch = scope.current.epoch;
    const current = () => scope.current.mounted && scope.current.epoch === epoch;
    setMessage("");
    try {
      await mutation.mutateAsync(async () => {
        if (resend || !codeSent) {
          const normalized = catchPhoneE164(phone, activePhoneCountry);
          if (!normalized) throw new Error(copy.invalidPhone);
          // The code already sent keeps working until the next one is on its way.
          const next = await beginPublicEventPhoneVerification(normalized, recaptchaId);
          if (!current()) { next.clear(); return; }
          dropChallenge();
          challenge.current = next;
          setCodeSent(true); setCode(""); startCooldown();
        } else {
          if (!isPhoneCode(code)) throw new Error(phoneCodeCopy.malformedCode);
          if (!challenge.current) throw new Error(phoneCodeCopy.verificationExpired);
          await challenge.current.confirm(code);
          // The shared auth observer owns the transition and next account read.
        }
      });
    } catch (error) {
      const generic = codeSent && !resend ? copy.invalidCode : copy.verificationFailed;
      if (!current()) return;
      // An expired code can't be tried again: Resend is offered at once.
      if (phoneCodeProblem(error) === "verificationExpired") {dropChallenge(); setCode(""); clearCooldown();}
      setMessage(guestErrorText(error, {...copy, unavailable: generic, generic}));
    } finally {busy.current = false;}
  }
  return {user, phone, setPhone, code, setCode, codeSent, submit, resendCode, resendIn, message,
    pending: mutation.isPending, recaptchaId,
    viewer: viewer ? {guest: viewer} : null,
    loading: user === undefined || Boolean(uid) && feed.phase === "waiting",
    changePhone: () => {
      if (busy.current) return;
      scope.current.epoch++;
      dropChallenge();
      setCode(""); setCodeSent(false); setMessage(""); clearCooldown(); reset();
    },
    changeAccount: () => signOutGuestUser().catch(() => setMessage(copy.verificationFailed)),
    error: feed.phase === "failed", refresh: retry};
}
