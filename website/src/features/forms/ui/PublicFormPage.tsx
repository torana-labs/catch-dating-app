import {canPay} from "../../../shared/payments/nextAction";
import {
  CatchAvatar,
  CatchButton,
  CatchCheckboxInput,
  CatchChip,
  CatchField,
  CatchFilePickerButton,
  CatchForm,
  catchFormatOf,
  CatchIndexRow,
  CatchLoadingIndicator,
  CatchMetaRow,
  CatchMeter,
  CatchPageBody,
  CatchPageTabBar,
  CatchPaneLayout,
  CatchPhoneCodeStep,
  CatchRoot,
  CatchSignatureInput,
  CatchStack,
  CatchSurface,
  CatchText,
  useCatchPane,
} from "@catch/web-ui";
import {eventDetailCopy} from "../../../content/events";
import {useEffect, useId, useState, type FormEvent, type ReactNode} from "react";
import {useParams} from "react-router";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import type {FormStatus as FormStatusModel} from "../../../shared/forms/types";
import {publicFormsCopy, publicFormPaymentStatuses, formFeeLabel,
  formFeePayLabel} from "../../../content/forms";
import {
  answerSummary,
  groupingNeedsOwnYes,
  isTypedAnswer,
  shapesGroups,
  typedAnswerMaxLength,
  uploadLimitText,
  uploadRules,
  type PublicFormAnswer,
  type PublicFormQuestion as Question,
} from "../model/publicFormModel";
import {formProfileReviewUrl} from "../model/formProfileReviewLink";
import {embedParentOrigin, resizePayload} from "../model/publicFormEmbed";
import {usePublicFormController} from "../controllers/usePublicFormController";
import {catchPhoneDisplay} from "@catch/web-ui/phone";
import {activePhoneCountry} from "@content/markets";
import {phoneCodeCopy, phoneFieldCopy, phoneStepField} from "@content/phoneField";
import {interpolateContent as fill} from "@content/interpolate";

type Controller = ReturnType<typeof usePublicFormController>;

/** A submit button's press is the form's submit; the button needs a handler to stay enabled. */
const submitsForm = () => undefined;
const titleId = "public-form-title";

/**
 * An organizer's public form at `/f/:publicFormId/`, drawn as the RbWebForm
 * board on the white ground: the site top bar, the organizer's row, the
 * form's title and lead, the questions, the messages tile, Send and the
 * privacy line, then the site footer. Embedded in another site's page it
 * keeps only the form. The stages, autosave, the receipt, withdrawal and the
 * payment are the controller's; this only draws them.
 */
export function PublicFormPage() {
  const {publicFormId = ""} = useParams<{publicFormId: string}>();
  return <PublicFormView controller={usePublicFormController(publicFormId)} />;
}

/** The form for one controller, as the route and the stories draw it. */
export function PublicFormView({controller}: {controller: Controller}) {
  const frameId = useId();
  useEffect(() => {
    const frame = document.getElementById(frameId);
    if (!controller.embed || window.parent === window || !frame) return;
    const embedId = new URLSearchParams(window.location.search).get("embedId") ?? "";
    const parentOrigin = embedParentOrigin(document.referrer);
    if (!parentOrigin) return;
    const sendHeight = () => {
      const payload = resizePayload(embedId, frame.getBoundingClientRect().height);
      if (payload) window.parent.postMessage(payload, parentOrigin);
    };
    const observer = new ResizeObserver(sendHeight);
    observer.observe(frame);
    sendHeight();
    return () => observer.disconnect();
  }, [controller.embed, frameId]);
  const hasProfileFields = controller.form?.definition.sections?.some((section) =>
    section.questions.some((question) => question.answerDestination === "catchProfile" ||
      question.answerDestination === "organizerCard")) ?? false;
  // The note points at the organizer named above it.
  const privacy = controller.form ? (
    <CatchText tone="secondary" variant="body-small">
      {hasProfileFields ? publicFormsCopy.profilePrivacyNote : publicFormsCopy.privacyNote}
    </CatchText>
  ) : null;
  const organizer = <OrganizerRow controller={controller} />;

  return (
    <CatchPageBody data-public-form="" gutter={false} id={frameId} pb="s0" pt="s0">
      <CatchRoot format={catchFormatOf(controller.form?.definition.appearance?.activityKind ?? "") ?? undefined} theme="day">
        {controller.embed ? null : <PublicSiteHeader variant="minimal" />}
        <WebsitePageMain id="public-form">
          <CatchPageBody gutter={false} pb="s0" pt={controller.embed ? "s0" : "s4"}>
            {/* A band gives the fields their box. */}
            <CatchSurface as="div" block="band" padding="none">
              <CatchPaneLayout
                aside={<SplitOnly><CatchStack gap={16}>{organizer}{privacy}</CatchStack></SplitOnly>}
                main={
                  <CatchStack aria-labelledby={titleId} as="section" gap={24}>
                    <UnsplitOnly>{organizer}</UnsplitOnly>
                    <PublicFormStage controller={controller} />
                    <UnsplitOnly>{privacy}</UnsplitOnly>
                  </CatchStack>
                }
                pattern="reading"
              />
            </CatchSurface>
          </CatchPageBody>
        </WebsitePageMain>
        {controller.embed ? null : <PublicSiteFooter navLabel={publicFormsCopy.footerLabel} variant="minimal" />}
      </CatchRoot>
    </CatchPageBody>
  );
}

/** Beside the lane on a wide page; in the lane, where the phone board puts it, on a phone. */
function SplitOnly({children}: {children: ReactNode}) {
  return useCatchPane().split ? <>{children}</> : null;
}

function UnsplitOnly({children}: {children: ReactNode}) {
  return useCatchPane().split ? null : <>{children}</>;
}

/** The board's organizer row: the logo (or initials), the name and the activity. */
function OrganizerRow({controller}: {controller: Controller}) {
  const organizer = controller.form?.organizer;
  if (!organizer?.name) return null;
  const logoUrl = organizer.logoUrl?.trim() || undefined;
  return (
    <CatchIndexRow
      density="compact"
      leading={<CatchAvatar imageUrl={logoUrl} name={organizer.name} size={32} />}
      subtitle={controller.form?.definition.appearance?.activityKind ?? undefined}
      title={organizer.name}
    />
  );
}

