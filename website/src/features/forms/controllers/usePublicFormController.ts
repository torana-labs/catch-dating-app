import {randomId} from "@catch/web-config/randomId";
import {errorText} from "../../../shared/errors/errorText";
import {type FormEvent, useCallback, useEffect, useEffectEvent, useMemo, useRef, useState} from "react";
import {useInfiniteQuery, useMutation} from "@tanstack/react-query";
import {
  beginOrganizerFormResponse,
  beginPublicEventPhoneVerification,
  completePublicFormEmailSignIn,
  createOrganizerFormAssetIntent,
  finalizeOrganizerFormAsset,
  getPublicOrganizerForm,
  listParticipantFormActivity,
  promoteFormCommunicationIntent,
  saveOrganizerFormResponseDraft,
  sendPublicFormEmailSignInLink,
  submitOrganizerFormResponse,
  uploadOrganizerFormAsset,
  watchPublicFormAuthState,
  withdrawOrganizerFormResponse,
  type PublicEventPhoneVerification,
  type PublicOrganizerForm,
  type PublicOrganizerFormDraft,
  type PublicOrganizerFormReceipt,
  type User,
} from "../../../shared/firebase/firebase";
import {publicFormsCopy} from "../../../content/forms";
import type {FormStatus} from "../../../shared/forms/types";
import {useGuardedRequest} from "../../../shared/pendingRequest";
import {usePublicFormPayment} from "./usePublicFormPayment";
import {readFormStorage, writeFormStorage, removeFormStorage} from "../api/publicFormStorage";
import {
  groupingNeedsOwnYes,
  shapesGroups,
  uploadContentType,
  uploadProblem,
  validatePublicFormAnswers,
  visiblePublicFormSections,
  type PublicFormAnswer,
  type PublicFormAnswers,
  type PublicFormQuestion,
} from "../model/publicFormModel";

import {acceptReviewedReuseAnswers, hasReusableOrganizerQuestions,
  reviewedReuseSuggestions, sameFormReuseSources,
  type PublicFormReuseSource} from "../model/publicFormAnswerReuse";
import {catchPhoneE164} from "@catch/web-ui/phone";
import {activePhoneCountry} from "@content/markets";
import {useCatchResendCooldown} from "@catch/web-ui";
import {errorCode, phoneCodeProblem} from "@catch/web-data/errors";
import {isPhoneCode, phoneCodeCopy, phoneCodeResendSeconds} from "@content/phoneField";

export type PublicFormStage =
  "loading" | "unavailable" | "notSent" | "identity" | "phoneCode" |
  "emailSent" | "form" | "review" | "payment" | "complete" | "withdrawn";

type MessagingChoices = NonNullable<PublicOrganizerFormDraft["messagingChoices"]>;
const uncheckedMessaging: MessagingChoices = {termsVersion: "form-whatsapp-v1",
  organizerWhatsapp: false, catchWhatsapp: false};
function uncheckedMessagingFor(form: PublicOrganizerForm): MessagingChoices {
  if (form.messagingOffer?.termsVersion === "form-whatsapp-v2") {
    return {termsVersion: "form-whatsapp-v2", organizerWhatsapp: false,
      catchWhatsapp: false, organizerOperationsWhatsapp: false,
      organizerMarketingWhatsapp: false, catchMarketingWhatsapp: false};
  }
  return uncheckedMessaging;
}

type GroupingChoices = NonNullable<PublicOrganizerFormDraft["groupingChoices"]>;
const untouchedGrouping: GroupingChoices = {optedOut: false, allowedQuestionIds: []};

export interface PublicFormUploadState {
  status: "uploading" | "ready" | "error";
  label: string;
}

