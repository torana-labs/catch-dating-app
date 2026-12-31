import {useRef, useState} from "react";
import {createMarketingEventId, trackMarketingEvent} from "../../../shared/analytics/analytics";
import {
  clearStepOne,
  initialStepOneDraft,
  initialStepTwoDraft,
  readStepOne,
  saveStepOne,
  stepOneErrors,
  stepOneIsComplete,
  stepTwoErrors,
  toggleOption,
  type WeddingsErrors,
  type WeddingsStart,
  type WeddingsStepOneDraft,
  type WeddingsStepTwoDraft,
  type WeddingsSubmit,
} from "../model/weddingsModel";

/**
 * Step 1's fields. Errors show once Continue has been tried, and each clears
 * as its field is answered.
 */
export function useWeddingsStepOne(initial: WeddingsStepOneDraft = initialStepOneDraft) {
  const [draft, setDraft] = useState<WeddingsStepOneDraft>(initial);
  const [tried, setTried] = useState(false);
  const errors: WeddingsErrors<WeddingsStepOneDraft> = tried ? stepOneErrors(draft) : {};
  return {
    draft,
    errors,
    complete: stepOneIsComplete(draft),
    update: <K extends keyof WeddingsStepOneDraft>(key: K, value: WeddingsStepOneDraft[K]) =>
      setDraft((current) => ({...current, [key]: value})),
    toggleTool: (tool: string) => setDraft((current) => ({...current, tools: toggleOption(current.tools, tool)})),
    /** Shows what is missing; true when step 1 is complete. */
    attempt: () => {
      setTried(true);
      return stepOneIsComplete(draft);
    },
  };
}

export type WeddingsStepOne = ReturnType<typeof useWeddingsStepOne>;

const newApplicationId = () => createMarketingEventId("weddings_lead");

/** Saves step 1 with us as it is handed on. A failure never holds the person up: step 2 sends everything again. */
function startApplication(start: WeddingsStart | undefined, draft: WeddingsStepOneDraft, applicationId: string) {
  saveStepOne(draft, applicationId);
  start?.(draft, applicationId).catch(() => undefined);
}

/**
 * The landing's state: the step-1 card, whose Continue sends its answers,
 * marked started, and hands them to the application page in this tab once
 * they are complete.
 */
export function useWeddingsLandingController({start}: {start?: WeddingsStart} = {}) {
  const stepOne = useWeddingsStepOne();
  const applicationId = useRef<string | null>(null);
  return {
    stepOne,
    /** Continue: shows what is missing, or hands the answers over as the link opens the application page. */
    continueToApply: () => {
      if (!stepOne.attempt()) return;
      applicationId.current ??= readStepOne()?.applicationId ?? newApplicationId();
      startApplication(start, stepOne.draft, applicationId.current);
      trackMarketingEvent("weddings_apply_step", {step: 1, surface: "landing"});
    },
  };
}

export type WeddingsLandingController = ReturnType<typeof useWeddingsLandingController>;

export type WeddingsApplicationStage = "stepOne" | "stepTwo" | "sent";

/**
 * The application page: step 1 again when the landing did not hand it over,
 * then step 2 (every answer starts empty and all but the note are required),
 * then the sent state, which can reopen the answers. `submit` is the intake
 * front door (the page passes the waitlist route's); without one the
 * application cannot be sent. `start` saves step 1 when it is given here.
 */
export function useWeddingsApplicationController({submit, start, initialStepOne}: {
  submit?: WeddingsSubmit;
  start?: WeddingsStart;
  initialStepOne?: WeddingsStepOneDraft | null;
} = {}) {
  const [saved] = useState(() => initialStepOne === undefined ? readStepOne() : null);
  const handedOver = saved?.draft ?? initialStepOne ?? null;
  const applicationId = useRef(saved?.applicationId ?? null);
  /** Once finished, going back to step 1 edits the answers; it does not start another application. */
  const finished = useRef(false);
  const stepOne = useWeddingsStepOne(handedOver ?? initialStepOneDraft);
  const [stage, setStage] = useState<WeddingsApplicationStage>(
    handedOver && stepOneIsComplete(handedOver) ? "stepTwo" : "stepOne");
  const [stepTwo, setStepTwo] = useState<WeddingsStepTwoDraft>(initialStepTwoDraft);
  const [triedSend, setTriedSend] = useState(false);
  const [sending, setSending] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const stepTwoErrorsShown: WeddingsErrors<WeddingsStepTwoDraft> = triedSend ? stepTwoErrors(stepTwo) : {};

  function updateStepTwo<K extends keyof WeddingsStepTwoDraft>(key: K, value: WeddingsStepTwoDraft[K]) {
    if (sending) return;
    setStepTwo((current) => ({...current, [key]: value}));
  }

  function continueToStepTwo() {
    if (!stepOne.attempt()) return;
    if (!finished.current) {
      applicationId.current ??= newApplicationId();
      startApplication(start, stepOne.draft, applicationId.current);
    }
    trackMarketingEvent("weddings_apply_step", {step: 1, surface: "application"});
    setStage("stepTwo");
  }

  async function send() {
    setTriedSend(true);
    if (!submit || sending || !stepOne.complete || Object.keys(stepTwoErrors(stepTwo)).length) return;
    setSending(true);
    setError(null);
    try {
      await submit({...stepOne.draft, ...stepTwo}, applicationId.current ?? undefined);
      clearStepOne();
      applicationId.current = null;
      finished.current = true;
      trackMarketingEvent("weddings_apply_step", {step: 2, surface: "application"});
      setStage("sent");
    } catch (failure) {
      setError(failure instanceof Error ? failure.message : String(failure));
    } finally {
      setSending(false);
    }
  }

  return {
    stage,
    stepOne,
    stepTwo,
    stepTwoErrors: stepTwoErrorsShown,
    sending,
    error,
    canSend: Boolean(submit) && !sending,
    continueToStepTwo,
    /** Back to step 1 from step 2, keeping both steps' answers. */
    changeStepOne: () => setStage("stepOne"),
    /** Back to step 2 from the sent state, to edit the answers. */
    reopen: () => setStage("stepTwo"),
    updateStepTwo,
    toggleWant: (want: string) => updateStepTwo("wants", toggleOption(stepTwo.wants, want)),
    send,
  };
}

export type WeddingsApplicationController = ReturnType<typeof useWeddingsApplicationController>;