/** A stage's opening: an optional kicker, the page title and its lead. [alert] reads it out when it takes the page's place. */
function FormHead({alert, kicker, title, body}: {alert?: boolean; kicker?: ReactNode; title: ReactNode; body?: ReactNode}) {
  return (
    <CatchStack gap={8} role={alert ? "alert" : undefined}>
      {kicker ? <CatchText tone="secondary" variant="label-kicker">{kicker}</CatchText> : null}
      <CatchText as="h1" id={titleId} variant="page-title">{title}</CatchText>
      {body ? <CatchText tone="secondary" variant="body">{body}</CatchText> : null}
    </CatchStack>
  );
}

/** A live line: the controller's status, or a payment's. */
function StatusLine({status}: {status: FormStatusModel}) {
  return (
    <CatchText aria-live="polite" tone={status.tone === "is-error" ? "danger" : "secondary"} variant="body-small">
      {status.message}
    </CatchText>
  );
}

function Note({children}: {children: ReactNode}) {
  return <StatusLine status={{message: String(children), tone: ""}} />;
}

/** The stage's buttons, the main one last on a row; on a phone each fills the row. */
function Actions({children}: {children: ReactNode}) {
  return <CatchStack direction="row" gap={8} wrap>{children}</CatchStack>;
}

function FormProgress({current, total}: {current: number; total: number}) {
  const percent = total === 0 ? 0 : Math.round((current / total) * 100);
  return <CatchMeter label={publicFormsCopy.stepLabel} max={100} showLabel value={percent} />;
}

function PublicFormStage({controller}: {controller: Controller}) {
  const definition = controller.form?.definition;

  if (controller.stage === "loading") {
    return <FormLoading />;
  }
  const checkPayment = controller.form ? (
    <CatchButton label={publicFormsCopy.paymentRecoveryAction} onPressed={controller.recoverPayment} variant="secondary" />
  ) : null;
  if (controller.stage === "unavailable" && controller.blocked) {
    const used = controller.blocked === "used";
    const busy = controller.blocked === "busy";
    return (
      <>
        <FormHead alert
          body={used ? publicFormsCopy.alreadyUsedBody : busy ? publicFormsCopy.busyBody : publicFormsCopy.loadFailedBody}
          title={used ? publicFormsCopy.alreadyUsedTitle : busy ? publicFormsCopy.busyTitle : publicFormsCopy.loadFailedTitle} />
        {/* The title says what failed; this says that no payment was found. */}
        {controller.status.tone === "is-error" ? null : <StatusLine status={controller.status} />}
        <Actions>
          {controller.form?.definition.payment ? checkPayment : null}
          <CatchButton label={used ? publicFormsCopy.paymentRestart : publicFormsCopy.tryAgain}
            onPressed={used ? controller.startAgain : controller.retryLoading} />
        </Actions>
      </>
    );
  }
  if (controller.stage === "notSent") {
    return (
      <>
        <FormHead alert body={controller.form?.availabilityMessage ?? publicFormsCopy.unavailableBody} title={publicFormsCopy.notSentTitle} />
        <Note>{publicFormsCopy.notSentKept}</Note>
        <Actions>
          {controller.hasDraft ? (
            <CatchButton label={publicFormsCopy.backToAnswers}
              onPressed={controller.pending ? null : controller.backToAnswers} variant="secondary" />
          ) : null}
          <CatchButton label={publicFormsCopy.tryAgain} onPressed={() => void controller.retryClosed()}
            status={controller.pending ? "loading" : "idle"} />
        </Actions>
        <StatusLine status={controller.status} />
      </>
    );
  }
  if (controller.stage === "unavailable") {
    return (
      <>
        <FormHead body={controller.form?.availabilityMessage ?? publicFormsCopy.unavailableBody}
          kicker={controller.form?.organizer.name ?? publicFormsCopy.brand} title={publicFormsCopy.unavailableTitle} />
        <StatusLine status={controller.status} />
        {checkPayment ? <Actions>{checkPayment}</Actions> : null}
      </>
    );
  }
  if (controller.stage === "identity" || controller.stage === "phoneCode" || controller.stage === "emailSent") {
    return <IdentityStage controller={controller} />;
  }
  if (controller.stage === "form" && definition && controller.activeSection) {
    return <QuestionStage controller={controller} />;
  }
  if (controller.stage === "review" && definition) {
    return <ReviewStage controller={controller} />;
  }
  if (controller.stage === "payment") {
    return <PaymentStage controller={controller} />;
  }
  if (controller.stage === "complete" && controller.receipt) {
    return <CompleteStage controller={controller} />;
  }
  if (controller.stage === "withdrawn") {
    return <FormHead body={publicFormsCopy.withdrawnBody} kicker={publicFormsCopy.completionKicker} title={publicFormsCopy.withdrawnTitle} />;
  }
  return <FormLoading />;
}

function FormLoading() {
  return (
    <CatchStack align="center" direction="row" gap={12}>
      <CatchLoadingIndicator />
      <CatchText role="status" tone="secondary" variant="body">{publicFormsCopy.loading}</CatchText>
    </CatchStack>
  );
}