export function usePublicFormController(publicFormId: string) {
  const [stage, setStage] = useState<PublicFormStage>("loading");
  const [form, setForm] = useState<PublicOrganizerForm | null>(null);
  const [draft, setDraft] = useState<PublicOrganizerFormDraft | null>(null);
  const [receipt, setReceipt] = useState<PublicOrganizerFormReceipt | null>(
    () => storedReceipt(publicFormId)
  );
  const [consentActivationResponseId, setConsentActivationResponseId] = useState<
    string | null>(() => {
      const cached = storedReceipt(publicFormId);
      return cached && isPendingConsentResponse(publicFormId, cached) ?
        cached.responseId : null;
    });
  const receiptRef = useRef<PublicOrganizerFormReceipt | null>(receipt);
  const promotingConsentRef = useRef(false);
  const [verifyingConsent, setVerifyingConsent] = useState(false);
  const [answers, setAnswers] = useState<PublicFormAnswers>({});
  const [accountUid, setAccountUid] = useState<string | null>(null);
  const [reuseOpen, setReuseOpen] = useState(false);
  const [reuseSourceId, setReuseSourceId] = useState("");
  const [reuseSelectedIds, setReuseSelectedIds] = useState<string[]>([]);
  const [consentAccepted, setConsentAccepted] = useState(false);
  const [messagingChoices, setMessagingChoices] = useState<MessagingChoices>(uncheckedMessaging);
  const [groupingChoices, setGroupingChoices] = useState<GroupingChoices>(untouchedGrouping);
  const [sectionIndex, setSectionIndex] = useState(0);
  const [errors, setErrors] = useState<Record<string, string>>({});
  const [status, setStatus] = useState<FormStatus>({message: "", tone: ""});
  const [phoneNumber, setPhoneNumber] = useState("");
  const [code, setCode] = useState("");
  const [verificationStep, setVerificationStep] = useState<"phone" | "code" | "verified">("phone");
  const [verifiedPhone, setVerifiedPhone] = useState<string | null>(null);
  const {resendIn, start: startCooldown, clear: clearCooldown} = useCatchResendCooldown(phoneCodeResendSeconds);
  // The status says what stopped the phone code, so it shows by the code.
  const [phoneFailed, setPhoneFailed] = useState(false);
  const [email, setEmail] = useState(() =>
    readFormStorage("local", emailStorageKey(publicFormId)) ?? "");
  const [recoveringPayment, setRecoveringPayment] = useState(false);
  const recoveringPaymentRef = useRef(false);
  const [saveState, setSaveState] = useState<"idle" | "saving" | "saved">("idle");
  const [dirtyRevision, setDirtyRevision] = useState(0);
  /** Why the last answers aren't saved; empty once a later save worked. */
  const [saveError, setSaveError] = useState("");
  const [consentMissing, setConsentMissing] = useState(false);
  /**
   * Why the page can't go on although the form may be open: it could not be
   * read, or the draft this browser started is spent.
   */
  const [blocked, setBlocked] = useState<"load" | "used" | null>(null);
  const [loadAttempt, setLoadAttempt] = useState(0);
  const [uploads, setUploads] = useState<
    Record<string, PublicFormUploadState>
  >({});
  const formRef = useRef<PublicOrganizerForm | null>(null);
  const userRef = useRef<User | null>(null);
  const draftRef = useRef<PublicOrganizerFormDraft | null>(null);
  const answersRef = useRef<PublicFormAnswers>({});
  const consentRef = useRef(false);
  const messagingRef = useRef<MessagingChoices>(uncheckedMessaging);
  const groupingRef = useRef<GroupingChoices>(untouchedGrouping);
  const authGenerationRef = useRef(0);
  const draftStartRequestIdRef = useRef<string | null>(null);
  const reuseOperationRef = useRef(0);
  const reuseFlightRef = useRef<number | null>(null);
  const verificationRef = useRef<PublicEventPhoneVerification | null>(null);
  /** The answers of a save whose reply never came. */
  const unconfirmedSaveRef = useRef<PublicFormAnswers | null>(null);
  const saveChainRef = useRef<Promise<void>>(Promise.resolve());
  const startPromiseRef = useRef<Promise<void> | null>(null);
  const submitRequestIdRef = useRef(randomId());
  /** Send was asked for before, so a locked draft may mean that it arrived. */
  const askedToSendRef = useRef(false);
  const startRequestIdRef = useRef(randomId());
  const showPayment = useCallback(() => setStage("payment"), []);
  const acceptReceipt = useCallback((submitted: PublicOrganizerFormReceipt) => {
    if (formRef.current && submitted.formId !== formRef.current.formId) return;
    receiptRef.current = submitted;
    setReceipt(submitted);
    persistReceipt(publicFormId, submitted, userRef.current?.uid ?? null);
    const pending = submitted.status === "submitted" &&
      bindPendingConsentResponse(publicFormId, submitted, draftRef.current);
    setConsentActivationResponseId(pending ? submitted.responseId : null);
    setStage(submitted.status === "withdrawn" ? "withdrawn" : "complete");
    setStatus({message: "", tone: ""});
  }, [publicFormId]);
  const payments = usePublicFormPayment(publicFormId, showPayment, acceptReceipt);
  const resumePayment = payments.resume;
  const resetPaymentSession = payments.resetSession;
  const sourceToken = useMemo(() => {
    const value = new URLSearchParams(window.location.search).get("source");
    return value && /^[A-Za-z0-9_-]{20,160}$/u.test(value) ? value : null;
  }, []);
  const embed = useMemo(() =>
    new URLSearchParams(window.location.search).get("embed") === "1", []);
  const recaptchaContainerId = `public-form-recaptcha-${publicFormId}`;
  const visibleSections = useMemo(() => form ?
    visiblePublicFormSections(form.definition, answers) : [], [answers, form]);
  const activeSection = visibleSections[Math.min(
    sectionIndex,
    Math.max(0, visibleSections.length - 1)
  )] ?? null;
  const guarded = useGuardedRequest();

  /** The form as it is now, after a refusal that a closed or changed form explains. */
  const readAgain = useCallback(async (error: unknown) =>
    formRef.current && ["functions/failed-precondition", "functions/not-found"].includes(errorCode(error)) ?
      getPublicOrganizerForm({publicFormId, sourceToken}).catch(() => null) : null,
  [publicFormId, sourceToken]);

  /**
   * Whether [latest] is closed. The answers stay, and the page shows the
   * organizer's closing message as they wrote it.
   */
  const showIfClosed = useCallback((latest: PublicOrganizerForm | null) => {
    const known = formRef.current;
    if (!latest || !known || latest.availabilityStatus === "active") return false;
    // The draft belongs to the version they answered.
    formRef.current = {...known, availabilityStatus: latest.availabilityStatus,
      availabilityMessage: latest.availabilityMessage};
    setForm(formRef.current);
    setStatus({message: "", tone: ""});
    setSaveError("");
    setStage(Object.keys(answersRef.current).length > 0 ? "notSent" : "unavailable");
    return true;
  }, []);
  const actionMutation = useMutation<void, unknown, () => Promise<void>>({
    mutationFn: (action) => action(),
    onError: (error) => {
      setStatus({message: publicFormError(error), tone: "is-error"});
    },
  });
  const pending = actionMutation.isPending;
  const uploadInProgress = Object.values(uploads).some(
    (upload) => upload.status === "uploading"
  );

  const canReuseAnswers = accountUid !== null && draft !== null &&
    draft.identityKind !== "anonymous" && stage === "form" &&
    form !== null && form.publicFormId === publicFormId &&
    draft.form.publicFormId === publicFormId &&
    draft.form.formId === form.formId && draft.form.versionId === form.versionId &&
    hasReusableOrganizerQuestions(form);
  const reuseActivity = useInfiniteQuery({
    queryKey: ["public-form-answer-reuse", publicFormId,
      form?.organizer.organizerId, form?.formId, form?.versionId, accountUid],
    queryFn: ({pageParam}) => listParticipantFormActivity({
      sourceKind: "formResponse", limit: 30, cursor: pageParam,
    }),
    initialPageParam: null as string | null,
    getNextPageParam: (last, _pages, _lastParam, params) =>
      last.nextCursor && !params.includes(last.nextCursor) ?
        last.nextCursor : undefined,
    enabled: reuseOpen && canReuseAnswers,
    retry: false,
  });
  const reuseSources = form ? sameFormReuseSources(
    reuseActivity.data?.pages ?? [], form) : [];
  const reusePreviewMutation = useMutation({
    mutationFn: async (input: {
      payload: Parameters<typeof beginOrganizerFormResponse>[0];
      current: PublicOrganizerFormDraft; source: PublicFormReuseSource;
      uid: string; generation: number; operation: number;
    }) => {
      const result = await beginOrganizerFormResponse(input.payload);
      return {source: input.source,
        answers: reviewedReuseSuggestions(result, input.current, input.source),
        uid: input.uid, draftId: input.current.draftId, generation: input.generation};
    },
    retry: false,
  });
  const reuseAttempt = reusePreviewMutation.variables;
  const ownsReuseAttempt = canReuseAnswers && reuseOpen &&
    reuseAttempt?.payload.publicFormId === publicFormId &&
    reuseAttempt?.uid === accountUid &&
    reuseAttempt?.generation === authGenerationRef.current &&
    reuseAttempt?.operation === reuseOperationRef.current &&
    reuseAttempt?.current.draftId === draft?.draftId &&
    reuseAttempt?.source.sourceId === reuseSourceId;
  const reusePending = ownsReuseAttempt && reusePreviewMutation.isPending;
  const reusePreview = ownsReuseAttempt ? reusePreviewMutation.data ?? null : null;
  const reuseStatus: FormStatus = ownsReuseAttempt && reusePreviewMutation.isError ?
    {message: publicFormError(reusePreviewMutation.error), tone: "is-error"} :
    {message: "", tone: ""};

  function dismissAnswerReuse() {
    reuseOperationRef.current++;
    reuseFlightRef.current = null;
    setReuseOpen(false);
    setReuseSourceId("");
    reusePreviewMutation.reset();
    setReuseSelectedIds([]);
  }
  const dismissReuseForNewSession = useEffectEvent(dismissAnswerReuse);

  function openAnswerReuse() {
    if (!canReuseAnswers || pending) return;
    dismissAnswerReuse();
    setReuseOpen(true);
  }

  function chooseReuseSource(id: string) {
    if (reuseFlightRef.current !== null) return;
    setReuseSourceId(id);
    reusePreviewMutation.reset();
    setReuseSelectedIds([]);
  }

  async function previewReusableAnswers() {
    const current = draftRef.current;
    const uid = userRef.current?.uid;
    const source = reuseSources.find((item) => item.sourceId === reuseSourceId);
    const startId = draftStartRequestIdRef.current;
    if (!canReuseAnswers || !reuseOpen || pending || !current ||
        !uid || uid !== accountUid || !source || !startId || reuseFlightRef.current !== null) return;
    const generation = authGenerationRef.current;
    const operation = ++reuseOperationRef.current;
    reuseFlightRef.current = operation;
    reusePreviewMutation.reset();
    setReuseSelectedIds([]);
    const stillCurrent = () => generation === authGenerationRef.current &&
      userRef.current?.uid === uid && reuseOperationRef.current === operation &&
      draftRef.current?.draftId === current.draftId;
    try {
      await reusePreviewMutation.mutateAsync({
        payload: {publicFormId, sourceToken, requestId: startId,
          reuseResponseId: source.sourceId},
        current, source, uid, generation, operation,
      });
    } catch {
      // The mutation owns errors; only the matching account/draft attempt is shown.
    } finally {
      if (stillCurrent()) reuseFlightRef.current = null;
    }
  }

  function selectReusableAnswer(id: string, selected: boolean) {
    if (!reusePreview || reusePending || pending ||
        reusePreview.uid !== userRef.current?.uid ||
        reusePreview.generation !== authGenerationRef.current ||
        !Object.hasOwn(reusePreview.answers, id) ||
        Object.hasOwn(answersRef.current, id)) return;
    setReuseSelectedIds((ids) => selected ? [...new Set([...ids, id])] :
      ids.filter((candidate) => candidate !== id));
  }

  function acceptReusableAnswers() {
    if (!reusePreview || !canReuseAnswers || pending || reusePending ||
        reusePreview.uid !== userRef.current?.uid ||
        reusePreview.generation !== authGenerationRef.current ||
        reusePreview.draftId !== draftRef.current?.draftId ||
        reusePreview.source.sourceId !== reuseSourceId) return;
    const chosenIds = reuseSelectedIds.filter((id) =>
      Object.hasOwn(reusePreview.answers, id) && !Object.hasOwn(answersRef.current, id));
    if (chosenIds.length === 0) return;
    const updated = acceptReviewedReuseAnswers(
      answersRef.current, reusePreview.answers, chosenIds);
    answersRef.current = updated;
    setAnswers(updated);
    setErrors((current) => Object.fromEntries(Object.entries(current)
      .filter(([id]) => !chosenIds.includes(id))));
    setDirtyRevision((value) => value + 1);
    dismissAnswerReuse();
    setStatus({message: publicFormsCopy.reuseSelected, tone: ""});
  }

  /** The next draft is a new one, not the one this browser started before. */
  const forgetDraft = useCallback(() => {
    removeFormStorage("session", `catch:form:${publicFormId}:start`);
    startRequestIdRef.current = randomId();
    submitRequestIdRef.current = randomId();
    askedToSendRef.current = false;
    draftRef.current = null;
    setDraft(null);
  }, [publicFormId]);

  const startDraft = useCallback(async (nextForm: PublicOrganizerForm) => {
    if (startPromiseRef.current) return startPromiseRef.current;
    const generation = authGenerationRef.current;
    const operation = (async () => {
      let checkingPayment = true;
      try {
        if (await resumePayment(userRef.current?.uid ?? null)) return;
        checkingPayment = false;
        if (generation !== authGenerationRef.current) return;
        const savedReceipt = storedReceipt(publicFormId, userRef.current?.uid ?? null);
        if (!nextForm.definition.payment && savedReceipt?.formId === nextForm.formId &&
            savedReceipt.status === "submitted") {
          setReceipt(savedReceipt);
          receiptRef.current = savedReceipt;
          setConsentActivationResponseId(isPendingConsentResponse(
            publicFormId, savedReceipt) ? savedReceipt.responseId : null);
          setStage("complete");
          return;
        }
        if (recoveringPaymentRef.current || nextForm.availabilityStatus !== "active") {
          setStage("unavailable");
          if (recoveringPaymentRef.current) setStatus({tone: "", message:
            publicFormsCopy.paymentRecoveryEmpty});
          return;
        }
        let startId = stableStartRequestId(publicFormId, startRequestIdRef.current);
        const begin = () => beginOrganizerFormResponse({publicFormId, sourceToken, requestId: startId});
        const started = await begin().catch((error: unknown) => {
          // That draft expired, or belongs to an earlier version of the form.
          if (generation !== authGenerationRef.current ||
              !(draftExpired(error) || errorCode(error) === "functions/already-exists")) throw error;
          forgetDraft();
          startId = stableStartRequestId(publicFormId, startRequestIdRef.current);
          return begin();
        });
        if (generation !== authGenerationRef.current) return;
        const localAnswers = answersRef.current;
        const mergedAnswers = {...started.prefillSuggestions,
          ...started.answers, ...localAnswers};
        const canonicalPhoneQuestion = nextForm.definition.sections.flatMap(
          (section) => section.questions).find((question) =>
          question.canonicalFieldId === "phoneNumber" &&
          question.kind === "phone");
        if (started.identityKind !== "anonymous" &&
            nextForm.definition.identityPolicy !== "anonymous" &&
            canonicalPhoneQuestion && userRef.current?.phoneNumber) {
          mergedAnswers[canonicalPhoneQuestion.questionId] =
            userRef.current.phoneNumber;
        }
        const mergedConsent = started.consentAccepted || consentRef.current;
        draftStartRequestIdRef.current = startId;
        draftRef.current = started;
        answersRef.current = mergedAnswers;
        consentRef.current = mergedConsent;
        setDraft(started);
        setAnswers(mergedAnswers);
        setConsentAccepted(mergedConsent);
        messagingRef.current = started.messagingChoices ??
          uncheckedMessagingFor(nextForm);
        setMessagingChoices(messagingRef.current);
        groupingRef.current = started.groupingChoices ?? groupingRef.current;
        setGroupingChoices(groupingRef.current);
        if (Object.keys(localAnswers).length > 0 ||
            mergedConsent !== started.consentAccepted) {
          setDirtyRevision((value) => value + 1);
        }
        setStatus({message: "", tone: ""});
        setStage("form");
      } catch (error) {
        if (generation !== authGenerationRef.current) return;
        const latest = await readAgain(error);
        if (generation !== authGenerationRef.current || showIfClosed(latest)) return;
        setStatus({message: publicFormError(error), tone: "is-error"});
        const policy = nextForm.definition.identityPolicy;
        // A spent draft: sent already, or withdrawn.
        const used = !checkingPayment && error instanceof Error && /no longer editable/u.test(error.message);
        const stopped = used || (checkingPayment && userRef.current !== null) || policy === "anonymous";
        setBlocked(used ? "used" : stopped && unknownOutcome(error) ? "load" : null);
        setStage(stopped ? "unavailable" : policy === "phoneVerified" ? "form" : "identity");
      }
    })();
    startPromiseRef.current = operation;
    try {
      await operation;
    } finally {
      if (startPromiseRef.current === operation) startPromiseRef.current = null;
    }
  }, [forgetDraft, publicFormId, readAgain, resumePayment, showIfClosed, sourceToken]);

  useEffect(() => {
    let cancelled = false;
    authGenerationRef.current++;
    startPromiseRef.current = null;
    userRef.current = null;
    setAccountUid(null);
    draftStartRequestIdRef.current = null;
    dismissReuseForNewSession();
    formRef.current = null;
    draftRef.current = null;
    answersRef.current = {};
    consentRef.current = false;
    messagingRef.current = uncheckedMessaging;
    groupingRef.current = untouchedGrouping;
    recoveringPaymentRef.current = false;
    setRecoveringPayment(false);
    setForm(null);
    setDraft(null);
    setAnswers({});
    setConsentAccepted(false);
    setMessagingChoices(uncheckedMessaging);
    setGroupingChoices(untouchedGrouping);
    setErrors({});
    setSectionIndex(0);
    setUploads({});
    setSaveError("");
    setConsentMissing(false);
    setBlocked(null);
    askedToSendRef.current = false;
    setReceipt(null);
    receiptRef.current = null;
    setConsentActivationResponseId(null);
    promotingConsentRef.current = false;
    setVerifyingConsent(false);
    setVerificationStep("phone");
    setVerifiedPhone(null);
    setStage("loading");
    setStatus({message: "", tone: ""});
    let unsubscribe: () => void = () => undefined;
    const subscribeAuth = () => {
      unsubscribe = watchPublicFormAuthState((user) => {
        if (cancelled) return;
        if (promotingConsentRef.current && receiptRef.current) {
          userRef.current = user;
          return;
        }
        const loaded = formRef.current;
        const keepUnverifiedAnswers = userRef.current === null && user !== null &&
          draftRef.current === null &&
          loaded?.definition.identityPolicy === "phoneVerified";
        if (userRef.current?.uid !== user?.uid) {
          authGenerationRef.current++;
          draftStartRequestIdRef.current = null;
          dismissReuseForNewSession();
          startPromiseRef.current = null;
          if (!keepUnverifiedAnswers) {
            consentRef.current = false;
            setConsentAccepted(false);
            messagingRef.current = uncheckedMessaging;
            setMessagingChoices(uncheckedMessaging);
            groupingRef.current = untouchedGrouping;
            setGroupingChoices(untouchedGrouping);
          }
          setSaveError("");
          setConsentMissing(false);
          setBlocked(null);
          askedToSendRef.current = false;
          resetPaymentSession();
          draftRef.current = null;
          setDraft(null);
          setReceipt(null);
          receiptRef.current = null;
          setConsentActivationResponseId(null);
          if (!keepUnverifiedAnswers) setAnswers({});
          setUploads({});
          if (!keepUnverifiedAnswers) answersRef.current = {};
        }
        userRef.current = user;
        setAccountUid(user?.uid ?? null);
        setVerifiedPhone(user?.phoneNumber ?? null);
        if (!user && loaded) {
          const savedReceipt = storedReceipt(publicFormId, null);
          if (!loaded.definition.payment &&
              savedReceipt?.formId === loaded.formId &&
              savedReceipt.status === "submitted") {
            setReceipt(savedReceipt);
            receiptRef.current = savedReceipt;
            setConsentActivationResponseId(isPendingConsentResponse(
              publicFormId, savedReceipt) ? savedReceipt.responseId : null);
            setStage("complete");
            return;
          }
          if (loaded.availabilityStatus !== "active") {
            setStage("unavailable");
            return;
          }
          if (loaded.definition.identityPolicy === "anonymous") {
            void startDraft(loaded);
            return;
          }
          setVerificationStep("phone");
          setStage(loaded.definition.identityPolicy === "phoneVerified" &&
            !recoveringPaymentRef.current ? "form" : "identity");
        }
        if (user && loaded) {
          void startDraft(loaded);
        }
      });
    };
    void getPublicOrganizerForm({publicFormId, sourceToken})
      .then(async (loaded) => {
        if (cancelled) return;
        formRef.current = loaded;
        setForm(loaded);
        setStage(loaded.availabilityStatus !== "active" ? "unavailable" :
          loaded.definition.identityPolicy === "emailVerified" ?
            "identity" : "form");
        subscribeAuth();
      })
      .catch((error) => {
        if (cancelled) return;
        setStatus({message: publicFormError(error), tone: "is-error"});
        setBlocked(unknownOutcome(error) ? "load" : null);
        setStage("unavailable");
      });
    return () => {
      cancelled = true;
      authGenerationRef.current += 1;
      reuseOperationRef.current += 1;
      reuseFlightRef.current = null;
      startPromiseRef.current = null;
      verificationRef.current?.clear();
      unsubscribe();
    };
  }, [loadAttempt, publicFormId, resetPaymentSession, sourceToken, startDraft]);

  const flushSave = useCallback(() => {
    const generation = authGenerationRef.current;
    const operation = async () => {
      if (generation !== authGenerationRef.current) return;
      const current = draftRef.current;
      if (!current || current.form.versionId !== formRef.current?.versionId) return;
      setSaveState("saving");
      const savedAnswers = {...answersRef.current};
      const savedConsent = consentRef.current;
      const savedMessaging = {...messagingRef.current};
      const savedGrouping = groupingRef.current;
      // Sent only by a form that shows the line, so its absence means the
      // guest was never told.
      const tellsGrouping = current.form.definition.sections.some((section) =>
        section.questions.some(shapesGroups));
      const save = (expectedRevision: number) => saveOrganizerFormResponseDraft({
        draftId: current.draftId,
        draftToken: current.draftToken,
        expectedRevision,
        answers: savedAnswers,
        consentAccepted: savedConsent,
        ...(current.form.messagingOffer ? {messagingChoices: savedMessaging} : {}),
        ...(tellsGrouping ? {groupingChoices: savedGrouping} : {}),
      });
      const unconfirmed = unconfirmedSaveRef.current;
      unconfirmedSaveRef.current = null;
      try {
        const saved = await save(current.revision).catch(async (error: unknown) => {
          const requestId = draftStartRequestIdRef.current;
          if (unknownOutcome(error)) unconfirmedSaveRef.current = savedAnswers;
          if (!unconfirmed || !requestId || errorCode(error) !== "functions/aborted") throw error;
          // The reply to the last save was lost, not the save: go on from it,
          // unless another tab has changed the answers since.
          const stored = await beginOrganizerFormResponse({publicFormId, sourceToken, requestId});
          if (stored.draftId !== current.draftId || !sameAnswers(stored.answers, unconfirmed)) throw error;
          return save(stored.revision);
        });
        if (generation !== authGenerationRef.current ||
            draftRef.current?.draftId !== current.draftId) return;
        const updated = {...current, revision: saved.revision,
          expiresAtMillis: saved.expiresAtMillis,
          answers: savedAnswers,
          consentAccepted: savedConsent,
          messagingChoices: savedMessaging,
          ...(tellsGrouping ? {groupingChoices: savedGrouping} : {})};
        draftRef.current = updated;
        setDraft(updated);
        setSaveState("saved");
        setSaveError("");
      } catch (error) {
        if (generation !== authGenerationRef.current) return;
        setSaveState("idle");
        setSaveError(publicFormError(error, publicFormsCopy.saveFailed));
        throw error;
      }
    };
    const next = saveChainRef.current.then(operation, operation);
    saveChainRef.current = next.catch(() => undefined);
    return next;
  }, [publicFormId, sourceToken]);

  /** Saves as the guest goes on; false once that shows the form is closed. */
  const autosave = useCallback(async () => {
    const generation = authGenerationRef.current;
    try {
      await flushSave();
    } catch (error) {
      const latest = await readAgain(error);
      if (generation !== authGenerationRef.current || showIfClosed(latest)) return false;
    }
    return true;
  }, [flushSave, readAgain, showIfClosed]);

  useEffect(() => {
    if (dirtyRevision === 0 || stage !== "form") return undefined;
    setSaveState("saving");
    const timer = window.setTimeout(() => void autosave(), 700);
    return () => window.clearTimeout(timer);
  }, [autosave, dirtyRevision, stage]);

  function updateAnswer(questionId: string, value: PublicFormAnswer) {
    setAnswers((current) => {
      const updated = {...current, [questionId]: value};
      answersRef.current = updated;
      return updated;
    });
    setErrors((current) => {
      if (!(questionId in current)) return current;
      const updated = {...current};
      delete updated[questionId];
      return updated;
    });
    setDirtyRevision((value) => value + 1);
  }

  function blurQuestion(questionId: string) {
    const question = visibleSections.flatMap((section) => section.questions)
      .find((candidate) => candidate.questionId === questionId);
    if (!question) return;
    const error = validatePublicFormAnswers([question], answersRef.current)[questionId];
    setErrors((current) => {
      const updated = {...current};
      if (error) updated[questionId] = error;
      else delete updated[questionId];
      return updated;
    });
  }

  function updateConsent(value: boolean) {
    consentRef.current = value;
    setConsentAccepted(value);
    setConsentMissing(false);
    setDirtyRevision((current) => current + 1);
  }

  function updateMessagingChoice(scope: "organizerWhatsapp" | "catchWhatsapp" |
    "organizerOperationsWhatsapp" | "organizerMarketingWhatsapp" |
    "catchMarketingWhatsapp", value: boolean) {
    if (!formRef.current?.messagingOffer?.[scope]) return;
    if (value && formRef.current.messagingOffer.termsVersion ===
        "form-whatsapp-v2" && !hasMessagingEndpoint(formRef.current,
          answersRef.current, userRef.current?.phoneNumber ?? null)) return;
    const choices = {...messagingRef.current, [scope]: value};
    messagingRef.current = choices;
    setMessagingChoices(choices);
    setDirtyRevision((current) => current + 1);
  }

  function saveGrouping(choices: GroupingChoices) {
    groupingRef.current = choices;
    setGroupingChoices(choices);
    setDirtyRevision((current) => current + 1);
  }

  function updateGroupingOptOut(optedOut: boolean) {
    saveGrouping({...groupingRef.current, optedOut});
  }

  function updateGroupingAllowed(question: PublicFormQuestion, allowed: boolean) {
    if (!shapesGroups(question) || !groupingNeedsOwnYes(question)) return;
    const others = groupingRef.current.allowedQuestionIds.filter((id) => id !== question.questionId);
    saveGrouping({...groupingRef.current,
      allowedQuestionIds: allowed ? [...others, question.questionId] : others});
  }

  function dropVerification() {
    verificationRef.current?.clear();
    verificationRef.current = null;
  }

  async function sendPhoneCode() {
    if (pending) return;
    const phone = catchPhoneE164(phoneNumber, activePhoneCountry);
    if (!phone) {
      setPhoneFailed(true);
      setStatus({message: publicFormsCopy.phoneInvalid, tone: "is-error"});
      return;
    }
    setPhoneFailed(false);
    setStatus({message: "", tone: ""});
    await actionMutation.mutateAsync(async () => {
      // The code already sent keeps working until the next one is on its way.
      const next = await beginPublicEventPhoneVerification(
        phone,
        recaptchaContainerId
      );
      dropVerification();
      verificationRef.current = next;
      setCode("");
      startCooldown();
      if (stage === "form" || stage === "review") {
        setVerificationStep("code");
      } else {
        setStage("phoneCode");
      }
    }).catch(() => setPhoneFailed(true));
  }

  async function handlePhoneSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    await sendPhoneCode();
  }

  /** Sends a new code to the same number once the cooldown has run out. */
  async function resendCode() {
    if (resendIn > 0 || pending) return;
    await sendPhoneCode();
  }

  /** Back to the identity step to correct the number; answers and the typed number stay. */
  function changePhoneNumber() {
    dropVerification();
    setCode("");
    clearCooldown();
    setPhoneFailed(false);
    setStatus({message: "", tone: ""});
    setStage("identity");
  }

  async function handleCodeSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (pending) return;
    const verification = verificationRef.current;
    if (!isPhoneCode(code) || !verification) {
      setPhoneFailed(true);
      setStatus({message: isPhoneCode(code) ? phoneCodeCopy.verificationExpired : phoneCodeCopy.malformedCode, tone: "is-error"});
      return;
    }
    setPhoneFailed(false);
    setStatus({message: "", tone: ""});
    await actionMutation.mutateAsync(async () => {
      let verifiedUser: User;
      try {
        verifiedUser = await verification.confirm(code);
      } catch (error) {
        setPhoneFailed(true);
        // An expired code can't be tried again: Resend is offered at once.
        if (phoneCodeProblem(error) === "verificationExpired") {
          dropVerification();
          setCode("");
          clearCooldown();
        }
        throw error;
      }
      verification.clear();
      verificationRef.current = null;
      setVerifiedPhone(verifiedUser.phoneNumber ?? catchPhoneE164(phoneNumber, activePhoneCountry));
      setVerificationStep("verified");
      if (promotingConsentRef.current && receiptRef.current) {
        try {
          await promoteSelectedConsent(verifiedUser);
        } catch (error) {
          userRef.current = verifiedUser;
          persistReceipt(publicFormId, receiptRef.current,
            verifiedUser.uid);
          promotingConsentRef.current = false;
          setVerifyingConsent(false);
          setStage("complete");
          throw error;
        }
        return;
      }
      if (formRef.current) await startDraft(formRef.current);
    }).catch(() => undefined);
  }

  function resetPhoneVerification() {
    dropVerification();
    setCode("");
    clearCooldown();
    if (phoneFailed) setStatus({message: "", tone: ""});
    setPhoneFailed(false);
    setVerificationStep("phone");
  }

  async function sendEmailLink() {
    setStatus({message: "", tone: ""});
    await actionMutation.mutateAsync(async () => {
      writeFormStorage("local", emailStorageKey(publicFormId), email.trim());
      await sendPublicFormEmailSignInLink(email.trim(), window.location.href);
      startCooldown();
      setStage("emailSent");
    }).catch(() => undefined);
  }

  /** Sends the link again to the same address once the cooldown has run out. */
  async function resendEmailLink() {
    if (resendIn > 0 || pending) return;
    await sendEmailLink();
  }

  /** Back to the identity step to correct the address or choose another way; answers and the address stay. */
  function changeEmail() {
    clearCooldown();
    setStatus({message: "", tone: ""});
    setStage("identity");
  }

  async function handleEmailSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!window.location.href.includes("mode=signIn")) {
      await sendEmailLink();
      return;
    }
    setStatus({message: "", tone: ""});
    await actionMutation.mutateAsync(async () => {
      await completePublicFormEmailSignIn(email.trim(), window.location.href);
      removeFormStorage("local", emailStorageKey(publicFormId));
      if (formRef.current) await startDraft(formRef.current);
    }).catch(() => undefined);
  }

  async function nextSection() {
    if (!activeSection || reuseFlightRef.current !== null) return;
    if (uploadInProgress) {
      setStatus({message: publicFormsCopy.uploadPending, tone: "is-error"});
      return;
    }
    const nextErrors = validatePublicFormAnswers(activeSection.questions, answers);
    setErrors(nextErrors);
    if (Object.keys(nextErrors).length > 0) return;
    if (!await autosave()) return;
    if (sectionIndex >= visibleSections.length - 1) {
      setStage("review");
    } else {
      setSectionIndex((current) => current + 1);
      window.scrollTo({top: 0, behavior: "smooth"});
    }
  }

  async function uploadAnswer(
    question: PublicFormQuestion,
    files: Array<{blob: Blob; name: string}>
  ) {
    const current = draftRef.current;
    if (files.length === 0) return;
    const generation = authGenerationRef.current;
    const stillOwnsDraft = () => generation === authGenerationRef.current &&
      draftRef.current?.draftId === current?.draftId;
    const failed = (reason: string) => setUploads((value) => ({
      ...value,
      [question.questionId]: {status: "error", label: reason},
    }));
    const problem = question.kind === "signature" ? null : uploadProblem(question, files);
    if (problem || !current) {
      failed(problem ?? (form?.definition.identityPolicy === "phoneVerified" && !verifiedPhone ?
        publicFormsCopy.uploadNeedsPhone : publicFormsCopy.uploadFailed));
      return;
    }
    setUploads((value) => ({
      ...value,
      [question.questionId]: {
        status: "uploading",
        label: publicFormsCopy.uploadingFile,
      },
    }));
    try {
      const assetIds: string[] = [];
      for (const file of files) {
        const sha256 = await sha256Hex(file.blob);
        if (!stillOwnsDraft()) return;
        const intent = await createOrganizerFormAssetIntent({
          draftId: current.draftId,
          draftToken: current.draftToken,
          questionId: question.questionId,
          requestId: randomId(),
          originalFileName: file.name,
          contentType: uploadContentType(file.blob.type)!,
          sizeBytes: file.blob.size,
          sha256,
        });
        if (!stillOwnsDraft()) return;
        await uploadOrganizerFormAsset(intent, file.blob);
        if (!stillOwnsDraft()) return;
        await finalizeOrganizerFormAsset({
          draftId: current.draftId,
          draftToken: current.draftToken,
          assetId: intent.assetId,
          uploadToken: intent.uploadToken,
        });
        if (!stillOwnsDraft()) return;
        assetIds.push(intent.assetId);
      }
      updateAnswer(
        question.questionId,
        question.kind === "signature" ? assetIds[0] : assetIds
      );
      setUploads((value) => ({
        ...value,
        [question.questionId]: {
          status: "ready",
          label: question.kind === "signature" ?
            publicFormsCopy.signatureReady : publicFormsCopy.uploadedFile,
        },
      }));
      setStatus({message: "", tone: ""});
    } catch (error) {
      if (stillOwnsDraft()) failed(publicFormError(error, publicFormsCopy.uploadFailed));
    }
  }

  function removeUpload(questionId: string) {
    updateAnswer(questionId, []);
    setUploads(({[questionId]: _removed, ...others}) => others);
  }

  function previousSection() {
    if (sectionIndex === 0) return;
    setSectionIndex((current) => Math.max(0, current - 1));
    window.scrollTo({top: 0, behavior: "smooth"});
  }

  async function submit() {
    if (reuseFlightRef.current !== null) return;
    const questions = visibleSections.flatMap((section) => section.questions);
    const nextErrors = validatePublicFormAnswers(questions, answers);
    setErrors(nextErrors);
    if (Object.keys(nextErrors).length > 0) {
      setStage("form");
      setSectionIndex(sectionForFirstError(visibleSections, nextErrors));
      return;
    }
    if (!consentRef.current) {
      setStatus({message: "", tone: ""});
      setConsentMissing(true);
      return;
    }
    if (!draftRef.current && formRef.current?.definition.identityPolicy ===
        "phoneVerified") {
      setStatus({message: publicFormsCopy.phoneVerificationRequired,
        tone: "is-error"});
      setSectionIndex(0);
      setStage("form");
      return;
    }
    if (formRef.current?.messagingOffer?.termsVersion === "form-whatsapp-v2" &&
        hasSelectedPurpose(messagingRef.current) &&
        !hasMessagingEndpoint(formRef.current, answersRef.current,
          userRef.current?.phoneNumber ?? null)) {
      setStatus({message: publicFormsCopy.messagingPhoneRequired,
        tone: "is-error"});
      return;
    }
    const generation = authGenerationRef.current;
    setStatus({message: "", tone: ""});
    const paid = formRef.current?.definition.payment ? userRef.current?.uid : undefined;
    let asked = false;
    const send = async () => {
      await flushSave().catch((error: unknown) => {
        // Sent before without an answer: asking again returns what became of it.
        if (!askedToSendRef.current || errorCode(error) !== "functions/failed-precondition") throw error;
      });
      if (generation !== authGenerationRef.current) return;
      const current = draftRef.current;
      if (!current) throw new Error(publicFormsCopy.genericError);
      const payload = {
        draftId: current.draftId,
        draftToken: current.draftToken,
        expectedRevision: current.revision,
        requestId: submitRequestIdRef.current,
      };
      if (current.form.messagingOffer?.termsVersion === "form-whatsapp-v2" &&
          hasSelectedPurpose(messagingRef.current)) {
        writeFormStorage("local", consentIntentHintKey(publicFormId),
          JSON.stringify({draftId: current.draftId,
            versionId: current.form.versionId, responseId: null}));
      } else {
        removeFormStorage("local", consentIntentHintKey(publicFormId));
      }
      asked = true;
      askedToSendRef.current = true;
      if (current.form.definition.payment) {
        const uid = userRef.current?.uid;
        if (!uid) throw new Error(publicFormsCopy.identityTitle);
        await guarded(() => payments.prepare(payload, uid));
      } else {
        const submitted = await guarded(() => submitOrganizerFormResponse(payload));
        if (generation === authGenerationRef.current) acceptReceipt(submitted);
      }
    };
    await actionMutation.mutateAsync(() => send().catch(async (error: unknown) => {
      if (generation !== authGenerationRef.current) return;
      const unknown = asked && unknownOutcome(error);
      if (paid && unknown) {
        // The payment page checks on it.
        payments.report(error);
        return;
      }
      if (paid && asked) {
        payments.forget();
        setStage("review");
        // A payment that exists decides, whatever became of the form.
        if (await resumePayment(paid)) return;
      }
      const latest = await readAgain(error);
      if (generation !== authGenerationRef.current || showIfClosed(latest)) return;
      if (latest && latest.versionId !== draftRef.current?.form.versionId) {
        await moveToVersion(latest);
        return;
      }
      setStatus({message: unknown ? publicFormsCopy.sendUnconfirmed :
        publicFormError(error, publicFormsCopy.sendFailed), tone: "is-error"});
    })).catch(() => undefined);
  }

  /** Starts over on the form as it is now, with every answer it still asks for. */
  async function moveToVersion(latest: PublicOrganizerForm) {
    const changed = formRef.current?.versionId !== latest.versionId;
    forgetDraft();
    const kinds = new Map(latest.definition.sections.flatMap((section) => section.questions)
      .map((question) => [question.questionId, question.kind]));
    const before = new Map((formRef.current?.definition.sections ?? []).flatMap((section) => section.questions)
      .map((question) => [question.questionId, question.kind]));
    // Files belong to the draft they were sent with.
    answersRef.current = Object.fromEntries(Object.entries(answersRef.current).filter(([id]) => {
      const kind = kinds.get(id);
      return kind === before.get(id) && kind !== "file" && kind !== "signature";
    }));
    setAnswers(answersRef.current);
    setUploads({});
    // They agreed to the earlier version's words.
    if (changed) {
      consentRef.current = false;
      setConsentAccepted(false);
      groupingRef.current = untouchedGrouping;
    }
    formRef.current = latest;
    setForm(latest);
    setSectionIndex(0);
    await startDraft(latest);
    if (changed && draftRef.current) setStatus({message: publicFormsCopy.formChanged, tone: ""});
  }

  /** Reads a form that didn't load again; answers typed before signing in stay. */
  function retryLoading() {
    setStatus({message: "", tone: ""});
    setBlocked(null);
    setStage("loading");
    if (formRef.current) void startDraft(formRef.current);
    else setLoadAttempt((attempt) => attempt + 1);
  }

  /** Starts an empty form after one this browser has used up. */
  function startAgain() {
    forgetDraft();
    retryLoading();
  }

  /** From the closed page back to the answers, once the form takes them again. */
  async function retryClosed() {
    setStatus({message: "", tone: ""});
    await actionMutation.mutateAsync(async () => {
      const latest = await getPublicOrganizerForm({publicFormId, sourceToken});
      if (latest.availabilityStatus !== "active") {
        setStatus({message: publicFormsCopy.stillClosed, tone: ""});
        return;
      }
      const started = draftRef.current;
      if (!started || started.form.versionId !== latest.versionId) {
        await moveToVersion(latest);
        return;
      }
      formRef.current = latest;
      setForm(latest);
      setStage("review");
    }).catch(() => undefined);
  }

  function backToAnswers() {
    setStatus({message: "", tone: ""});
    setStage("review");
  }

  async function withdraw() {
    if (!receipt) return;
    await actionMutation.mutateAsync(async () => {
      await withdrawOrganizerFormResponse({
        responseId: receipt.responseId,
        withdrawalToken: receipt.withdrawalToken,
        requestId: randomId(),
      });
      clearReceipt(publicFormId);
      forgetDraft();
      setConsentActivationResponseId(null);
      setStage("withdrawn");
    }).catch(() => undefined);
  }

  async function promoteSelectedConsent(verifiedUser: User) {
    const submitted = receiptRef.current;
    if (!submitted) return;
    const result = await promoteFormCommunicationIntent({
      responseId: submitted.responseId,
      withdrawalToken: submitted.withdrawalToken,
      requestId: randomId(),
    });
    persistReceipt(publicFormId, submitted, verifiedUser.uid);
    removeFormStorage("local", consentIntentHintKey(publicFormId));
    setConsentActivationResponseId(null);
    userRef.current = verifiedUser;
    promotingConsentRef.current = false;
    setVerifyingConsent(false);
    setStage("complete");
    setStatus({tone: "", message: result.promotedPurposes.length > 0 ?
      publicFormsCopy.messagingActivated : publicFormsCopy.messagingNoChange});
  }

  async function startConsentPromotion() {
    if (!receiptRef.current ||
        consentActivationResponseId !== receiptRef.current.responseId) {
      return;
    }
    const currentUser = userRef.current;
    if (currentUser?.phoneNumber) {
      try {
        await actionMutation.mutateAsync(() =>
          promoteSelectedConsent(currentUser));
        return;
      } catch {
        // A signed-in number can differ from the one on this response.
      }
    }
    promotingConsentRef.current = true;
    setVerifyingConsent(true);
    setStatus({tone: "", message: publicFormsCopy.messagingVerifyHelp});
    setStage("identity");
  }

  async function restartAfterPayment() {
    await actionMutation.mutateAsync(async () => {
      if (!await payments.restart()) return;
      forgetDraft();
      recoveringPaymentRef.current = false;
      setRecoveringPayment(false);
      clearReceipt(publicFormId);
      setConsentActivationResponseId(null);
      const current = await getPublicOrganizerForm({publicFormId, sourceToken});
      formRef.current = current;
      setForm(current);
      setSectionIndex(0);
      if (current.availabilityStatus !== "active") setStage("unavailable");
      else await startDraft(current);
    }).catch(() => undefined);
  }

  function recoverPayment() {
    recoveringPaymentRef.current = true;
    setRecoveringPayment(true);
    setStatus({message: "", tone: ""});
    if (userRef.current && formRef.current) {
      setStage("loading");
      void startDraft(formRef.current);
    }
    else setStage("identity");
  }

  return {
    canReuseAnswers,
    openAnswerReuse,
    dismissAnswerReuse,
    reuseOpen,
    reuseSources,
    reuseSourceId,
    chooseReuseSource,
    reusePreview,
    reuseSelectedIds,
    reusePending,
    reuseStatus,
    reuseActivity,
    previewReusableAnswers,
    selectReusableAnswer,
    acceptReusableAnswers,
    activeSection,
    answers,
    blurQuestion,
    code,
    consentAccepted,
    consentMissing,
    hasDraft: draft !== null,
    blocked,
    startAgain,
    backToAnswers,
    retryLoading,
    retryClosed,
    removeUpload,
    saveError,
    messagingChoices,
    groupingChoices,
    updateGroupingOptOut,
    updateGroupingAllowed,
    messagingEndpointAvailable: form !== null &&
      hasMessagingEndpoint(form, answers, userRef.current?.phoneNumber ?? null),
    embed,
    email,
    errors,
    form,
    handleCodeSubmit,
    handleEmailSubmit,
    handlePhoneSubmit,
    nextSection,
    pending,
    payments,
    pendingConsentResponseId: consentActivationResponseId,
    phoneFailed: phoneFailed && status.tone === "is-error",
    phoneNumber,
    verificationStep,
    verifiedPhone,
    previousSection,
    receipt,
    restartAfterPayment,
    recoverPayment,
    recoveringPayment,
    recaptchaContainerId,
    resetPhoneVerification,
    resendIn,
    resendCode,
    changePhoneNumber,
    resendEmailLink,
    changeEmail,
    saveState,
    sectionIndex,
    setCode,
    setEmail,
    setPhoneNumber,
    setSectionIndex,
    setStage,
    stage,
    status,
    startConsentPromotion,
    submit,
    updateAnswer,
    updateConsent,
    updateMessagingChoice,
    uploadAnswer,
    uploadInProgress,
    uploads,
    visibleSections,
    verifyingConsent,
    withdraw,
  };
}

