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
  answerSummary,
  groupingNeedsOwnYes,
  isEmptyAnswer,
  isUploadQuestion,
  savablePublicFormAnswers,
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

/** Nothing left behind: what a move to another draft starts from. */
const settled = {changed: false, typed: false, lost: false, files: false, expired: false};

/** What one save holds, to tell it from another tab's. */
type Saved = Pick<PublicOrganizerFormDraft, "answers" | "consentAccepted" | "messagingChoices" | "groupingChoices">;

/** An answer as this tab keeps it, since an earlier version's draft can't be read anymore. */
interface KeptAnswer {id: string; kind: string; label: string; text: string; answer: PublicFormAnswer}
interface KeptAnswers {
  uid: string | null;
  draftId: string;
  versionId: string;
  answers: KeptAnswer[];
  hadFiles: boolean;
  unplaced: UnplacedAnswer[];
}
interface UnplacedAnswer {label: string; value: string}

/** A Send that got no answer: what it asked with, until the server says what became of it. */
interface UnansweredSend {
  payload: Parameters<typeof submitOrganizerFormResponse>[0];
  answers: PublicFormAnswers;
  messaging: MessagingChoices;
  grouping: GroupingChoices;
}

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
  /** What the guest answered that the form's new version has no place for, to read. */
  const [unplacedAnswers, setUnplaced] = useState<UnplacedAnswer[]>([]);
  const unplacedRef = useRef<UnplacedAnswer[]>([]);
  const setUnplacedAnswers = useCallback((unplaced: UnplacedAnswer[]) => {
    unplacedRef.current = unplaced;
    setUnplaced(unplaced);
  }, []);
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
   * read, too many people are opening it at once, or the draft this browser
   * started is spent.
   */
  const [blocked, setBlocked] = useState<"load" | "busy" | "used" | null>(null);
  const [busyRound, setBusyRound] = useState(0);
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
  /** Each save whose reply never came, since the last that worked. */
  const unconfirmedSavesRef = useRef<Saved[]>([]);
  const saveChainRef = useRef<Promise<void>>(Promise.resolve());
  const startPromiseRef = useRef<Promise<void> | null>(null);
  const submitRequestIdRef = useRef(randomId());
  /** A locked draft may mean that this arrived. Payments keep their own. */
  const unansweredSendRef = useRef<UnansweredSend | null>(null);
  /** What the next draft's page tells: the form changed, or files left with the last draft. */
  const movedRef = useRef({...settled});
  /** The one check on an unanswered Send under way. */
  const settlingRef = useRef<Promise<boolean> | null>(null);
  /** They read that another tab changed the answers, so the next Send means the ones here. */
  const toldOfOtherTabRef = useRef(false);
  const advancingRef = useRef(false);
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
    removeFormStorage("session", keptAnswersKey(publicFormId));
    setUnplacedAnswers([]);
    setStage(submitted.status === "withdrawn" ? "withdrawn" : "complete");
    setStatus({message: "", tone: ""});
  }, [publicFormId, setUnplacedAnswers]);
  const payments = usePublicFormPayment(publicFormId, showPayment, acceptReceipt, (error) =>
    actionMutation.mutateAsync(() => returnToAnswers(error, userRef.current?.uid)).catch(() => undefined));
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
    visiblePublicFormSections(form.definition, savablePublicFormAnswers(form.definition, answers)) : [], [answers, form]);
  const activeSection = visibleSections[Math.min(
    sectionIndex,
    Math.max(0, visibleSections.length - 1)
  )] ?? null;
  const guarded = useGuardedRequest();

  /** The form as it is now, after a refusal that a closed or changed form explains. */
  const readAgain = useCallback(async (error: unknown) =>
    formRef.current && ["functions/failed-precondition", "functions/not-found", "functions/already-exists"]
      .includes(errorCode(error)) ?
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
    setBlocked(null);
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

  /** The next draft is a new one, not the one this browser started before. Its files stay behind with it. */
  const forgetDraft = useCallback(() => {
    removeFormStorage("session", `catch:form:${publicFormId}:start`);
    startRequestIdRef.current = randomId();
    submitRequestIdRef.current = randomId();
    unansweredSendRef.current = null;
    unconfirmedSavesRef.current = [];
    toldOfOtherTabRef.current = false;
    draftRef.current = null;
    setDraft(null);
    const files = new Set(formRef.current?.definition.sections.flatMap((section) => section.questions)
      .filter(isUploadQuestion).map((question) => question.questionId));
    const entries = Object.entries(answersRef.current);
    if (entries.some(([id, answer]) => files.has(id) && !isEmptyAnswer(answer))) movedRef.current.files = true;
    answersRef.current = Object.fromEntries(entries.filter(([id]) => !files.has(id)));
    setAnswers(answersRef.current);
    setUploads({});
  }, [publicFormId]);

  /** Carries answers given to an earlier version into [latest]; the rest can still be read. */
  const placeAnswers = useCallback((given: KeptAnswer[], latest: PublicOrganizerForm) => {
    const kinds = new Map(latest.definition.sections.flatMap((section) => section.questions)
      .map((question) => [question.questionId, question.kind as string]));
    const fits = ({id, kind}: KeptAnswer) => kinds.get(id) === kind;
    const unplaced = given.filter((item) => !fits(item) && !isEmptyAnswer(item.answer));
    movedRef.current = {...movedRef.current, changed: true,
      typed: movedRef.current.typed || given.some(({answer}) => !isEmptyAnswer(answer)),
      lost: movedRef.current.lost || unplaced.length > 0};
    if (unplaced.length > 0) {
      setUnplacedAnswers([...unplacedRef.current, ...unplaced.map(({label, text}) => ({label, value: text}))]);
    }
    // An answer they cleared stays cleared.
    answersRef.current = Object.fromEntries(given.filter(fits).map(({id, answer}) => [id, answer]));
    setAnswers(answersRef.current);
  }, [setUnplacedAnswers]);

  /** Puts the form as it is now on the page, with every answer it still asks for. */
  const showForm = useCallback((latest: PublicOrganizerForm) => {
    const known = formRef.current;
    formRef.current = latest;
    setForm(latest);
    if (!known || known.versionId === latest.versionId) return;
    placeAnswers(keptAnswersOf(known, answersRef.current), latest);
    // They agreed to the earlier version's words.
    consentRef.current = false;
    setConsentAccepted(false);
    groupingRef.current = untouchedGrouping;
    setSectionIndex(0);
  }, [placeAnswers]);

  const startDraft = useCallback(async (asked: PublicOrganizerForm) => {
    let nextForm = asked;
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
        const open = nextForm.availabilityStatus === "active";
        if (recoveringPaymentRef.current || !open) {
          setStage("unavailable");
          if (recoveringPaymentRef.current) setStatus({tone: "", message:
            publicFormsCopy.paymentRecoveryEmpty});
          // An open form can still be filled, so the page offers to try it again.
          setBlocked((reason) => open ? reason ?? "load" : null);
          if (open) {
            recoveringPaymentRef.current = false;
            setRecoveringPayment(false);
          }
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
        if (started.form.versionId !== nextForm.versionId) {
          // Published while the page was open: the draft asks the new version's questions.
          nextForm = started.form;
          showForm(nextForm);
        }
        // After a reload, what they had answered is only with this tab.
        const kept = keptAnswers(publicFormId);
        if (kept && kept.uid === draftOwner(nextForm, userRef.current) && Object.keys(answersRef.current).length === 0) {
          setUnplacedAnswers(kept.unplaced);
          if (kept.draftId !== started.draftId) {
            if (kept.versionId !== started.form.versionId) placeAnswers(kept.answers, started.form);
            else {
              answersRef.current = Object.fromEntries(kept.answers.map(({id, answer}) => [id, answer]));
              movedRef.current.expired = true;
            }
            movedRef.current.files = kept.hadFiles;
          }
        }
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
        const moved = movedRef.current;
        movedRef.current = {...settled};
        setStatus({tone: "", message: moved.changed && (moved.typed || moved.files) ?
          moved.lost ? publicFormsCopy.formChangedLost :
            moved.files ? publicFormsCopy.formChangedFiles : publicFormsCopy.formChanged :
          moved.files ? publicFormsCopy.filesDropped : moved.expired ? publicFormsCopy.draftExpired : ""});
        setBlocked(null);
        setStage("form");
      } catch (error) {
        if (generation !== authGenerationRef.current) return;
        const latest = await readAgain(error);
        if (generation !== authGenerationRef.current || showIfClosed(latest)) return;
        setStatus({message: publicFormError(error), tone: "is-error"});
        const policy = nextForm.definition.identityPolicy;
        // A spent draft: sent already, or withdrawn.
        const used = !checkingPayment && draftSpent(error);
        // Crowding is counted for everyone who isn't signed in; an account has its own count.
        const notLoaded = loadProblem(error) && userRef.current ? "load" : loadProblem(error);
        // Signed in, a missing answer is no reason to ask who they are again.
        const stopped = used || policy === "anonymous" ||
          (userRef.current !== null && (checkingPayment || notLoaded !== null));
        setBlocked(used ? "used" : stopped ? notLoaded : null);
        setStage(stopped ? "unavailable" : policy === "phoneVerified" ? "form" : "identity");
      }
    })();
    startPromiseRef.current = operation;
    try {
      await operation;
    } finally {
      if (startPromiseRef.current === operation) startPromiseRef.current = null;
    }
  }, [forgetDraft, placeAnswers, publicFormId, readAgain, resumePayment, setUnplacedAnswers, showForm, showIfClosed, sourceToken]);

  // While a form is crowded it opens by itself; the delays differ so that everyone isn't back at once.
  useEffect(() => {
    if (blocked !== "busy" || stage !== "unavailable") return undefined;
    const timer = window.setTimeout(() => {
      setBusyRound((round) => round + 1);
      if (formRef.current) void startDraft(formRef.current);
      else setLoadAttempt((attempt) => attempt + 1);
    }, 4000 + Math.random() * 4000);
    return () => window.clearTimeout(timer);
  }, [blocked, busyRound, stage, startDraft]);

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
    setUnplacedAnswers([]);
    setErrors({});
    setSectionIndex(0);
    setUploads({});
    setSaveError("");
    setConsentMissing(false);
    setBlocked(null);
    unansweredSendRef.current = null;
    unconfirmedSavesRef.current = [];
    toldOfOtherTabRef.current = false;
    movedRef.current = {...settled};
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
          // Signed out: the next person at this screen finds nothing.
          if (userRef.current) removeFormStorage("session", keptAnswersKey(publicFormId));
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
          unansweredSendRef.current = null;
          unconfirmedSavesRef.current = [];
          toldOfOtherTabRef.current = false;
          movedRef.current = {...settled};
          settlingRef.current = null;
          setUnplacedAnswers([]);
          setSaveState("idle");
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
        setBlocked(loadProblem(error));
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
  }, [loadAttempt, publicFormId, resetPaymentSession, setUnplacedAnswers, sourceToken, startDraft]);

  /** Saves the page's answers; [replace] when they were told of another tab's and want these. */
  const flushSave = useCallback((replace = false) => {
    const generation = authGenerationRef.current;
    const operation = async () => {
      if (generation !== authGenerationRef.current) return;
      const current = draftRef.current;
      if (!current || current.form.versionId !== formRef.current?.versionId) {
        setSaveState("idle");
        return;
      }
      setSaveState("saving");
      const savedAnswers = {...savablePublicFormAnswers(formRef.current.definition, answersRef.current)};
      const savedConsent = consentRef.current;
      const savedMessaging = {...messagingRef.current};
      const savedGrouping = groupingRef.current;
      // Sent only by a form that shows the line, so its absence means the
      // guest was never told.
      const tellsGrouping = current.form.definition.sections.some((section) =>
        section.questions.some(shapesGroups));
      const unconfirmed = unconfirmedSavesRef.current;
      const saving: Saved = {answers: savedAnswers, consentAccepted: savedConsent,
        ...(current.form.messagingOffer ? {messagingChoices: savedMessaging} : {}),
        ...(tellsGrouping ? {groupingChoices: savedGrouping} : {})};
      const save = (expectedRevision: number) => saveOrganizerFormResponseDraft({
        draftId: current.draftId,
        draftToken: current.draftToken,
        expectedRevision,
        ...saving,
      }).catch((error: unknown) => {
        if (unknownOutcome(error)) unconfirmed.push(saving);
        throw error;
      });
      try {
        const saved = await save(current.revision).catch(async (error: unknown) => {
          const requestId = draftStartRequestIdRef.current;
          if ((unconfirmed.length === 0 && !replace) || !requestId ||
              errorCode(error) !== "functions/aborted") throw error;
          // The reply to an earlier save was lost, not the save: go on from
          // it, unless another tab has changed the answers since.
          const stored = await beginOrganizerFormResponse({publicFormId, sourceToken, requestId});
          if (stored.draftId !== current.draftId) throw error;
          if (!replace && !unconfirmed.some((earlier) => sameSaved(stored, earlier))) {
            unconfirmed.length = 0;
            throw error;
          }
          return save(stored.revision);
        });
        if (generation !== authGenerationRef.current ||
            draftRef.current?.draftId !== current.draftId) return;
        unconfirmedSavesRef.current = [];
        toldOfOtherTabRef.current = false;
        // A draft that still takes answers was never sent.
        unansweredSendRef.current = null;
        const updated = {...current, revision: saved.revision,
          expiresAtMillis: saved.expiresAtMillis,
          answers: savedAnswers,
          consentAccepted: savedConsent,
          messagingChoices: savedMessaging,
          ...(tellsGrouping ? {groupingChoices: savedGrouping} : {})};
        draftRef.current = updated;
        setDraft(updated);
        writeFormStorage("session", keptAnswersKey(publicFormId), JSON.stringify({
          uid: draftOwner(current.form, userRef.current), draftId: current.draftId,
          versionId: current.form.versionId,
          answers: keptAnswersOf(formRef.current ?? current.form, savedAnswers),
          hadFiles: (formRef.current ?? current.form).definition.sections.some((section) => section.questions.some((question) =>
            isUploadQuestion(question) && !isEmptyAnswer(savedAnswers[question.questionId]))),
          unplaced: unplacedRef.current,
        } satisfies KeptAnswers));
        setSaveState("saved");
        setSaveError("");
      } catch (error) {
        if (generation !== authGenerationRef.current) return;
        setSaveState("idle");
        setSaveError(changedElsewhere(error) ? publicFormsCopy.otherTabSave :
          publicFormError(error, publicFormsCopy.saveFailed));
        throw error;
      }
    };
    const next = saveChainRef.current.then(operation, operation);
    saveChainRef.current = next.catch(() => undefined);
    return next;
  }, [publicFormId, sourceToken]);

  /** Shows the receipt another tab keeps where this one can read it, and says whose answers count. */
  const showSentElsewhere = useCallback(() => {
    const sent = storedReceipt(publicFormId, userRef.current?.uid ?? null);
    if (formRef.current?.definition.payment || !sent || sent.formId !== formRef.current?.formId) return false;
    acceptReceipt(sent);
    setStatus({message: publicFormsCopy.sentFromOtherTab, tone: ""});
    return true;
  }, [acceptReceipt, publicFormId]);

  /**
   * Asks again about a Send that got no answer: true once it turns out to
   * have arrived, with the page saying what of it can't be changed anymore.
   */
  const checkSend = useCallback(async (sent: UnansweredSend) => {
    if (showSentElsewhere()) return true;
    const generation = authGenerationRef.current;
    let submitted: PublicOrganizerFormReceipt;
    try {
      submitted = await guarded(() => submitOrganizerFormResponse(sent.payload));
    } catch (error) {
      if (!neverSent(error)) throw error;
      unansweredSendRef.current = null;
      return false;
    }
    if (generation !== authGenerationRef.current || !formRef.current) return true;
    unansweredSendRef.current = null;
    const [then, now] = [sent.messaging, messagingRef.current];
    const takenBack = (Object.keys(then) as Array<keyof MessagingChoices>)
      .some((choice) => then[choice] === true && now[choice] !== true);
    const needsActivation = then.termsVersion === "form-whatsapp-v2";
    // Never offer to turn on a yes that was taken back.
    if (takenBack) removeFormStorage("local", consentIntentHintKey(publicFormId));
    acceptReceipt(submitted);
    const changed = !sameAnswers(sent.answers, savablePublicFormAnswers(formRef.current.definition, answersRef.current)) ||
      !sameAnswers({...then}, {...now}) || !sameAnswers({...sent.grouping}, {...groupingRef.current});
    setStatus({tone: "", message: [
      ...(changed ? [publicFormsCopy.earlierSent] : []),
      ...(takenBack ? [needsActivation ? publicFormsCopy.earlierWhatsappOff : publicFormsCopy.earlierWhatsappOn] : []),
    ].join(" ")});
    return true;
  }, [acceptReceipt, guarded, publicFormId, showSentElsewhere]);
  const settleSend = useCallback(async () => {
    const sent = unansweredSendRef.current;
    if (!sent) {
      // Another save found it out first.
      if (receiptRef.current) setStage("complete");
      return receiptRef.current !== null;
    }
    const check = settlingRef.current ?? checkSend(sent);
    settlingRef.current = check;
    try {
      return await check;
    } finally {
      if (settlingRef.current === check) settlingRef.current = null;
    }
  }, [checkSend]);

  /** Starts over on the form as it is now, with every answer it still asks for. */
  const moveToVersion = useCallback(async (latest: PublicOrganizerForm) => {
    forgetDraft();
    // A closed form keeps the questions they answered.
    if (showIfClosed(latest)) return;
    showForm(latest);
    setSectionIndex(0);
    await startDraft(latest);
  }, [forgetDraft, showForm, showIfClosed, startDraft]);

  /** Goes where a refusal leads: a new draft, the receipt, the closed page or the form's new version. False when it leads nowhere. */
  const followRefusal = useCallback(async (error: unknown) => {
    const known = formRef.current;
    if (!known) return false;
    if (draftGone(error)) {
      movedRef.current.expired = true;
      forgetDraft();
      await startDraft(known);
      return true;
    }
    if (draftSpent(error)) {
      if (!showSentElsewhere()) {
        setStatus({message: "", tone: ""});
        setBlocked("used");
        setStage("unavailable");
      }
      return true;
    }
    const generation = authGenerationRef.current;
    const latest = await readAgain(error);
    if (generation !== authGenerationRef.current || showIfClosed(latest)) return true;
    if (!latest || latest.versionId === formRef.current?.versionId) return false;
    await moveToVersion(latest);
    return true;
  }, [forgetDraft, moveToVersion, readAgain, showIfClosed, showSentElsewhere, startDraft]);

  /** Saves as the guest goes on; false once that leads to another page. */
  const autosave = useCallback(async () => {
    const generation = authGenerationRef.current;
    try {
      await flushSave();
    } catch (error) {
      if (errorCode(error) === "functions/failed-precondition") {
        // With no answer yet, Send asks again.
        const arrived = await settleSend().catch(() => null);
        if (arrived !== false) return arrived === null;
      }
      if (generation !== authGenerationRef.current || await followRefusal(error)) return false;
    }
    return generation === authGenerationRef.current;
  }, [flushSave, followRefusal, settleSend]);

  useEffect(() => {
    if (dirtyRevision === 0 || stage !== "form" || !draftRef.current) return undefined;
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
    if (!activeSection || reuseFlightRef.current !== null || advancingRef.current) return;
    if (uploadInProgress) {
      setStatus({message: publicFormsCopy.uploadPending, tone: "is-error"});
      return;
    }
    const nextErrors = validatePublicFormAnswers(activeSection.questions, answers);
    setErrors(nextErrors);
    if (Object.keys(nextErrors).length > 0) return;
    advancingRef.current = true;
    const saved = await autosave().finally(() => {advancingRef.current = false;});
    if (!saved) return;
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
      // Another tab can have a draft of its own, so its receipt or payment comes first.
      if (showSentElsewhere() || (paid && await showPaidElsewhere(paid))) return;
      // One telling covers one Send.
      const replace = toldOfOtherTabRef.current;
      toldOfOtherTabRef.current = false;
      const arrived = await flushSave(replace).then(() => false, async (error: unknown) => {
        if (errorCode(error) !== "functions/failed-precondition" || !await settleSend()) throw error;
        return true;
      });
      if (arrived || generation !== authGenerationRef.current) return;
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
      if (current.form.definition.payment) {
        const uid = userRef.current?.uid;
        if (!uid) throw new Error(publicFormsCopy.identityTitle);
        await guarded(() => payments.prepare(payload, uid));
      } else {
        const sent = {payload, answers: current.answers, messaging: current.messagingChoices ?? messagingRef.current,
          grouping: current.groupingChoices ?? groupingRef.current};
        unansweredSendRef.current = sent;
        const submitted = await guarded(() => submitOrganizerFormResponse(payload)).catch((error: unknown) => {
          if (!unknownOutcome(error) && unansweredSendRef.current === sent) unansweredSendRef.current = null;
          throw error;
        });
        if (generation !== authGenerationRef.current) return;
        unansweredSendRef.current = null;
        acceptReceipt(submitted);
      }
    };
    await actionMutation.mutateAsync(() => oneTabAtATime(publicFormId, send).catch(async (error: unknown) => {
      if (generation !== authGenerationRef.current) return;
      if (paid && asked && unknownOutcome(error)) {
        // The payment page checks on it.
        payments.report(error);
        return;
      }
      // A draft that was locked before this Send asked for anything has another tab's payment.
      if (paid && !asked && errorCode(error) === "functions/failed-precondition" && await showPaidElsewhere(paid)) return;
      await returnToAnswers(error, asked ? paid : undefined);
    })).catch(() => undefined);
  }

  /** Shows a payment another tab began or finished, and says whose answers count. */
  async function showPaidElsewhere(uid: string) {
    const generation = authGenerationRef.current;
    if (!await payments.discover(uid)) return false;
    if (generation !== authGenerationRef.current) return true;
    setStatus({tone: "", message: receiptRef.current ? publicFormsCopy.sentFromOtherTab : publicFormsCopy.payingFromOtherTab});
    return true;
  }

  /** Back on the answers after a Send that didn't go through; [payer] may have a payment that did. */
  async function returnToAnswers(error: unknown, payer?: string) {
    const generation = authGenerationRef.current;
    if (payer) {
      payments.forget();
      setStage("review");
      // A payment that exists decides, whatever became of the form.
      if (await resumePayment(payer)) return;
    }
    if (generation !== authGenerationRef.current || await followRefusal(error)) return;
    // After a reload the answers are still with the draft.
    if (!draftRef.current && formRef.current) await startDraft(formRef.current);
    else if (changedElsewhere(error)) {
      // A draft that still changes was never sent.
      unansweredSendRef.current = null;
      toldOfOtherTabRef.current = true;
      setStatus({message: publicFormsCopy.otherTabSend, tone: "is-error"});
    } else {
      setStatus({message: unansweredSendRef.current ? publicFormsCopy.sendUnconfirmed :
        publicFormError(error, publicFormsCopy.sendFailed), tone: "is-error"});
    }
  }

  /** Reads a form that didn't load again; answers typed before signing in stay. */
  function retryLoading() {
    setStatus({message: "", tone: ""});
    setBlocked(null);
    recoveringPaymentRef.current = false;
    setRecoveringPayment(false);
    setStage("loading");
    if (formRef.current) void startDraft(formRef.current);
    else setLoadAttempt((attempt) => attempt + 1);
  }

  /** Starts an empty form after one this browser has used up. */
  function startAgain() {
    removeFormStorage("session", keptAnswersKey(publicFormId));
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
      removeFormStorage("session", keptAnswersKey(publicFormId));
      movedRef.current = {...settled};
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
      const current = await getPublicOrganizerForm({publicFormId, sourceToken});
      if (!await payments.restart()) return;
      recoveringPaymentRef.current = false;
      setRecoveringPayment(false);
      clearReceipt(publicFormId);
      setConsentActivationResponseId(null);
      await moveToVersion(current);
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
    unplacedAnswers,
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

/** Two tabs that send at once would both be new to the server; the later one waits, and finds the other's receipt. */
async function oneTabAtATime(publicFormId: string, send: () => Promise<void>): Promise<void> {
  // Older browsers have no locks.
  const locks = navigator.locks as LockManager | undefined;
  if (!locks) return send();
  let started = false;
  // A tab the phone put to sleep keeps its turn, so the wait ends. A Send slower than this can still be overtaken.
  const wait = new AbortController();
  const timer = setTimeout(() => wait.abort(), 75_000);
  try {
    await locks.request(`catch:form:${publicFormId}:send`, {signal: wait.signal}, () => {
      started = true;
      return send();
    });
  } catch (error) {
    // Refused without storage, or waited too long: this tab has sent nothing yet.
    if (started) throw error;
    await send();
  } finally {clearTimeout(timer);}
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

/** Whether the draft can take no more answers because it ran out. */
function draftGone(error: unknown): boolean {
  return draftExpired(error) ||
    (errorCode(error) === "functions/not-found" && error instanceof Error && /draft not found/u.test(error.message));
}

/** Whether another tab changed the draft. A changed payment account is refused with the same code. */
function changedElsewhere(error: unknown): boolean {
  return errorCode(error) === "functions/aborted" && error instanceof Error && /response changed/u.test(error.message);
}

/** Whether the draft can take no more answers because it was sent, withdrawn or has a payment. */
function draftSpent(error: unknown): boolean {
  return error instanceof Error && /(?:no longer|not) editable/u.test(error.message);
}

/** Whether the server may have done it all the same: no reply, or none that says. */
function unknownOutcome(error: unknown): boolean {
  return !draftExpired(error) && /^(?:|functions\/(?:internal|unknown|unavailable|cancelled|data-loss|deadline-exceeded))$/u.test(errorCode(error));
}

/** Why the form isn't there although it may be open, if [error] says so. */
function loadProblem(error: unknown): "load" | "busy" | null {
  return errorCode(error) === "functions/resource-exhausted" ? "busy" : unknownOutcome(error) ? "load" : null;
}

/** Whether a Send asked about again is refused, which the Send that arrived never is. */
function neverSent(error: unknown): boolean {
  return draftExpired(error) || ["aborted", "failed-precondition", "invalid-argument", "not-found",
    // Without an account, only the Send that arrived may read the response.
    "permission-denied"]
    .some((code) => errorCode(error) === `functions/${code}`);
}

function sameAnswers(one: Record<string, unknown>, other: Record<string, unknown>): boolean {
  const ordered = (answers: Record<string, unknown>) =>
    JSON.stringify(Object.entries(answers).sort(([a], [b]) => a < b ? -1 : 1));
  return ordered(one) === ordered(other);
}

function sameSaved(one: Saved, other: Saved): boolean {
  const yeses = (choices: object | undefined) => Object.entries(choices ?? {})
    .flatMap(([key, value]) => value === true ? [key] : Array.isArray(value) ? value : []).sort().join();
  return one.consentAccepted === other.consentAccepted && sameAnswers(one.answers, other.answers) &&
    yeses(one.messagingChoices) === yeses(other.messagingChoices) &&
    yeses(one.groupingChoices) === yeses(other.groupingChoices);
}

function keptAnswersKey(publicFormId: string) {
  return `catch:form:${publicFormId}:answers`;
}

/** Whose draft it is: nobody's on a form that asks for no account. */
function draftOwner(form: PublicOrganizerForm, user: User | null): string | null {
  return form.definition.identityPolicy === "anonymous" ? null : user?.uid ?? null;
}

/** Each answer with its question, without files: they belong to the draft. */
function keptAnswersOf(form: PublicOrganizerForm, answers: PublicFormAnswers): KeptAnswer[] {
  return form.definition.sections.flatMap((section) => section.questions).flatMap((question) => {
    const answer = answers[question.questionId];
    return answer === undefined || isUploadQuestion(question) ? [] : [{id: question.questionId,
      kind: question.kind, label: question.label, text: answerSummary(question, answer, form.cityOptions), answer}];
  });
}

function keptAnswers(publicFormId: string): KeptAnswers | null {
  try {
    const kept: unknown = JSON.parse(readFormStorage("session", keptAnswersKey(publicFormId)) ?? "null");
    return isRecord(kept) && typeof kept.draftId === "string" && Array.isArray(kept.answers) &&
      Array.isArray(kept.unplaced) ?
      kept as unknown as KeptAnswers : null;
  } catch {
    return null;
  }
}

function publicFormError(error: unknown, fallback: string = publicFormsCopy.genericError) {
  const problem = errorCode(error).startsWith("auth/") ? phoneCodeProblem(error) : null;
  return problem ? phoneCodeCopy[problem] : errorText(error, fallback);
}

function isRecord(value: unknown): value is Record<string, unknown> {
  return value !== null && typeof value === "object" && !Array.isArray(value);
}