function CompleteStage({controller}: {controller: Controller}) {
  const receipt = controller.receipt!;
  const completion = receipt.completion;
  const reviewUrl = receipt.profileReviewAvailable === true ? formProfileReviewUrl(receipt.responseId) : null;
  const target = controller.form?.definition;
  return (
    <>
      <FormHead body={completion.message} kicker={publicFormsCopy.completionKicker} title={completion.title} />
      {controller.payments?.payment ? (
        <CatchStack gap={4}>
          {controller.payments.payment.status === "refunded" ? <Note>{publicFormsCopy.paymentReceiptRefunded}</Note> :
            controller.payments.payment.status === "reviewRequired" ? <Note>{publicFormPaymentStatuses.reviewRequired}</Note> : null}
          <Note>{publicFormsCopy.paymentWithdrawNote}</Note>
        </CatchStack>
      ) : null}
      {reviewUrl ? <Note>{publicFormsCopy.profileReviewHelp}</Note> : null}
      <Actions>
        {target?.defaultTargetKind === "event" && target.defaultTargetId ?
          <CatchButton href={`/booking/${encodeURIComponent(target.defaultTargetId)}/`} label={eventDetailCopy.hero.guestAction} /> : null}
        {controller.pendingConsentResponseId === receipt.responseId ? (
          <CatchButton label={publicFormsCopy.messagingVerifyAction} onPressed={() => void controller.startConsentPromotion()}
            status={controller.pending ? "loading" : "idle"} />
        ) : null}
        {reviewUrl ? <CatchButton href={reviewUrl} label={publicFormsCopy.profileReviewAction} /> : null}
        {completion.actionUrl && completion.actionLabel ? <CatchButton href={completion.actionUrl} label={completion.actionLabel} /> : null}
        <CatchButton label={controller.pending ? publicFormsCopy.withdrawing : publicFormsCopy.withdraw}
          onPressed={() => void controller.withdraw()} status={controller.pending ? "loading" : "idle"} variant="quiet" />
      </Actions>
      <StatusLine status={controller.status} />
    </>
  );
}

function IdentityStage({controller}: {controller: Controller}) {
  const policy = controller.form?.definition.identityPolicy;
  const permitsPhone = controller.verifyingConsent ||
    controller.recoveringPayment || policy === "phoneVerified" ||
    policy === "emailOrPhoneVerified" || policy === "catchAccount";
  const permitsEmail = !controller.verifyingConsent &&
    !controller.recoveringPayment && (policy === "emailVerified" ||
    policy === "emailOrPhoneVerified" || policy === "catchAccount");
  if (controller.stage === "emailSent") {
    const email = controller.email.trim();
    return (
      <>
        <FormHead body={publicFormsCopy.emailSentBody} kicker={publicFormsCopy.identityKicker} title={publicFormsCopy.emailSentTitle} />
        {email ? <Note>{fill(publicFormsCopy.emailSentTo, {email})}</Note> : null}
        <RecoveryControls controller={controller} resendLabel={publicFormsCopy.resendEmailLink}
          onResend={() => void controller.resendEmailLink()}>
          <CatchButton fill label={publicFormsCopy.changeEmail} onPressed={controller.pending ? null : controller.changeEmail}
            variant="quiet" />
          {/* Back returns to the choice of phone or email; with email only it would repeat Change email address. */}
          {permitsPhone ? (
            <CatchButton fill label={publicFormsCopy.identityBack} onPressed={controller.pending ? null : controller.changeEmail}
              variant="quiet" />
          ) : null}
        </RecoveryControls>
        <StatusLine status={controller.status} />
      </>
    );
  }
  return (
    <>
      <FormHead
        body={controller.recoveringPayment ? publicFormsCopy.paymentRecoveryBody : publicFormsCopy.identityBody}
        kicker={publicFormsCopy.identityKicker}
        title={controller.recoveringPayment ? publicFormsCopy.paymentRecoveryTitle : publicFormsCopy.identityTitle}
      />
      {permitsPhone || controller.stage === "phoneCode" ? (
        <PhoneCode controller={controller} id="public-form" onChangeNumber={controller.changePhoneNumber}
          onPhoneChanged={controller.setPhoneNumber} step={controller.stage === "phoneCode" ? "code" : "phone"} />
      ) : null}
      {permitsEmail && controller.stage !== "phoneCode" ? (
        <FormStep onSubmit={controller.handleEmailSubmit} pending={controller.pending}>
          <CatchField
            recipe="input"
            autoComplete="email"
            id="public-form-email"
            title={publicFormsCopy.emailLabel}
            onChanged={(value) => controller.setEmail(value)}
            value={controller.email}
            keyboardType="emailAddress"
          />
          <CatchButton fill
            label={controller.pending ? publicFormsCopy.sendingEmailLink :
              window.location.href.includes("mode=signIn") ? publicFormsCopy.completeEmailSignIn : publicFormsCopy.sendEmailLink}
            onPressed={submitsForm} status={controller.pending ? "loading" : "idle"} type="submit"
            variant={permitsPhone ? "secondary" : "primary"} />
        </FormStep>
      ) : null}
      {controller.phoneFailed ? null : <StatusLine status={controller.status} />}
    </>
  );
}

/** The one phone-and-code step with this form's words. Its own failures show by its fields; the rest stay on the page's status line. */
function PhoneCode({controller, id, label = publicFormsCopy.phoneLabel, onBlur, onChangeNumber, onPhoneChanged, phoneError, step}: {
  controller: Controller; id: string; label?: string; onBlur?: () => void; onChangeNumber: () => void;
  onPhoneChanged: (value: string) => void; phoneError?: string; step: "phone" | "code";
}) {
  const shown = catchPhoneDisplay(controller.phoneNumber);
  return (
    <CatchPhoneCodeStep
      {...phoneStepField}
      code={controller.code}
      copy={{...phoneCodeCopy, changeNumber: publicFormsCopy.changePhone, changeNumberLabel: publicFormsCopy.changePhone, phone: label, phoneHint: publicFormsCopy.phonePlaceholder,
        send: controller.pending ? publicFormsCopy.sendingCode : publicFormsCopy.sendCode, code: publicFormsCopy.codeLabel,
        verify: controller.pending ? publicFormsCopy.confirmingCode : publicFormsCopy.confirmCode}}
      error={controller.phoneFailed ? controller.status.message : null}
      id={id}
      message={step === "code" ? fill(publicFormsCopy.codeSentTo, {phone: shown}) : null}
      onChangeNumber={onChangeNumber}
      onCodeChanged={controller.setCode}
      onPhoneBlur={onBlur}
      onPhoneChanged={onPhoneChanged}
      onResend={() => void controller.resendCode()}
      onSend={(event) => void controller.handlePhoneSubmit(event)}
      onVerify={(event) => void controller.handleCodeSubmit(event)}
      pending={controller.pending}
      phone={step === "code" ? shown : controller.phoneNumber}
      phoneError={phoneError}
      recaptchaId={controller.recaptchaContainerId}
      resendIn={controller.resendIn}
      step={step}
    />
  );
}