async function sha256Hex(blob: Blob) {
  const digest = await globalThis.crypto.subtle.digest(
    "SHA-256",
    await blob.arrayBuffer()
  );
  return [...new Uint8Array(digest)]
    .map((value) => value.toString(16).padStart(2, "0"))
    .join("");
}

function stableStartRequestId(publicFormId: string, fallback: string) {
  const key = `catch:form:${publicFormId}:start`;
  const existing = readFormStorage("session", key);
  if (existing) return existing;
  writeFormStorage("session", key, fallback);
  return fallback;
}

function emailStorageKey(publicFormId: string) {
  return `catch:form:${publicFormId}:email`;
}

function persistReceipt(
  publicFormId: string,
  receipt: PublicOrganizerFormReceipt,
  ownerUid: string | null
) {
  writeFormStorage("local",
    `catch:form:${publicFormId}:receipt`,
    JSON.stringify({...receipt, cacheOwnerUid: ownerUid})
  );
}

function clearReceipt(publicFormId: string) {
  removeFormStorage("local", `catch:form:${publicFormId}:receipt`);
  removeFormStorage("local", consentIntentHintKey(publicFormId));
}

function consentIntentHintKey(publicFormId: string) {
  return `catch:form:${publicFormId}:consent-intent-hint`;
}

