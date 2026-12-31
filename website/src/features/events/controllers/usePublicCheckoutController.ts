import {canPay, hostedPaymentPage, openHostedPaymentPage, openSdkCheckout, sdkCheckoutAction} from "../../../shared/payments/nextAction";
import {
  useCallback,
  useEffect,
  useEffectEvent,
  useId,
  useRef,
  useState,
  type FormEvent,
} from "react";
import { useMutation } from "@tanstack/react-query";
import {
  beginPublicEventPhoneVerification,
  managePublicEventCheckout,
  signOutGuestUser,
  watchPublicFormAuthState,
  type User,
} from "../../../shared/firebase/firebase";
import { eventOfferCopy } from "../../../content/eventOffer";
import { guestEventCopy, publicCheckoutCopy } from "../../../content/events";
import { publicCheckoutFlowCopy } from "../../../content/publicCheckout";
import { interpolateContent as fill } from "@content/interpolate";
import {guestErrorText} from "../../../shared/errors/guestErrorText";
import type { FormStatus } from "../../../shared/forms/types";
import type { ManagePublicEventCheckoutCallablePayload as Command } from "../../../shared/contracts/generated/managePublicEventCheckoutCallablePayload";
import { currentCheckoutAdContext } from "../../../shared/analytics/adContext";
import { trackBookingConfirmed, trackCheckoutOpened } from "../../../shared/analytics/analytics";
import {
  assertPublicCheckoutResponse,
  quoteRefusedAsChanged,
  type PublicQuote,
  type PublicPayment,
  type PublicAdmission,
  type PublicEventDetails,
} from "../model/publicCheckoutModel";
import {
  clampPlaces,
  guestNameValid,
  guestNamesRefused,
  normalizeGuestName,
  notEnoughPlacesLeft,
  resizeGuestNames,
} from "../model/checkoutPlaces";
import {bookingEmail} from "../model/bookingEmail";
import {bookingEmailCopy} from "@content/bookingEmail";
import {useCatchResendCooldown} from "@catch/web-ui";
import {phoneCodeProblem} from "@catch/web-data/errors";
import {isPhoneCode, phoneCodeCopy, phoneCodeResendSeconds} from "@content/phoneField";
import {catchPhoneE164} from "@catch/web-ui/phone";
import {activeMarket, activePhoneCountry} from "@content/markets";
import {useGuardedRequest} from "../../../shared/pendingRequest";
import {paymentCurrencyCode} from "../../../shared/payments/currency";
import {formatMinorAmount} from "@content/markets/money";
import {brand} from "../../../content/brand";

type Attempt = Extract<Command, { action: "prepare" }>;
type Phase = "loading" | "phone" | "otp" | "ready" | "unavailable";
/** A quote request: one place sends no placeCount, as before multi-place booking. */
const quoteCommand = (eventId: string, places: number): Command =>
  places > 1 ? { action: "quote", eventId, placeCount: places } : { action: "quote", eventId };
const nothingPaid = () => true;
/** The message for a refusal the checkout can explain. */
function refusalMessage(error: unknown, fallback: string, beforePaying: boolean): string {
  if (organizerPaymentsNotReady(error))
    return publicCheckoutCopy.organizerPaymentsNotReady;
  const left = notEnoughPlacesLeft(error);
  if (left !== null && left > 0) {
    const copy = publicCheckoutFlowCopy.places.notEnoughPlaces;
    return left === 1 ? copy.one : fill(copy.other, { count: left });
  }
  if (guestNamesRefused(error))
    return publicCheckoutFlowCopy.places.guestNamesError;
  // Once money may have moved, the page's own words say what to do next.
  return beforePaying ?
    guestErrorText(error, { ...guestEventCopy, unavailable: fallback, generic: fallback }) : fallback;
}
/** The booking as the ad tags see it: the event, the payment record, the amount in its own currency, and places. */
export function adBooking(payment: PublicPayment) {
  return {
    eventId: payment.eventId,
    paymentId: payment.paymentId,
    amountPaise: payment.amountPaise,
    currency: adBookingCurrency(payment.currency),
    places: payment.placeCount ?? 1,
    mode: payment.mode,
  };
}
/**
 * The currency an ad conversion is counted in. A validated payment always
 * carries an ISO code; should one ever arrive without, the conversion still
 * counts, in the site's market currency, rather than being dropped, and a
 * warning says so. Paid ads optimize on these conversions.
 */