/** 0:28: minutes and two-digit seconds, as the sign-in sheet and the apps count down. */
const countdown = (seconds: number) => `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;

/**
 * A code or link step's way out, as the one sign-in sheet words it: the
 * resend countdown, then Resend once it runs out, over the step's change and
 * back controls, each on its own row.
 */
function RecoveryControls({controller, resendLabel, onResend, children}: {
  controller: Controller; resendLabel: string; onResend: () => void; children: ReactNode;
}) {
  return (
    <CatchStack gap={4}>
      {controller.resendIn > 0 ? (
        <CatchText align="center" as="p" tone="secondary" variant="body-small">
          {fill(publicFormsCopy.resendIn, {time: countdown(controller.resendIn)})}
        </CatchText>
      ) : (
        <CatchButton fill label={resendLabel} onPressed={controller.pending ? null : onResend} variant="quiet" />
      )}
      {children}
    </CatchStack>
  );
}

/** One step's own form: its fields over its button. */
function FormStep({onSubmit, pending, children}: {
  onSubmit: (event: FormEvent<HTMLFormElement>) => void; pending: boolean; children: ReactNode;
}) {
  return <CatchForm onSubmit={onSubmit} pending={pending}><CatchStack gap={12}>{children}</CatchStack></CatchForm>;
}

function QuestionStage({controller}: {controller: Controller}) {
  const definition = controller.form!.definition;
  const section = controller.activeSection!;
  const finalSection = controller.sectionIndex === controller.visibleSections.length - 1;
  const verifiedPhoneQuestion = definition.sections.flatMap((part) =>
    part.questions).find((question) => question.kind === "phone" &&
      question.canonicalFieldId === "phoneNumber");
  const phoneVerificationForm = definition.identityPolicy === "phoneVerified";
  // "Optional" says something only where something else must be answered.
  const someRequired = definition.sections.some((part) => part.questions.some((question) => question.required));
  return (
    <>
      <FormHead body={definition.description} title={definition.title} />
      <FormProgress current={controller.sectionIndex + 1} total={controller.visibleSections.length + 1} />
      {/* News about the form goes before its questions; what stopped the guest, by the button. */}
      {controller.status.message && controller.status.tone !== "is-error" ? <StatusLine status={controller.status} /> : null}
      {controller.unplacedAnswers?.length ? (
        <CatchSurface aria-labelledby="public-form-unplaced-title" as="section" block="tile">
          <CatchStack gap={4}>
            <CatchText as="h2" id="public-form-unplaced-title" variant="label-action">{publicFormsCopy.unplacedTitle}</CatchText>
            <CatchText tone="secondary" variant="body-small">{publicFormsCopy.unplacedBody}</CatchText>
          </CatchStack>
          <CatchMetaRow columns={1} entries={controller.unplacedAnswers} />
        </CatchSurface>
      ) : null}
      <AnswerReuseSection controller={controller} />
      <CatchStack aria-labelledby="public-form-section-title" as="section" gap={20}>
        <CatchStack gap={4}>
          <CatchText as="h2" id="public-form-section-title" variant="title-bar">{section.title}</CatchText>
          {section.description ? <CatchText tone="secondary" variant="body-small">{section.description}</CatchText> : null}
        </CatchStack>
        {phoneVerificationForm && controller.sectionIndex === 0 ? (
          <InlinePhoneVerification controller={controller} question={verifiedPhoneQuestion} />
        ) : null}
        {section.questions.filter((question) => !phoneVerificationForm ||
          question.questionId !== verifiedPhoneQuestion?.questionId).map((question) => (
          <QuestionField
            answer={controller.answers[question.questionId]}
            cityOptions={controller.form?.cityOptions ?? []}
            error={controller.errors[question.questionId]}
            grouping={shapesGroups(question) && groupingNeedsOwnYes(question) ? {
              allowed: controller.groupingChoices.allowedQuestionIds.includes(question.questionId),
              onChange: (allowed) => controller.updateGroupingAllowed(question, allowed),
            } : undefined}
            key={question.questionId}
            onChange={(answer) => controller.updateAnswer(question.questionId, answer)}
            onBlur={() => controller.blurQuestion(question.questionId)}
            onRemoveUpload={() => controller.removeUpload(question.questionId)}
            onUpload={(files) => controller.uploadAnswer(question, files)}
            optional={someRequired && !question.required}
            question={question}
            upload={controller.uploads[question.questionId]}
          />
        ))}
      </CatchStack>
      <Actions>
        {controller.sectionIndex > 0 ? (
          <CatchButton label={publicFormsCopy.previous} onPressed={controller.previousSection} variant="secondary" />
        ) : null}
        <CatchButton label={finalSection ? publicFormsCopy.review : publicFormsCopy.next}
          onPressed={controller.uploadInProgress || controller.reusePending ? null : () => void controller.nextSection()} />
      </Actions>
      {controller.phoneFailed || controller.status.tone !== "is-error" ? null : <StatusLine status={controller.status} />}
      <StatusLine status={controller.saveState === "saving" ? {message: publicFormsCopy.saveStatus, tone: ""} :
        controller.saveError ? {message: controller.saveError, tone: "is-error"} :
          {message: controller.saveState === "saved" ? publicFormsCopy.savedStatus : "", tone: ""}} />
    </>
  );
}

function AnswerReuseSection({controller}: {controller: Controller}) {
  if (!controller.canReuseAnswers) return null;
  if (!controller.reuseOpen) {
    return (
      <Actions>
        <CatchButton label={publicFormsCopy.reuseOpen} onPressed={controller.pending ? null : controller.openAnswerReuse} variant="secondary" />
      </Actions>
    );
  }
  const activity = controller.reuseActivity;
  const preview = controller.reusePreview;
  const questions = controller.form!.definition.sections.flatMap((section) => section.questions);
  const suggestions = preview ? questions.filter((question) =>
    Object.hasOwn(preview.answers, question.questionId) &&
    !Object.hasOwn(controller.answers, question.questionId)) : [];
  return (
    <CatchSurface aria-labelledby="public-form-reuse-title" as="section" block="tile">
      <CatchStack gap={4}>
        <CatchText as="h2" id="public-form-reuse-title" variant="label-action">{publicFormsCopy.reuseTitle}</CatchText>
        <CatchText tone="secondary" variant="body-small">{publicFormsCopy.reuseHelp}</CatchText>
      </CatchStack>
      {activity.isFetching ? <Note>{publicFormsCopy.reuseLoading}</Note> : null}
      {activity.isError ? <>
        <StatusLine status={{message: publicFormsCopy.genericError, tone: "is-error"}} />
        <Actions>
          <CatchButton label={publicFormsCopy.reuseRetry} onPressed={() => void activity.refetch()} variant="secondary" />
        </Actions>
      </> : null}
      {!activity.isPending && controller.reuseSources.length === 0 ? <Note>{publicFormsCopy.reuseEmpty}</Note> : null}
      {controller.reuseSources.length > 0 ? <>
        <CatchField recipe="select" id="public-form-reuse-source" title={publicFormsCopy.reuseSourceLabel}
          hintText={publicFormsCopy.reuseSourcePlaceholder} values={controller.reuseSources}
          itemLabelBuilder={(source) => publicFormsCopy.reuseSourceDate(source.submittedAtMillis)}
          itemValueBuilder={(source) => source.sourceId}
          value={controller.reuseSources.find((source) => source.sourceId === controller.reuseSourceId) ?? null}
          inputMode={controller.reusePending || controller.pending ? "inactive" : "editable"}
          onChanged={(source) => controller.chooseReuseSource(source?.sourceId ?? "")} />
        <Actions>
          <CatchButton label={controller.reusePending ? publicFormsCopy.reuseChecking : publicFormsCopy.reusePreview}
            onPressed={!controller.reuseSourceId || controller.pending ? null : () => void controller.previewReusableAnswers()} status={controller.reusePending ? "loading" : "idle"} />
        </Actions>
      </> : null}
      {activity.hasNextPage ? (
        <Actions>
          <CatchButton label={publicFormsCopy.reuseLoadMore}
            onPressed={controller.reusePending || controller.pending ? null : () => void activity.fetchNextPage()} status={activity.isFetchingNextPage ? "loading" : "idle"} variant="secondary" />
        </Actions>
      ) : null}
      {preview ? <>
        <Note>{publicFormsCopy.reuseSourceDate(preview.source.submittedAtMillis)}</Note>
        {suggestions.length === 0 ? <Note>{publicFormsCopy.reuseNoAnswers}</Note> : (
          <CatchStack gap={12}>
            {suggestions.map((question) => (
              <CatchStack gap={2} key={question.questionId}>
                <CatchCheckboxInput label={question.label}
                  onChanged={controller.pending ? null : (checked) => controller.selectReusableAnswer(question.questionId, checked)}
                  value={controller.reuseSelectedIds.includes(question.questionId)} />
                <CatchText tone="secondary" variant="body-small">
                  {answerSummary(question, preview.answers[question.questionId], controller.form?.cityOptions)}
                </CatchText>
              </CatchStack>
            ))}
          </CatchStack>
        )}
        {suggestions.length > 0 ? (
          <Actions>
            <CatchButton label={publicFormsCopy.reuseApply}
              onPressed={controller.pending || !suggestions.some((question) =>
                controller.reuseSelectedIds.includes(question.questionId)) ? null : controller.acceptReusableAnswers} />
          </Actions>
        ) : null}
      </> : null}
      <StatusLine status={controller.reuseStatus} />
      <Actions>
        <CatchButton label={publicFormsCopy.reuseDismiss} onPressed={controller.dismissAnswerReuse} variant="quiet" />
      </Actions>
    </CatchSurface>
  );
}

function InlinePhoneVerification({controller, question}: {controller: Controller; question?: Question}) {
  const phoneValue = controller.verifiedPhone ?? controller.phoneNumber;
  if (controller.verifiedPhone) {
    return (
      <CatchField id="public-form-verified-phone" inputMode="readOnly" keyboardType="phone" recipe="input"
        suffixText={publicFormsCopy.phoneVerified} title={question?.label ?? publicFormsCopy.phoneLabel} value={catchPhoneDisplay(phoneValue)} />
    );
  }
  return (
    <CatchStack gap={12}>
      <CatchText tone="secondary" variant="body-small">{publicFormsCopy.phoneVerificationHelp}</CatchText>
      <PhoneCode
        controller={controller}
        id="public-form-inline"
        label={question?.label}
        onBlur={question ? () => controller.blurQuestion(question.questionId) : undefined}
        onChangeNumber={controller.resetPhoneVerification}
        onPhoneChanged={(value) => {
          controller.setPhoneNumber(value);
          if (question) controller.updateAnswer(question.questionId, value);
        }}
        phoneError={question ? controller.errors[question.questionId] : undefined}
        step={controller.verificationStep === "code" ? "code" : "phone"}
      />
    </CatchStack>
  );
}

/**
 * A question the board draws with its label over the control: the label and
 * whether it is optional, its help, where the answer is kept, the control and
 * its error. Fields carry the label themselves, hidden, so they keep their
 * names; choices and uploads are a labelled group.
 */
function QuestionBlock({children, disclosure, error, footer, help, label, note, optional}: {
  children: ReactNode; disclosure?: string; error?: string; footer?: ReactNode; help?: string; label: string;
  note?: string; optional?: boolean;
}) {
  const id = useId();
  return (
    <CatchStack aria-describedby={disclosure ? `${id}-disclosure` : undefined} aria-labelledby={`${id}-label`} gap={8} role="group">
      <CatchStack gap={2}>
        <CatchText id={`${id}-label`} variant="label-action">
          {label}{optional ? <> <CatchText as="span" tone="secondary" variant="body-meta">{publicFormsCopy.optionalSuffix}</CatchText></> : null}
        </CatchText>
        {help ? <CatchText tone="secondary" variant="body-small">{help}</CatchText> : null}
        {disclosure ? <CatchText id={`${id}-disclosure`} tone="secondary" variant="body-small">{disclosure}</CatchText> : null}
        {note ? <CatchText tone="secondary" variant="body-small">{note}</CatchText> : null}
      </CatchStack>
      {children}
      {error ? <CatchText role="alert" tone="danger" variant="body-small">{error}</CatchText> : null}
      {footer}
    </CatchStack>
  );
}

const otherOption = {optionId: "__other__", value: "__other__", label: publicFormsCopy.otherOption};

/**
 * One answer to pick: a segmented control, or a menu past four options. "Other" opens a
 * text field, and what the guest types there is the answer.
 */
function SingleChoiceField({answer, common, error, fieldId, onBlur, onChange, question}: {
  answer: PublicFormAnswer | undefined;
  common: Omit<Parameters<typeof QuestionBlock>[0], "children" | "error">;
  error?: string;
  fieldId: string;
  onBlur: () => void;
  onChange: (answer: PublicFormAnswer) => void;
  question: Question;
}) {
  // Stays open while the field is empty, or matches an option half-way.
  const [opened, setOpened] = useState(false);
  const picked = question.options.find((option) => option.value === answer) ?? null;
  const typing = opened || isTypedAnswer(question, answer);
  const options = question.allowsOther ? [...question.options, otherOption] : question.options;
  const selected = typing ? otherOption : picked;
  const pick = (option: Question["options"][number] | null) => {
    if (option === otherOption && typing) return;
    setOpened(option === otherOption);
    onChange(option === otherOption ? "" : option?.value ?? null);
  };
  const menu = options.length > 4;
  return (
    <QuestionBlock {...common} error={menu || typing ? undefined : error}>
      {menu ? (
        <CatchField
          recipe="select"
          id={fieldId}
          title={question.label}
          labelMode="hidden"
          errorText={typing ? undefined : error}
          hintText={publicFormsCopy.chooseOne}
          values={options}
          itemLabelBuilder={(option) => option.label}
          itemValueBuilder={(option) => option.value}
          onChanged={pick}
          onBlur={typing ? undefined : onBlur}
          required={question.required}
          value={selected}
        />
      ) : (
        <CatchPageTabBar
          answer
          label={question.label}
          onChanged={(value) => pick(options.find((option) => option.value === value) ?? null)}
          options={options}
          selected={selected?.value ?? null}
        />
      )}
      {typing ? (
        <CatchField
          recipe="input"
          id={`${fieldId}-other`}
          title={publicFormsCopy.otherAnswer}
          errorText={error}
          maxLength={typedAnswerMaxLength}
          onChanged={(value) => {
            setOpened(true);
            onChange(value);
          }}
          onBlur={onBlur}
          required={question.required}
          keyboardType="text"
          value={typeof answer === "string" ? answer : ""}
        />
      ) : null}
    </QuestionBlock>
  );
}

function QuestionField({
  answer,
  cityOptions,
  error,
  grouping,
  onChange,
  onBlur,
  onRemoveUpload,
  onUpload,
  optional,
  question,
  upload,
}: {
  answer: PublicFormAnswer | undefined;
  cityOptions: NonNullable<Controller["form"]>["cityOptions"];
  error?: string;
  /** The guest's own yes, for an answer about them. */
  grouping?: {allowed: boolean; onChange: (allowed: boolean) => void};
  onChange: (answer: PublicFormAnswer) => void;
  onBlur: () => void;
  onRemoveUpload: () => void;
  onUpload: (files: Array<{blob: Blob; name: string}>) => Promise<void>;
  optional: boolean;
  question: Question;
  upload?: {status: "uploading" | "ready" | "error"; label: string};
}) {
  const disclosure = question.answerDestination === "catchProfile" ?
    publicFormsCopy.profileFieldDisclosure :
    question.answerDestination === "organizerCard" ?
      publicFormsCopy.organizerCardFieldDisclosure : undefined;
  const common = {
    help: question.helpText ?? (question.kind === "multiChoice" ? publicFormsCopy.chooseAny : undefined),
    optional,
    disclosure,
    footer: grouping ? (
      <CatchCheckboxInput label={publicFormsCopy.groupingAllow} onChanged={grouping.onChange}
        value={grouping.allowed} />
    ) : undefined,
    label: question.label,
    note: shapesGroups(question) && !grouping ? publicFormsCopy.groupingUsed : undefined,
  };
  const fieldId = `form-question-${question.questionId}`;
  if (question.canonicalFieldId === "city" &&
      question.answerDestination === "catchProfile" &&
      cityOptions && cityOptions.length > 0) {
    return (
      <QuestionBlock {...common}>
        <CatchField
          recipe="select"
          id={fieldId}
          title={question.label}
          labelMode="hidden"
          errorText={error}
          hintText={publicFormsCopy.chooseOne}
          values={cityOptions}
          itemLabelBuilder={(city) => `${city.label}, ${city.regionName}`}
          itemValueBuilder={(city) => city.marketId}
          onBlur={onBlur}
          onChanged={(city) => onChange(city?.marketId ?? null)}
          required={question.required}
          value={cityOptions.find((city) => city.marketId === answer) ?? null}
        />
      </QuestionBlock>
    );
  }
  if (question.kind === "longText") {
    return (
      <QuestionBlock {...common}>
        <CatchField
          recipe="input"
          id={fieldId}
          title={question.label}
          labelMode="hidden"
          errorText={error}
          maxLength={question.validation.maxLength ?? undefined}
          onChanged={(value) => onChange(value)}
          onBlur={onBlur}
          required={question.required}
          minLines={3}
          maxLines={5}
          value={typeof answer === "string" ? answer : ""}
        />
      </QuestionBlock>
    );
  }
  if (question.kind === "phone") {
    return (
      <QuestionBlock {...common}>
        <PhoneNumberField
          id={fieldId}
          errorText={error}
          label={question.label}
          onBlur={onBlur}
          onChange={onChange}
          value={typeof answer === "string" ? answer : ""}
        />
      </QuestionBlock>
    );
  }
  if (["shortText", "date", "email", "url", "number"].includes(question.kind)) {
    const keyboardType = question.kind === "number" ? "number" :
      question.kind === "date" ? "date" :
      question.kind === "email" ? "emailAddress" :
      question.kind === "url" ? "url" : "text";
    return (
      <QuestionBlock {...common}>
        <CatchField
          recipe="input"
          id={fieldId}
          title={question.label}
          labelMode="hidden"
          errorText={error}
          max={question.kind === "number" ?
            question.validation.maxNumber ?? undefined :
            question.validation.latestDate ?? undefined}
          maxLength={question.validation.maxLength ?? undefined}
          min={question.kind === "number" ?
            question.validation.minNumber ?? undefined :
            question.validation.earliestDate ?? undefined}
          onChanged={(value) => onChange(question.kind === "number" ?
            (value === "" ? null : Number(value)) : value)}
          onBlur={onBlur}
          required={question.required}
          keyboardType={keyboardType}
          value={typeof answer === "string" || typeof answer === "number" ? String(answer) : ""}
        />
      </QuestionBlock>
    );
  }
  if (question.kind === "singleChoice") {
    return (
      <SingleChoiceField answer={answer} common={common} error={error} fieldId={fieldId}
        onBlur={onBlur} onChange={onChange} question={question} />
    );
  }
  if (question.kind === "multiChoice") {
    const selected = Array.isArray(answer) ? answer : [];
    return (
      <QuestionBlock {...common} error={error}>
        <CatchStack direction="row" gap={6} wrap>
          {question.options.map((option) => (
            <CatchChip
              key={option.optionId}
              kind="filter"
              label={option.label}
              onPressed={() => onChange(toggleValue(selected, option.value))}
              selected={selected.includes(option.value)}
            />
          ))}
        </CatchStack>
      </QuestionBlock>
    );
  }
  if (question.kind === "boolean") {
    return (
      <QuestionBlock {...common} error={error}>
        <CatchPageTabBar
          answer
          label={question.label}
          onChanged={(value) => onChange(value === "yes")}
          options={[{value: "yes", label: publicFormsCopy.yes}, {value: "no", label: publicFormsCopy.no}]}
          selected={answer === true ? "yes" : answer === false ? "no" : null}
        />
      </QuestionBlock>
    );
  }
  if (question.kind === "acknowledgement") {
    return (
      <QuestionBlock {...common} error={error}>
        <CatchCheckboxInput label={publicFormsCopy.confirmAcknowledgement} onChanged={(checked) => onChange(checked)}
          value={answer === true} />
      </QuestionBlock>
    );
  }
  if (question.kind === "file") {
    const current = Array.isArray(answer) ? answer : [];
    const accepted = uploadRules(question).types.join(",");
    const label = current.length > 0 ? publicFormsCopy.replaceFiles : publicFormsCopy.selectFiles;
    const failed = upload?.status === "error";
    const status = failed ? (current.length > 0 ? publicFormsCopy.uploadKept : undefined) :
      upload?.label ?? (current.length > 0 ? publicFormsCopy.uploadedFile : undefined);
    const uploading = upload?.status === "uploading";
    return (
      <QuestionBlock {...common} error={failed ? upload.label : error}>
        <CatchStack gap={6}>
          <CatchText tone="secondary" variant="body-small">{uploadLimitText(question)}</CatchText>
          <CatchStack align="start">
            <CatchFilePickerButton accept={accepted} label={label} multiple={(question.validation.maxFileCount ?? 1) > 1}
              onChanged={uploading ? null : (_file, files) => {
                if (files.length > 0) void onUpload(files.map((file) => ({blob: file, name: file.name})));
              }} />
          </CatchStack>
          {status ? <CatchText role="status" tone="secondary" variant="body-small">{status}</CatchText> : null}
        </CatchStack>
        {current.length > 0 ? (
          <CatchStack align="start">
            <CatchButton label={publicFormsCopy.removeUpload} onPressed={onRemoveUpload} variant="quiet" />
          </CatchStack>
        ) : null}
      </QuestionBlock>
    );
  }
  return (
    <QuestionBlock {...common} error={upload?.status === "error" ? upload.label : error}>
      <CatchSignatureInput
        clearLabel={publicFormsCopy.clearSignature}
        disabled={upload?.status === "uploading"}
        instruction={publicFormsCopy.signatureInstruction}
        onSave={(blob) => onUpload([{blob, name: "signature.png"}])}
        saveLabel={answer ? publicFormsCopy.replaceFiles : publicFormsCopy.saveSignature}
        status={(upload?.status === "error" ? undefined : upload?.label) ?? (answer ? publicFormsCopy.signatureReady : undefined)}
        typedNameLabel={publicFormsCopy.typedSignatureLabel}
      />
    </QuestionBlock>
  );
}

/** A phone question or the sign-in number: the shared phone field in the site's country. */
function PhoneNumberField({id, errorText, label, onBlur, onChange, value}: {
  id: string;
  errorText?: string;
  label: string;
  onBlur?: () => void;
  onChange: (value: string) => void;
  value: string;
}) {
  return (
    <CatchField copy={phoneFieldCopy} countryCode={activePhoneCountry} errorText={errorText} id={id}
      onBlur={onBlur} onChanged={onChange} recipe="phone" title={label} value={value} />
  );
}

function ReviewStage({controller}: {controller: Controller}) {
  const definition = controller.form!.definition;
  const questions = controller.visibleSections.flatMap((section) => section.questions);
  const offer = controller.form?.messagingOffer;
  const v2 = offer?.termsVersion === "form-whatsapp-v2";
  // What is being sent can't change under way.
  const locked = controller.pending;
  return (
    <>
      <FormHead body={publicFormsCopy.reviewBody} kicker={publicFormsCopy.reviewKicker} title={publicFormsCopy.reviewTitle} />
      <FormProgress current={controller.visibleSections.length + 1} total={controller.visibleSections.length + 1} />
      <CatchMetaRow columns={1} entries={questions.map((question) => ({
        label: question.label,
        value: question.kind === "file" || question.kind === "signature" ?
          [hasAnswer(controller.answers[question.questionId]) ? publicFormsCopy.uploadedAnswer : publicFormsCopy.unanswered,
            ...(controller.uploads[question.questionId]?.status === "error" ? [publicFormsCopy.uploadLastFailed] : [])].join(". ") :
          answerSummary(question, controller.answers[question.questionId], controller.form?.cityOptions) ||
            publicFormsCopy.unanswered,
      }))} />
      {definition.payment ? (
        <CatchStack gap={8}>
          <CatchMetaRow columns={1} entries={[
            {label: definition.payment.description || publicFormsCopy.paymentTitle, value: formFeeLabel(definition.payment.amountPaise, definition.payment.currency)},
            {label: publicFormsCopy.paymentRefundPolicy, value: definition.payment.refundPolicy},
          ]} />
          <Note>{publicFormsCopy.paymentBody}</Note>
        </CatchStack>
      ) : null}
      <CatchSurface aria-labelledby="public-form-consent-title" as="section" block="tile">
        <CatchText as="h2" id="public-form-consent-title" variant="label-action">{publicFormsCopy.consentHeading}</CatchText>
        <CatchText tone="secondary" variant="body-small">{definition.consent.retentionCopy}</CatchText>
        <CatchCheckboxInput label={definition.consent.consentCopy} onChanged={locked ? null : (checked) => controller.updateConsent(checked)}
          value={controller.consentAccepted} />
        {controller.consentMissing ? (
          <CatchText role="alert" tone="danger" variant="body-small">{publicFormsCopy.consentMissing}</CatchText>
        ) : null}
      </CatchSurface>
      {offer && (offer.organizerWhatsapp || offer.catchWhatsapp || offer.organizerOperationsWhatsapp ||
        offer.organizerMarketingWhatsapp || offer.catchMarketingWhatsapp) ? (
        <CatchSurface aria-labelledby="public-form-messaging-title" as="section" block="tile">
          <CatchText as="h2" id="public-form-messaging-title" variant="label-action">{publicFormsCopy.messagingHeading}</CatchText>
          <CatchText tone="secondary" variant="body-small">{v2 ? publicFormsCopy.messagingPurposeHelp : publicFormsCopy.messagingHelp}</CatchText>
          {v2 && !controller.messagingEndpointAvailable ? (
            <CatchText tone="secondary" variant="body-small">{publicFormsCopy.messagingPhoneRequired}</CatchText>
          ) : null}
          {(["organizerWhatsapp", "catchWhatsapp",
            "organizerOperationsWhatsapp", "organizerMarketingWhatsapp",
            "catchMarketingWhatsapp"] as const).map((scope) => {
            const label = offer[scope];
            return label ? (
              <CatchCheckboxInput key={scope} label={label}
                onChanged={locked || (v2 && !controller.messagingEndpointAvailable) ? null :
                  (checked) => controller.updateMessagingChoice(scope, checked)}
                value={controller.messagingChoices[scope] ?? false} />
            ) : null;
          })}
        </CatchSurface>
      ) : null}
      {questions.some((question) => shapesGroups(question) && !groupingNeedsOwnYes(question)) ? (
        <CatchCheckboxInput label={publicFormsCopy.groupingOptOut}
          onChanged={locked ? null : (checked) => controller.updateGroupingOptOut(checked)}
          value={controller.groupingChoices.optedOut} />
      ) : null}
      <CatchStack gap={4}>
        <CatchButton fill label={controller.pending ? publicFormsCopy.submitting :
          definition.payment ? publicFormsCopy.paymentContinue : publicFormsCopy.submit}
        onPressed={() => void controller.submit()} status={controller.pending ? "loading" : "idle"} />
        <CatchButton fill label={publicFormsCopy.previous} onPressed={locked ? null : () => {
          controller.setSectionIndex(controller.visibleSections.length - 1);
          controller.setStage("form");
        }} variant="quiet" />
      </CatchStack>
      <StatusLine status={controller.status} />
    </>
  );
}

function PaymentStage({controller}: {controller: Controller}) {
  const {payment, pending, pay, refresh, status} = controller.payments;
  const fee = controller.form?.definition.payment;
  const busy = pending || controller.pending;
  const [paying, setPaying] = useState(false);
  const press = (pays: boolean, run: () => Promise<unknown>) => busy ? null : () => {
    setPaying(pays);
    void run().finally(() => setPaying(false));
  };
  return (
    <>
      <FormHead body={publicFormsCopy.paymentBody} kicker={publicFormsCopy.paymentKicker}
        title={payment ? formFeeLabel(payment.amountPaise, payment.currency) : publicFormsCopy.paymentTitle} />
      <Note>{payment?.status === "failed" && !canPay(payment) ? publicFormsCopy.paymentUnavailable :
        payment ? publicFormPaymentStatuses[payment.status] : publicFormsCopy.paymentPreparing}</Note>
      {payment?.mode === "test" ? <Note>{publicFormsCopy.paymentTestMode}</Note> : null}
      <CatchMetaRow columns={1} entries={[{label: publicFormsCopy.paymentRefundPolicy, value: payment?.refundPolicy ?? fee?.refundPolicy ?? ""}]} />
      <CatchStack gap={8}>
        {canPay(payment) ? (
          <CatchButton fill label={busy && paying ? publicFormsCopy.paymentChecking : formFeePayLabel(payment.amountPaise, payment.currency)}
            onPressed={press(true, () => pay(controller.form?.organizer.name ?? publicFormsCopy.brand))} status={busy && paying ? "loading" : "idle"} />
        ) : null}
        <CatchButton fill label={busy && !paying ? publicFormsCopy.paymentChecking : publicFormsCopy.paymentCheck}
          onPressed={press(false, refresh)} status={busy && !paying ? "loading" : "idle"} variant="secondary" />
        {payment && ["expired", "refunded"].includes(payment.status) ? (
          <CatchButton fill label={publicFormsCopy.paymentRestart} onPressed={busy ? null : () => void controller.restartAfterPayment()}
            variant="quiet" />
        ) : null}
      </CatchStack>
      <StatusLine status={status} />
      <StatusLine status={controller.status} />
    </>
  );
}

const hasAnswer = (answer: PublicFormAnswer | undefined) => Array.isArray(answer) ? answer.length > 0 : Boolean(answer);

function toggleValue(values: string[], value: string) {
  return values.includes(value) ? values.filter((item) => item !== value) : [...values, value];
}