function hasSelectedPurpose(value: MessagingChoices): boolean {
  return value.termsVersion === "form-whatsapp-v2" &&
    (value.organizerOperationsWhatsapp === true ||
      value.organizerMarketingWhatsapp === true ||
      value.catchMarketingWhatsapp === true);
}

function pendingConsentHint(publicFormId: string): Record<string, unknown> | null {
  const encoded = readFormStorage("local", consentIntentHintKey(publicFormId));
  if (!encoded) return null;
  try {
    const parsed: unknown = JSON.parse(encoded);
    return isRecord(parsed) ? parsed : null;
  } catch {
    return null;
  }
}

function isPendingConsentResponse(publicFormId: string,
  receipt: PublicOrganizerFormReceipt): boolean {
  const hint = pendingConsentHint(publicFormId);
  return receipt.status === "submitted" &&
    hint?.responseId === receipt.responseId &&
    hint.versionId === receipt.versionId;
}

function bindPendingConsentResponse(publicFormId: string,
  receipt: PublicOrganizerFormReceipt,
  draft: PublicOrganizerFormDraft | null): boolean {
  const hint = pendingConsentHint(publicFormId);
  if (!hint || hint.versionId !== receipt.versionId ||
      (hint.responseId !== null && hint.responseId !== receipt.responseId) ||
      (draft && hint.draftId !== draft.draftId)) return false;
  writeFormStorage("local", consentIntentHintKey(publicFormId),
    JSON.stringify({...hint, responseId: receipt.responseId}));
  return true;
}