export function adBookingCurrency(currency: unknown): string {
  if (paymentCurrencyCode(currency)) return currency;
  console.warn("Ad conversion without a valid payment currency; " +
    `counting it in the site's market currency (${activeMarket.currencyCode}).`);
  return activeMarket.currencyCode;
}
/** Ad-click identifiers ride only on a new attempt; absent when there are none. */
function adContextField() {
  const adContext = currentCheckoutAdContext();
  return adContext ? { adContext } : {};
}

export function usePublicCheckoutController(
  eventId: string,
  inviteToken: string | null,
  allowNewBookings = true,
  initialPaymentId: string | null = null,
  initialDisplayName = "",
  /** The places chosen beside the start button, before signing in. */
  initialPlaces = 1,
) {
  const [phase, setPhase] = useState<Phase>("loading");
  const [user, setUser] = useState<User | null | undefined>(undefined);
  const [phone, setPhone] = useState("");
  const [code, setCode] = useState("");
  const [name, setName] = useState(initialDisplayName);
  const [email, setEmail] = useState("");
  // The account already has a proven address, so its emails have somewhere to go.
  const emailKnown = Boolean(user?.emailVerified && user.email);
  const [nameLocked, setNameLocked] = useState(false);
  // Places on this booking (1 to 4) and a name for each guest after the booker.
  const [places, setPlacesState] = useState(() => clampPlaces(initialPlaces));
  // What `load` asks a fresh quote for, without loading again on every change.
  const chosenPlaces = useRef(places);
  useEffect(() => {chosenPlaces.current = places;}, [places]);
  const [guestNames, setGuestNames] = useState<string[]>([]);
  // The places left, once a notEnoughPlaces refusal has said so.
  const [placesLeft, setPlacesLeft] = useState<number | null>(null);
  // The terms moved while the guest was booking, and the new ones are shown.
  const [requoted, setRequoted] = useState(false);
  const [quote, setQuote] = useState<PublicQuote | null>(null);
  const [payment, setPayment] = useState<PublicPayment | null>(null);
  const [previousPayment, setPreviousPayment] = useState<PublicPayment | null>(
    null,
  );
  const [admission, setAdmission] = useState<PublicAdmission | null>(null);
  // Who runs the event and where, once a payment answer has said so.
  const [eventDetails, setEventDetails] = useState<PublicEventDetails | null>(null);
  const [cancellationReview, setCancellationReview] = useState<{
    paymentId: string;
    refundAmountPaise: number;
  } | null>(null);
  const [status, setStatus] = useState<FormStatus>({ message: "", tone: "" });
  const recaptchaId = `public-checkout-${useId().replace(/[^a-zA-Z0-9_-]/gu, "")}`;
  const challenge = useRef<Awaited<
    ReturnType<typeof beginPublicEventPhoneVerification>
  > | null>(null);
  const {
    resendIn,
    start: startCooldown,
    clear: clearCooldown,
  } = useCatchResendCooldown(phoneCodeResendSeconds);
  const checkout = useRef<AbortController | null>(null);
  const scope = useRef({
    epoch: 0,
    uid: "",
    initialized: false,
    mounted: false,
  });
  const guarded = useGuardedRequest();
  const busy = useRef(false);
  const attempt = useRef<Attempt | null>(null);
  const lastTime = useRef(0);
  const current = (epoch: number) =>
    scope.current.mounted && epoch === scope.current.epoch;
  const {
    mutateAsync,
    isPending: pending,
    reset,
  } = useMutation({
    retry: false,
    gcTime: 0,
    mutationFn: (action: () => Promise<void>) => action(),
  });
  const run = useCallback(
    async (
      action: (epoch: number) => Promise<void>,
      errorMessage: string,
      beforePaying: () => boolean = () => false,
    ) => {
      if (busy.current) return;
      const epoch = scope.current.epoch;
      busy.current = true;
      try {
        await mutateAsync(() => action(epoch));
      } catch (error) {
        // The organizer cannot take payments (not connected, or Catch's
        // Razorpay access was revoked): say so honestly; nothing was charged.
        // A party larger than the places left is told how many remain.
        if (current(epoch))
          setStatus({
            message: refusalMessage(error, errorMessage, beforePaying()),
            tone: "is-error",
          });
      } finally {
        if (current(epoch)) busy.current = false;
      }
    },
    [mutateAsync],
  );
  const apply = useCallback(
    (raw: unknown, epoch: number, expectedId?: string) => {
      const value = assertPublicCheckoutResponse(raw, eventId, expectedId);
      if (!current(epoch) || value.serverTimeMillis < lastTime.current)
        return null;
      lastTime.current = value.serverTimeMillis;
      setQuote(value.quote);
      setPayment(value.payment);
      setAdmission(value.admission);
      if (value.eventDetails) setEventDetails(value.eventDetails);
      setStatus({ message: "", tone: "" });
      return value;
    },
    [eventId],
  );
  // The page's name for this person may arrive after the listener starts.
  const restoreName = useEffectEvent(() => setName(initialDisplayName));
  const restorePlaces = useEffectEvent(() => setPlacesState(clampPlaces(initialPlaces)));
  useEffect(() => {
    scope.current.mounted = true;
    scope.current.initialized = false;
    const stop = watchPublicFormAuthState((next) => {
      const uid = next?.phoneNumber ? next.uid : "";
      if (scope.current.initialized && scope.current.uid === uid) return;
      scope.current.epoch++;
      scope.current.uid = uid;
      scope.current.initialized = true;
      busy.current = false;
      attempt.current = null;
      lastTime.current = 0;
      challenge.current?.clear();
      challenge.current = null;
      checkout.current?.abort();
      reset();
      setQuote(null);
      setPayment(null);
      setAdmission(null);
      setCancellationReview(null);
      setPreviousPayment(null);
      restoreName();
      setEmail("");
      setNameLocked(false);
      setEventDetails(null);
      restorePlaces();
      setGuestNames([]);
      setPlacesLeft(null);
      setCode("");
      clearCooldown();
      setStatus({ message: "", tone: "" });
      setUser(uid ? next : null);
      setPhase(uid ? "loading" : "phone");
    });
    return () => {
      stop();
      scope.current = {
        ...scope.current,
        mounted: false,
        epoch: scope.current.epoch + 1,
      };
      busy.current = false;
      challenge.current?.clear();
      checkout.current?.abort();
    };
  }, [eventId, initialPaymentId, reset, clearCooldown]);
  const load = useCallback(
    (reviewCurrentTerms = false) =>
      run(async (epoch) => {
        if (!user) return;
        const found = apply(
          await managePublicEventCheckout(
            initialPaymentId
              ? {
                  action: "status",
                  paymentId: initialPaymentId,
                  callback: null,
                }
              : { action: "find", eventId },
          ),
          epoch,
          initialPaymentId ?? undefined,
        );
        if (!found || !current(epoch)) return;
        if (!found.payment && !found.admission && allowNewBookings) {
          const key = `catch-public-checkout:${JSON.stringify([user.uid, eventId])}`;
          if (reviewCurrentTerms) {
            clearJournal(key);
            attempt.current = null;
            setNameLocked(false);
          }
          // A saved attempt is quoted for its own places, so it can be replayed.
          const saved = readJournal(key);
          const parsed = saved ? (JSON.parse(saved) as Attempt) : null;
          const savedPlaces = clampPlaces(
            Number(parsed?.reviewedQuote?.placeCount ?? 1),
          );
          const requested = parsed ? savedPlaces : reviewCurrentTerms ? 1 : chosenPlaces.current;
          const result = apply(
            await managePublicEventCheckout(quoteCommand(eventId, requested)),
            epoch,
          );
          if (!result || !current(epoch)) return;
          if (!result.quote) throw new Error("Missing registration quote");
          const quoted = result.quote.placeCount ?? 1;
          setPlacesState(quoted);
          setGuestNames((names) =>
            resizeGuestNames(
              parsed && Array.isArray(parsed.guestNames) ? parsed.guestNames : names,
              quoted,
            ),
          );
          if (parsed) {
            if (typeof parsed.displayName === "string")
              setName(parsed.displayName);
            if (typeof parsed.email === "string") setEmail(parsed.email);
            setNameLocked(true);
          }
        }
        setPhase("ready");
      }, publicCheckoutCopy.unavailable, nothingPaid),
    [user, eventId, initialPaymentId, apply, run, allowNewBookings],
  );
  useEffect(() => {
    if (user) void load();
  }, [user, load]);
  const check = useCallback(
    () =>
      run(async (epoch) => {
        if (!user || !payment) return;
        apply(
          await managePublicEventCheckout({
            action: "status",
            paymentId: payment.paymentId,
            callback: null,
          }),
          epoch,
          payment.paymentId,
        );
      }, eventOfferCopy.statusError),
    [user, payment, apply, run],
  );
  useEffect(() => {
    if (
      !payment ||
      [
        "admitted",
        "cancelled",
        "refunded",
        "reviewRequired",
        "expired",
      ].includes(payment.status)
    )
      return;
    const timer = window.setInterval(() => {
      if (document.visibilityState === "visible") void check();
    }, 15_000);
    return () => window.clearInterval(timer);
  }, [payment, check]);
  // The confirmed booking: the ad tags count it once, and only for a checkout
  // this browser opened (trackCheckoutOpened below).
  useEffect(() => {
    if (payment?.status === "admitted") trackBookingConfirmed(adBooking(payment));
  }, [payment]);
  const pay = () => {
    let reserving = false;
    return run(async (epoch) => {
      if (!user || admission || (!quote && !canPay(payment))) return;
      setRequoted(false);
      let result;
      if (payment)
        result = apply(
          await managePublicEventCheckout({
            action: "status",
            paymentId: payment.paymentId,
            callback: null,
          }),
          epoch,
          payment.paymentId,
        );
      else {
        if (!name.trim()) {
          setStatus({
            message: publicCheckoutCopy.nameError,
            tone: "is-error",
          });
          return;
        }
        // An account with a proven address already has somewhere to send them.
        const updatesTo = emailKnown ? undefined : bookingEmail(email);
        if (updatesTo === null) {
          setStatus({ message: bookingEmailCopy.invalid, tone: "is-error" });
          return;
        }
        const quotedPlaces = quote?.placeCount ?? 1;
        if (
          guestNames.length !== quotedPlaces - 1 ||
          !guestNames.every(guestNameValid)
        ) {
          setStatus({
            message: publicCheckoutFlowCopy.places.guestNamesError,
            tone: "is-error",
          });
          return;
        }
        const cleanGuestNames = guestNames.map(normalizeGuestName);
        // Keep the exact attempt in this tab until the server acknowledges it.
        // A reload first finds the UID-owned ledger; the journal closes the
        // small window where a previous prepare is still reaching the server.
        const key = `catch-public-checkout:${JSON.stringify([user.uid, eventId])}`;
        if (!attempt.current) {
          const saved = readJournal(key);
          if (saved) {
            const parsed = JSON.parse(saved) as Attempt;
            assertPublicCheckoutResponse(
              {
                quote: parsed.reviewedQuote,
                payment: null,
                admission: null,
                serverTimeMillis: 1,
              },
              eventId,
            );
            if (
              parsed.action !== "prepare" ||
              parsed.eventId !== eventId ||
              typeof parsed.requestId !== "string" ||
              !/^[A-Za-z0-9_-]{8,120}$/u.test(parsed.requestId) ||
              typeof parsed.displayName !== "string" ||
              !parsed.displayName.trim() ||
              parsed.displayName.length > 120 ||
              (parsed.email !== undefined &&
                (typeof parsed.email !== "string" ||
                  bookingEmail(parsed.email) !== parsed.email)) ||
              (parsed.inviteToken !== null &&
                typeof parsed.inviteToken !== "string") ||
              (parsed.guestNames !== undefined &&
                (!Array.isArray(parsed.guestNames) ||
                  !parsed.guestNames.every(
                    (guest) => typeof guest === "string" && guestNameValid(guest),
                  )))
            )
              throw new Error("Invalid attempt journal");
            if (
              JSON.stringify(parsed.reviewedQuote) !== JSON.stringify(quote) ||
              parsed.displayName !== name.trim() ||
              parsed.email !== updatesTo ||
              JSON.stringify(parsed.guestNames ?? []) !==
                JSON.stringify(cleanGuestNames)
            ) {
              throw new Error("Review the original attempt before retrying");
            }
            attempt.current = parsed;
          } else
            attempt.current = {
              action: "prepare",
              eventId,
              requestId: crypto.randomUUID(),
              displayName: name.trim(),
              ...(updatesTo ? { email: updatesTo } : {}),
              // One place sends no names, keeping the original request hash.
              ...(cleanGuestNames.length > 0 ? { guestNames: cleanGuestNames } : {}),
              reviewedQuote: quote!,
              inviteToken,
              ...adContextField(),
            };
          writeJournal(key, JSON.stringify(attempt.current));
        }
        setNameLocked(true);
        reserving = true;
        try {
          const prepared = attempt.current;
          result = apply(await guarded(() => managePublicEventCheckout(prepared)), epoch);
        } catch (error) {
          // Refused before any hold: too few places left, the names, or a price
          // or term that moved. Nothing was reserved, so the guest may change
          // the booking and try again.
          const left = notEnoughPlacesLeft(error);
          const changed = quoteRefusedAsChanged(error);
          if (current(epoch) && (left !== null || changed || guestNamesRefused(error))) {
            clearJournal(key);
            attempt.current = null;
            setNameLocked(false);
            if (left !== null) setPlacesLeft(left);
          }
          if (changed && current(epoch)) {
            const seen = quote!.amountPaise;
            const fresh = apply(
              await managePublicEventCheckout(quoteCommand(eventId, quotedPlaces)),
              epoch,
            )?.quote;
            if (!fresh) return;
            setRequoted(true);
            setStatus({
              message: fresh.amountPaise === seen ? publicCheckoutCopy.eventChanged :
                publicCheckoutCopy.priceChanged(formatMinorAmount(fresh.amountPaise, fresh.currency)),
              tone: "is-error",
            });
            return;
          }
          throw error;
        }
        reserving = false;
        if (current(epoch) && (result?.payment || result?.admission))
          clearJournal(key);
      }
      if (!current(epoch) || !result?.payment || !canPay(result.payment)) return;
      const ready = result.payment;
      trackCheckoutOpened(adBooking(ready));
      const hosted = hostedPaymentPage(ready);
      if (hosted) {
        openHostedPaymentPage(hosted);
        return;
      }
      const sdk = sdkCheckoutAction(ready);
      if (!sdk || !ready.checkout) return;
      checkout.current = new AbortController();
      const callback = await openSdkCheckout(
        sdk,
        ready.checkout,
        brand.name,
        checkout.current.signal,
      );
      if (!current(epoch)) return;
      apply(
        await guarded(() => managePublicEventCheckout({
          action: "status",
          paymentId: ready.paymentId,
          callback,
        })),
        epoch,
        ready.paymentId,
      );
    }, eventOfferCopy.checkoutError, () => reserving);
  };
  const startAgain = () =>
    run(async (epoch) => {
      if (
        !user ||
        !payment ||
        !allowNewBookings ||
        !["expired", "refunded", "cancelled"].includes(payment.status)
      )
        return;
      const prior = apply(
        await managePublicEventCheckout({
          action: "status",
          paymentId: payment.paymentId,
          callback: null,
        }),
        epoch,
        payment.paymentId,
      )?.payment;
      if (
        !current(epoch) ||
        !prior ||
        !["expired", "refunded", "cancelled"].includes(prior.status)
      )
        return;
      const fresh = apply(
        await managePublicEventCheckout(quoteCommand(eventId, 1)),
        epoch,
      );
      if (!current(epoch) || !fresh?.quote) return;
      setPlacesState(1);
      setGuestNames([]);
      setPlacesLeft(null);
      setPreviousPayment(prior);
      attempt.current = null;
      setNameLocked(false);
      clearJournal(
        `catch-public-checkout:${JSON.stringify([user.uid, eventId])}`,
      );
    }, publicCheckoutCopy.quoteChanged, nothingPaid);
  // A new place count is a new quote: the price and any member price follow it.
  const changePlaces = (next: number) =>
    run(async (epoch) => {
      const requested = clampPlaces(next, placesLeft);
      if (!user || !quote || payment || admission || nameLocked || requested === places)
        return;
      const previous = places;
      setPlacesState(requested);
      setGuestNames((names) => resizeGuestNames(names, requested));
      try {
        const result = apply(
          await managePublicEventCheckout(quoteCommand(eventId, requested)),
          epoch,
        );
        if (current(epoch) && result && !result.quote)
          throw new Error("Missing registration quote");
      } catch (error) {
        if (current(epoch)) setPlacesState(previous);
        throw error;
      }
    }, publicCheckoutCopy.quoteChanged, nothingPaid);
  const setGuestName = (index: number, value: string) =>
    setGuestNames((names) =>
      names.map((current, position) => (position === index ? value : current)),
    );
  const reviewCancellation = () =>
    run(async (epoch) => {
      if (!user || !payment || !admission) return;
      const result = apply(
        await managePublicEventCheckout({
          action: "status",
          paymentId: payment.paymentId,
          callback: null,
        }),
        epoch,
        payment.paymentId,
      );
      if (!current(epoch)) return;
      setCancellationReview(
        result?.payment?.cancellationQuote
          ? {
              paymentId: payment.paymentId,
              refundAmountPaise:
                result.payment.cancellationQuote.refundAmountPaise,
            }
          : null,
      );
    }, eventOfferCopy.cancelUnavailable);
  const cancelAdmission = () =>
    run(async (epoch) => {
      if (
        !user ||
        !cancellationReview ||
        cancellationReview.paymentId !== payment?.paymentId
      )
        return;
      try {
        apply(
          await guarded(() => managePublicEventCheckout({
            action: "cancelAdmission",
            paymentId: cancellationReview.paymentId,
            expectedRefundAmountPaise: cancellationReview.refundAmountPaise,
          })),
          epoch,
          payment.paymentId,
        );
      } finally {
        if (current(epoch)) setCancellationReview(null);
      }
    }, eventOfferCopy.cancelError);
  const dropChallenge = () => {
    challenge.current?.clear();
    challenge.current = null;
  };
  const quiet = () => setStatus({ message: "", tone: "" });
  const requestCode = () =>
    run(async (epoch) => {
      quiet();
      const e164 = catchPhoneE164(phone, activePhoneCountry);
      if (!e164) {
        setStatus({ message: eventOfferCopy.phoneError, tone: "is-error" });
        return;
      }
      // The code already sent keeps working until the next one is on its way.
      const next = await beginPublicEventPhoneVerification(
        e164,
        recaptchaId,
      );
      if (!current(epoch)) {
        next.clear();
        return;
      }
      dropChallenge();
      challenge.current = next;
      setCode("");
      startCooldown();
      setPhase("otp");
    }, eventOfferCopy.sendError, nothingPaid);
  const sendCode = (event: FormEvent) => {
    event.preventDefault();
    return requestCode();
  };
  /** Sends another code to the same number, once the wait is over. */
  const resendCode = () => (resendIn > 0 ? Promise.resolve() : requestCode());
  const verifyCode = async (event: FormEvent) => {
    event.preventDefault();
    let verifiedSameSession = false;
    await run(async (epoch) => {
      quiet();
      if (!isPhoneCode(code) || !challenge.current) {
        setStatus({
          message: isPhoneCode(code) ? phoneCodeCopy.verificationExpired : phoneCodeCopy.malformedCode,
          tone: "is-error",
        });
        return;
      }
      let verified: User;
      try {
        verified = await challenge.current.confirm(code);
      } catch (error) {
        // An expired code can't be tried again: Resend is offered at once.
        if (current(epoch) && phoneCodeProblem(error) === "verificationExpired") {
          dropChallenge();
          setCode("");
          clearCooldown();
        }
        throw error;
      }
      verifiedSameSession = current(epoch) && user?.uid === verified.uid;
    }, eventOfferCopy.codeError, nothingPaid);
    if (verifiedSameSession) await load();
  };
  const changePhone = () => {
    if (busy.current) return;
    if (user) {
      void signOutGuestUser().catch(() => setStatus({message: eventOfferCopy.codeError, tone: "is-error"}));
    }
    dropChallenge();
    setCode("");
    clearCooldown();
    setPhase("phone");
    quiet();
  };
  return {
    allowNewBookings,
    phase,
    phone,
    setPhone,
    code,
    setCode,
    name,
    nameLocked,
    setName,
    email,
    emailKnown,
    setEmail,
    places,
    placesLeft,
    changePlaces,
    guestNames,
    setGuestName,
    quote,
    requoted,
    payment,
    previousPayment,
    admission,
    eventDetails,
    user,
    pending,
    status,
    recaptchaId,
    sendCode,
    verifyCode,
    resendIn,
    resendCode,
    changePhone,
    pay,
    check,
    load,
    startAgain,
    cancellationReview,
    reviewCancellation,
    cancelAdmission,
    dismissCancellation: () => {
      if (!busy.current) setCancellationReview(null);
    },
  };
}

// Storage improves reload recovery; the server's UID-owned ledger and seat
// authority remain authoritative when a browser disables session storage.
function readJournal(key: string): string | null {
  try {
    return window.sessionStorage.getItem(key);
  } catch {
    return null;
  }
}
function writeJournal(key: string, value: string): void {
  try {
    window.sessionStorage.setItem(key, value);
  } catch {
    /* In-memory retry remains stable. */
  }
}
function clearJournal(key: string): void {
  try {
    window.sessionStorage.removeItem(key);
  } catch {
    /* No persisted journal. */
  }
}

/** The callable refused because the organizer's payment account is not ready. */
export function organizerPaymentsNotReady(error: unknown): boolean {
  const details = (error as {details?: unknown} | null)?.details;
  return typeof details === "object" && details !== null &&
    (details as {reason?: unknown}).reason === "organizerPaymentsNotReady";
}