function storedReceipt(publicFormId: string, ownerUid: string | null = null): PublicOrganizerFormReceipt | null {
  const value = readFormStorage("local",
    `catch:form:${publicFormId}:receipt`
  );
  if (!value) return null;
  try {
    const parsed: unknown = JSON.parse(value);
    if (!isRecord(parsed) || typeof parsed.responseId !== "string" ||
        typeof parsed.formId !== "string" ||
        typeof parsed.versionId !== "string" ||
        parsed.status !== "submitted" ||
        typeof parsed.submittedAtMillis !== "number" ||
        !(parsed.withdrawalToken === null ||
          typeof parsed.withdrawalToken === "string") ||
        !isRecord(parsed.completion)) return null;
    // Legacy anonymous receipts retain their bearer withdrawal token. Verified
    // receipts need an explicit matching cache owner; never restore on sign-out.
    if ("cacheOwnerUid" in parsed ? parsed.cacheOwnerUid !== ownerUid :
        parsed.withdrawalToken === null) return null;
    return parsed as PublicOrganizerFormReceipt;
  } catch {
    return null;
  }
}

function hasMessagingEndpoint(form: PublicOrganizerForm,
  answers: PublicFormAnswers, verifiedPhone: string | null): boolean {
  if (form.definition.identityPolicy !== "anonymous" &&
      verifiedPhone && /^\+[1-9][0-9]{6,14}$/u.test(verifiedPhone)) {
    return true;
  }
  const question = form.definition.sections.flatMap((section) =>
    section.questions).find((candidate) =>
    candidate.canonicalFieldId === "phoneNumber");
  const answer = question ? answers[question.questionId] : null;
  return typeof answer === "string" && catchPhoneE164(answer, activePhoneCountry) !== null;
}

function sectionForFirstError(
  sections: ReturnType<typeof visiblePublicFormSections>,
  errors: Record<string, string>
) {
  const index = sections.findIndex((section) =>
    section.questions.some((question) => question.questionId in errors));
  return index < 0 ? 0 : index;
}

/** The server's own refusal, which shares its code with a call that took too long. */
function draftExpired(error: unknown): boolean {
  return errorCode(error) === "functions/deadline-exceeded" && error instanceof Error && /expired/u.test(error.message);
}

/** Whether the server may have done it all the same: no reply, or none that says. */
function unknownOutcome(error: unknown): boolean {
  return !draftExpired(error) && /^(?:|functions\/(?:internal|unknown|unavailable|cancelled|data-loss|deadline-exceeded))$/u.test(errorCode(error));
}

function sameAnswers(one: Record<string, unknown>, other: Record<string, unknown>): boolean {
  const ordered = (answers: Record<string, unknown>) =>
    JSON.stringify(Object.entries(answers).sort(([a], [b]) => a < b ? -1 : 1));
  return ordered(one) === ordered(other);
}

function publicFormError(error: unknown, fallback: string = publicFormsCopy.genericError) {
  const problem = errorCode(error).startsWith("auth/") ? phoneCodeProblem(error) : null;
  return problem ? phoneCodeCopy[problem] : errorText(error, fallback);
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}
