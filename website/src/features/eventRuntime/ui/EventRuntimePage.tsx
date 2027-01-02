import {readerTimeZone, time, weekdayDayMonthTime} from "@catch/web-data/dates";
import {
  CatchBadge,
  CatchButton,
  CatchCheckboxInput,
  CatchChip,
  CatchEmptyState,
  CatchErrorState,
  CatchField,
  CatchFloorPlan,
  CatchForm,
  type CatchFormat,
  CatchIndexRow,
  type CatchMarkerProps,
  CatchMeter,
  CatchNumberField,
  CatchPageBody,
  CatchPaneLayout,
  CatchPhoneCodeStep,
  CatchRoot,
  CatchRouteTrace,
  CatchSection,
  CatchSkeleton,
  CatchStack,
  CatchSurface,
  CatchText,
  CatchTopBar,
  LottieAnimationControl,
} from "@catch/web-ui";
import {publicSiteCopy} from "@content/site";
import {useEffect, useState, type ReactNode} from "react";
import {useParams} from "react-router";
import {
  eventRuntimeCopy as copy,
  eventRuntimeGenderOptions,
  eventRuntimePaceBandOptions,
  eventRuntimeSkillBandOptions,
} from "../../../content/eventRuntime";
import type {FormStatus} from "../../../shared/forms/types";
import {WebsitePageMain} from "../../../shared/site";
import {EventRcsPreferencesPanel} from "../../eventMessaging/ui/EventRcsPreferencesPanel";
import {EventSmsPreferencePanel} from "../../eventMessaging/ui/EventSmsPreferencePanel";
import {EventWhatsappPreferencesPanel} from "../../eventMessaging/ui/EventWhatsappPreferencesPanel";
import {GuestMatches} from "../../eventMatches/ui/GuestMatches";
import {EventPhotos} from "../../eventPhotos/ui/EventPhotos";
import {EventUpdateEmailPanel} from "./EventUpdateEmailPanel";
import {useEventRuntimeController} from "../controllers/useEventRuntimeController";
import {
  eventRuntimeTimestampMillis,
  eventVenueSessionTokenFromFragment,
  normalizeEventRuntimeLayoutUnits,
  resolveEventRuntimeCeremony,
  resolveEventRuntimeSocialMission,
  shouldRenderEventRuntimeRoomMap,
  visibleEventRuntimeStandingRound,
  type EventRuntimeBootstrap,
  type EventRuntimeCeremony,
  type EventRuntimeStandingRound,
  type EventRuntimeStandings,
} from "../model/eventRuntimeModel";
import {
  eventRuntimeCeremonyTickMs,
  eventRuntimeRevealAnimation,
  eventRuntimeVisualAssets,
  resolveEventRuntimeMarqueeFrame,
} from "../model/eventRuntimeMotion";
import {phoneCodeCopy, phoneStepField} from "@content/phoneField";
import {catchPhoneDisplay} from "@catch/web-ui/phone";

export type EventRuntimeController = ReturnType<typeof useEventRuntimeController>;
type RuntimeEvent = EventRuntimeBootstrap["event"];
type ItineraryItem = NonNullable<RuntimeEvent["itinerary"]>[number];

const noop = () => undefined;

/** The night's color comes from how the evening runs; a host-led or open night stays ink. */
const formatForInteractionModel: Record<RuntimeEvent["interactionModel"], CatchFormat | null> = {
  pacePods: "run",
  pairedRotations: "courts",
  teamRotations: "games",
  seatedTable: "dinner",
  freeFormMixer: "nightsOut",
  hostLedProgram: null,
  openFormat: null,
};

export function EventRuntimePage() {
  const {publicRuntimeId = ""} = useParams<{publicRuntimeId: string}>();
  const [venueSessionToken] = useState(() =>
    eventVenueSessionTokenFromFragment(window.location.hash)
  );
  useEffect(() => {
    if (!venueSessionToken) return;
    window.history.replaceState(
      null,
      "",
      `${window.location.pathname}${window.location.search}`
    );
  }, [venueSessionToken]);
  const controller = useEventRuntimeController(
    publicRuntimeId,
    venueSessionToken
  );
  return <EventRuntimeView controller={controller} />;
}

/**
 * A guest's night in the browser, without the app (P4.6): the RbWebLiveJoin
 * board until the guest is in, then the RbWebLive round and the
 * RbWebLiveReveal scores, all on the night ground under the site top bar.
 * The phone-code entry, the session, the live state and every action are the
 * controller's; this only draws them.
 */
export function EventRuntimeView({controller}: {controller: EventRuntimeController}) {
  const event = controller.bootstrap?.event ?? null;
  const format = event ? formatForInteractionModel[event.interactionModel] : null;
  return (
    <RuntimeShell format={format}>
      <RuntimeStage controller={controller} format={format} />
    </RuntimeShell>
  );
}

function RuntimeShell({format, children}: {format: CatchFormat | null; children: ReactNode}) {
  return (
    <CatchRoot format={format ?? undefined} theme="night">
      <CatchTopBar
        actions={<CatchButton href={copy.getAppHref} label={copy.getApp} size="sm" />}
        homeHref="/"
        title={publicSiteCopy.wordmark}
        variant="site"
      />
      <WebsitePageMain id="event-runtime">
        <CatchPageBody gutter={false} pb="s8" pt="s4">
          <CatchPaneLayout main={<CatchStack gap={16}>{children}</CatchStack>} pattern="reading" />
        </CatchPageBody>
      </WebsitePageMain>
    </CatchRoot>
  );
}

function RuntimeStage({controller, format}: {controller: EventRuntimeController; format: CatchFormat | null}) {
  const event = controller.bootstrap?.event ?? null;
  const pending = controller.pending;
  switch (controller.stage) {
    case "loading":
      return <CatchSkeleton count={4} label={copy.brand} shape="rows" />;
    case "failed":
      return (
        <CatchErrorState isPageTitle message={controller.status.message} onRetry={() => void controller.retryLoad()}
          retryLabel={copy.failedAction} retrying={pending} title={copy.failedTitle} />
      );
    case "unavailable":
      return (
        <>
          <CatchEmptyState actions={<CatchButton href="/help/" label={copy.helpAction} variant="quiet" />} icon="link"
            isPageTitle message={copy.unavailableBody} title={copy.unavailableTitle} />
          <RuntimeStatus status={controller.status} />
        </>
      );
    case "phone":
    case "otp": {
      const sent = controller.stage === "otp";
      return (
        <>
          <JoinHead body={sent ? copy.otpBody : copy.joinLead} event={event}
            title={event ? copy.joinTitle(event.title) : sent ? copy.otpTitle : copy.phoneTitle} />
          <CatchPhoneCodeStep
            {...phoneStepField}
            boxed
            code={controller.code}
            copy={{...phoneCodeCopy, phone: copy.phoneLabel, phoneHint: copy.phonePlaceholder, send: copy.sendCode,
              code: copy.otpLabel, verify: copy.confirmCode}}
            error={controller.status.tone === "is-error" ? controller.status.message : null}
            id="event-runtime"
            message={controller.status.message}
            onChangeNumber={controller.changePhone}
            onCodeChanged={controller.setCode}
            onPhoneChanged={controller.setPhoneNumber}
            onResend={() => void controller.resendCode()}
            onSend={(submitted) => void controller.handlePhoneSubmit(submitted)}
            onVerify={(submitted) => void controller.handleCodeSubmit(submitted)}
            pending={pending}
            phone={controller.phoneNumber}
            recaptchaId={controller.recaptchaContainerId}
            resendIn={controller.resendIn}
            step={sent ? "code" : "phone"}
          />
          {sent ? null : <QrNote />}
        </>
      );
    }
    case "profile":
      return (
        <>
          <JoinHead body={copy.joinLead} event={event} title={event ? copy.joinTitle(event.title) : copy.profileTitle} />
          <CatchForm data-fields="boxed" onSubmit={controller.handleProfileSubmit} pending={pending}>
            <CatchStack gap={16}>
              {controller.phoneNumber ? (
                <CatchField id="event-runtime-phone-verified" inputMode="readOnly" keyboardType="phone" recipe="input"
                  suffixText={copy.verified} title={copy.phoneLabel} value={catchPhoneDisplay(controller.phoneNumber)} />
              ) : null}
              <CatchField autoComplete="name" id="event-runtime-name" maxLength={120}
                onChanged={(value) => controller.setDisplayName(value)} recipe="input"
                title={copy.displayNameLabel} value={controller.displayName} />
              {controller.preEventFieldId ? (
                <>
                  <PreEventProfileField controller={controller} />
                  <CatchCheckboxInput label={copy.preEventSensitiveConsent}
                    onChanged={(checked) => controller.setPreEventConsent(checked)} value={controller.preEventConsent} />
                </>
              ) : null}
              {controller.offersPreferenceProfile ? (
                <>
                  <CatchCheckboxInput label={copy.preferenceOptIn}
                    onChanged={(checked) => controller.setPreferenceProfileEnabled(checked)}
                    value={controller.preferenceProfileEnabled} />
                  {controller.preferenceProfileEnabled ? (
                    <PreferenceProfileFields controller={controller} />
                  ) : (
                    <CatchText tone="secondary" variant="body-small">{copy.preferenceSkipped}</CatchText>
                  )}
                </>
              ) : null}
              <CatchCheckboxInput label={copy.prefillConsent}
                onChanged={(checked) => controller.setSaveAsCatchPrefill(checked)} value={controller.saveAsCatchPrefill} />
              <CatchButton fill label={copy.continueAction} onPressed={noop} status={pending ? "loading" : "idle"} type="submit" />
              <RuntimeStatus status={controller.status} />
            </CatchStack>
          </CatchForm>
          <QrNote />
        </>
      );
    case "approval":
      return (
        <>
          <JoinHead body={copy.approvalBody} event={event} title={copy.approvalTitle} />
          <CatchButton fill label={copy.refreshAction} onPressed={() => void controller.handleRefresh()}
            status={pending ? "loading" : "idle"} />
          <RuntimeStatus status={controller.status} />
        </>
      );
    case "venue":
      return (
        <>
          <JoinHead body={copy.venueBody} event={event} title={copy.venueTitle} />
          {event && controller.uid ? <GuestMatches eventId={event.eventId} format={format} uid={controller.uid} /> : null}
          {event ? <ArrivalGuidance event={event} /> : null}
          <MessagingPreferences controller={controller} />
          <RuntimeStatus status={controller.status} />
        </>
      );
    case "runtime":
      return event ? <LiveRuntime controller={controller} format={format} /> : null;
  }
}

/** The join frame's opening: when and where, the page title and its lead. */
function JoinHead({event, title, body}: {event?: RuntimeEvent | null; title: string; body?: string}) {
  return (
    <>
      <CatchStack gap={8}>
        {event ? (
          <CatchText tone="secondary" variant="label-kicker">
            {event.serverTimeMillis >= event.startTimeMillis ?
              copy.joinKicker(event.locationName) :
              copy.joinKickerUpcoming(event.locationName, time(event.startTimeMillis, readerTimeZone))}
          </CatchText>
        ) : null}
        <CatchText as="h1" variant="page-title">{title}</CatchText>
        {body ? <CatchText tone="secondary" variant="body">{body}</CatchText> : null}
      </CatchStack>
    </>
  );
}

function QrNote() {
  return <CatchText tone="secondary" variant="body-small">{copy.qrNote}</CatchText>;
}

function RuntimeStatus({status}: {status: FormStatus}) {
  return (
    <CatchText role="status" tone={status.tone === "is-error" ? "danger" : "secondary"} variant="body-small">
      {status.message}
    </CatchText>
  );
}

/** A labelled row of chips: radios for one answer, pressed toggles for several. */
function ChoiceGroup({label, options, isSelected, onSelect, multiple = false, disabled = false}: {
  label: string;
  options: readonly {id: string; label: string}[];
  isSelected: (id: string) => boolean;
  onSelect: (id: string) => void;
  multiple?: boolean;
  disabled?: boolean;
}) {
  return (
    <CatchStack gap={8}>
      <CatchText variant="label-action">{label}</CatchText>
      <CatchStack aria-label={label} direction="row" gap={6} role={multiple ? "group" : "radiogroup"} wrap>
        {options.map((option) => (
          <CatchChip disabled={disabled} key={option.id} kind={multiple ? "filter" : "choice"} label={option.label}
            onPressed={() => onSelect(option.id)} selected={isSelected(option.id)} />
        ))}
      </CatchStack>
    </CatchStack>
  );
}

function PreEventProfileField({controller}: {controller: EventRuntimeController}) {
  switch (controller.preEventFieldId) {
    case "paceBand":
      return <ChoiceGroup isSelected={(id) => controller.paceBand === id} label={copy.paceBandLabel}
        onSelect={(id) => controller.setPaceBand(id as typeof eventRuntimePaceBandOptions[number]["id"])}
        options={eventRuntimePaceBandOptions} />;
    case "skillBand":
      return <ChoiceGroup isSelected={(id) => controller.skillBand === id} label={copy.skillBandLabel}
        onSelect={(id) => controller.setSkillBand(id as typeof eventRuntimeSkillBandOptions[number]["id"])}
        options={eventRuntimeSkillBandOptions} />;
    case "dietaryAndSeatingNotes":
      return (
        <CatchField id="event-runtime-dietary-seating" inputHint={copy.dietaryAndSeatingPlaceholder} maxLength={300}
          maxLines={3} onChanged={(value) => controller.setDietaryAndSeatingNotes(value)} recipe="input"
          title={copy.dietaryAndSeatingLabel} value={controller.dietaryAndSeatingNotes} />
      );
    case "questionnaireAnswerIds":
      return (
        <CatchStack gap={16}>
          <CatchStack gap={4}>
            <CatchText as="h2" variant="title-bar">{controller.questionnaire.title}</CatchText>
            <CatchText tone="secondary" variant="body-small">{copy.preEventBody}</CatchText>
          </CatchStack>
          <QuestionnaireQuestions controller={controller} />
        </CatchStack>
      );
    case "teamName":
      return (
        <CatchField helperText={copy.teamNameHelp} id="event-runtime-team-name" inputHint={copy.teamNamePlaceholder}
          maxLength={80} onChanged={(value) => controller.setTeamName(value)} recipe="input"
          title={copy.teamNameLabel} value={controller.teamName} />
      );
    case null:
      return null;
  }
}

function QuestionnaireQuestions({controller}: {controller: EventRuntimeController}) {
  return (
    <CatchStack gap={16}>
      {controller.questionnaire.questions.map((question) => (
        <ChoiceGroup isSelected={(id) => controller.questionAnswers[question.id] === id} key={question.id}
          label={question.prompt} onSelect={(id) => controller.selectQuestionAnswer(question.id, id)}
          options={question.options} />
      ))}
    </CatchStack>
  );
}

function PreferenceProfileFields({controller}: {controller: EventRuntimeController}) {
  return (
    <CatchStack gap={16}>
      <ChoiceGroup isSelected={(id) => controller.gender === id} label={copy.genderLabel}
        onSelect={(id) => controller.setGender(id as typeof eventRuntimeGenderOptions[number]["id"])}
        options={eventRuntimeGenderOptions} />
      <ChoiceGroup isSelected={(id) => controller.interestedInGenders.includes(id as typeof eventRuntimeGenderOptions[number]["id"])}
        label={copy.interestedLabel} multiple
        onSelect={(id) => controller.toggleInterest(id as typeof eventRuntimeGenderOptions[number]["id"])}
        options={eventRuntimeGenderOptions} />
      <CatchCheckboxInput label={copy.sensitiveConsent}
        onChanged={(checked) => controller.setSensitiveConsent(checked)} value={controller.sensitiveConsent} />
    </CatchStack>
  );
}

function MessagingPreferences({controller}: {controller: EventRuntimeController}) {
  const event = controller.bootstrap?.event;
  const attendeeId = controller.bootstrap?.participant?.eventAttendeeId;
  const uid = controller.uid;
  if (!event || !attendeeId) return null;
  return (
    <>
      {uid && controller.liveState.plan?.sendsMessages ?
        <EventUpdateEmailPanel email={controller.verifiedEmail} eventId={event.eventId} key={uid} uid={uid} /> : null}
      <EventSmsPreferencePanel attendeeId={attendeeId} eventId={event.eventId} />
      <EventRcsPreferencesPanel attendeeId={attendeeId} eventId={event.eventId} />
      <EventWhatsappPreferencesPanel attendeeId={attendeeId} eventId={event.eventId} />
    </>
  );
}

function Photos({controller: {bootstrap, uid}}: {controller: EventRuntimeController}) {
  return bootstrap && uid ? <EventPhotos eventId={bootstrap.event.eventId} key={uid} uid={uid} /> : null;
}

/** The round (RbWebLive) and, once the final scores are out, the reveal (RbWebLiveReveal). */
function LiveRuntime({controller, format}: {controller: EventRuntimeController; format: CatchFormat | null}) {
  const bootstrap = controller.bootstrap!;
  const event = bootstrap.event;
  const plan = controller.liveState.plan;
  const standings = controller.liveState.standings;
  const standingRound = visibleEventRuntimeStandingRound(plan, standings);
  const finalReveal = standingRound !== null && (plan?.status === "complete" || controller.eventEnded);
  const assignments = controller.liveState.assignments;
  const profile = bootstrap.participant?.runtimeProfile ?? null;
  const yours = yourUnitLabels(controller);
  // Past its scheduled end an event can still be running late; then the live screen stays, under the thanks.
  const live = !controller.eventEnded || plan?.status === "live";
  const hello = leadingHello(controller);
  const meta = copy.liveMeta([...new Set([
    profile?.displayName || controller.displayName,
    profile?.teamName ?? "",
    ...assignments.map((assignment) => assignment.displayTitle),
  ].filter(Boolean))]);

  return (
    <>
      <CatchStack align="start" direction="row" gap={12} justify="between">
        <CatchStack gap={2}>
          <CatchText as="h1" variant="title-bar">{event.title}</CatchText>
          {meta ? <CatchText tone="secondary" variant="body-meta">{meta}</CatchText> : null}
        </CatchStack>
        <CatchBadge label={copy.checkedInCount(event.checkedInCount)} />
      </CatchStack>

      {finalReveal && standings ? (
        <>
          <PlaceSpotlight format={format} kicker={copy.finalScoresKicker} round={standingRound} standings={standings} yours={yours} />
          <StandingsSection round={standingRound} standings={standings} title={copy.everyoneTitle} yours={yours} />
          <AfterTheNight controller={controller} />
          <Photos controller={controller} />
          <ConversationTile controller={controller} />
          <CatchStack gap={8}>
            <StayInTouchButton controller={controller} />
            <HelpButton />
          </CatchStack>
        </>
      ) : (
        <>
          <AfterTheNight controller={controller} />
          {live && hello ? <HelloSpotlight controller={controller} format={format} mission={hello} /> : null}
          {controller.uid ? (
            <GuestMatches eventId={event.eventId} format={format} note={live ? plan?.attendeePrompt : null}
              otherwise={live ? <NowSpotlight controller={controller} format={format} /> : null} uid={controller.uid} />
          ) : live ? <NowSpotlight controller={controller} format={format} /> : null}
          <ConversationTile controller={controller} />
          {live ? <LiveModules controller={controller} /> : null}
          <Photos controller={controller} />
          {live ? (
            <>
              <ArrivalGuidance event={event} />
              <ShareTile controller={controller} />
            </>
          ) : null}
          <CatchStack gap={8}>
            {controller.eventEnded ? <StayInTouchButton controller={controller} /> : null}
            <AskHostButton controller={controller} />
            <SafetyButton />
          </CatchStack>
          {controller.eventEnded ? null :
            <CatchText align="center" tone="secondary" variant="body-small">{copy.noAppNote}</CatchText>}
        </>
      )}

      {controller.eventEnded && feedbackStatus(controller.status) ? null : <RuntimeStatus status={controller.status} />}
      <MessagingPreferences controller={controller} />
      <CatchText tone="tertiary" variant="body-small">{copy.privacyNote}</CatchText>
    </>
  );
}

/** Your own name and your team, table or pod names, to find your row in the scores. */
function yourUnitLabels(controller: EventRuntimeController): ReadonlySet<string> {
  return new Set([
    controller.bootstrap?.participant?.runtimeProfile?.displayName ?? "",
    controller.bootstrap?.participant?.runtimeProfile?.teamName ?? "",
    ...controller.liveState.assignments.flatMap((assignment) => [assignment.unitLabel ?? "", assignment.displayTitle]),
  ].filter(Boolean));
}

/** The app page; the feedback form, when the host asks for it, comes first. */
function StayInTouchButton({controller}: {controller: EventRuntimeController}) {
  const asksFeedback = controller.eventEnded && controller.bootstrap!.event.moduleIds.includes("decomposed_feedback");
  return <CatchButton fill href={copy.getAppHref} label={copy.stayInTouch} variant={asksFeedback ? "secondary" : "primary"} />;
}

function HelpButton() {
  return <CatchButton fill href="/help/" label={copy.helpAction} leadingIcon="help" variant="secondary" />;
}

/** Opens a case the host's live console sees; safety concerns keep their own route. */
function AskHostButton({controller}: {controller: EventRuntimeController}) {
  return (
    <CatchButton fill label={copy.hostHelpAction} leadingIcon="help" onPressed={() => void controller.requestHostHelp()}
      status={controller.pending ? "loading" : "idle"} variant="secondary" />
  );
}

function SafetyButton() {
  return <CatchButton fill href="/help/" label={copy.safetyAction} variant="quiet" />;
}

/** The step happening now, in the night's color: where it sits in the run of show, the host's note and the time left. */
function NowSpotlight({controller, format}: {controller: EventRuntimeController; format: CatchFormat | null}) {
  const event = controller.bootstrap!.event;
  const plan = controller.liveState.plan;
  const nowMillis = useClock(event.serverTimeMillis);
  const frame = useCeremonyFrame(resolveEventRuntimeCeremony(event.eventId, plan), plan?.revealStatus ?? "idle");
  const animation = eventRuntimeRevealAnimation(frame);
  const itinerary = sortedItinerary(event);
  const currentIndex = currentItineraryIndex(event, itinerary, nowMillis);
  const current = currentIndex >= 0 ? itinerary[currentIndex] : null;
  const startsAt = current ? itemStartMillis(event, current) : 0;
  const endsAt = current ? itemEndMillis(event, itinerary, currentIndex) : null;
  const timed = current !== null && endsAt !== null && endsAt > nowMillis;
  const note = plan?.attendeePrompt ?? current?.description ?? null;
  const lead = animation ? null : pageLead(controller, nowMillis);
  if (lead) {
    const {group, place} = lead;
    const stop = current ?? itinerary[0] ?? null;
    return (
      <>
        {group ? (
          <CatchSurface block="spotlight" color={format ?? "ink"}>
            <CatchStack gap={8}>
              <CatchText variant="label-kicker">{copy.yourGroup}</CatchText>
              <CatchText as="h2" variant="display-lg">{group.displayTitle}</CatchText>
              <CatchText variant="title-bar">{copy.groupWhere(stop?.location?.name ?? event.locationName,
                time(stop ? itemStartMillis(event, stop) : event.startTimeMillis, readerTimeZone))}</CatchText>
              {group.displaySubtitle ? <CatchText variant="body">{group.displaySubtitle}</CatchText> : null}
            </CatchStack>
          </CatchSurface>
        ) : null}
        {place ? (
          <PlaceSpotlight format={format} kicker={copy.scoresAfterRound(place.round.roundIndex + 1)} round={place.round}
            standings={place.standings} yours={yourUnitLabels(controller)} />
        ) : null}
        {current || note ? (
          <CatchSurface block="tile">
            <CatchStack gap={4}>
              <CatchStack direction="row" gap={12} justify="between">
                <CatchText tone="secondary" variant="label-kicker">
                  {current ? copy.nowStep(currentIndex + 1, itinerary.length) : copy.nowKicker}
                </CatchText>
                {timed ? <CatchText numeric tone="secondary" variant="label-kicker">
                  {copy.minutesLeft(Math.ceil((endsAt - nowMillis) / 60_000))}
                </CatchText> : null}
              </CatchStack>
              <CatchText as="h2" variant="title-bar">{current?.title ?? copy.runtimeEyebrow}</CatchText>
              {note ? <CatchText tone="secondary" variant="body-small">{note}</CatchText> : null}
            </CatchStack>
          </CatchSurface>
        ) : null}
      </>
    );
  }
  return (
    <CatchSurface block="spotlight" color={format ?? "ink"} data-phase={frame.phase}>
      <CatchStack gap={8}>
        <CatchStack direction="row" gap={12} justify="between">
          <CatchText variant="label-kicker">
            {current ? copy.nowStep(currentIndex + 1, itinerary.length) : copy.nowKicker}
          </CatchText>
          {timed ? (
            <CatchText numeric variant="label-kicker">{copy.minutesLeft(Math.ceil((endsAt - nowMillis) / 60_000))}</CatchText>
          ) : null}
        </CatchStack>
        <CatchText as="h2" variant="display-lg">{current?.title ?? copy.runtimeEyebrow}</CatchText>
        {note ? <CatchText variant="body">{note}</CatchText> : null}
        {timed ? (
          <CatchMeter label={copy.stepMeterLabel} max={endsAt - startsAt} value={nowMillis - startsAt} />
        ) : null}
        {animation ? (
          <>
            <LottieAnimationControl progress={animation.progress} source={eventRuntimeVisualAssets[animation.assetId]} />
            <CatchMeter label={copy.revealMeterLabel} value={Math.round(frame.phaseProgress * 100)} />
          </>
        ) : null}
      </CatchStack>
    </CatchSurface>
  );
}

/** The hello the guest asked for, until they answer or skip it. The shared countdown goes first. */
function leadingHello({bootstrap, firstHelloSkipped, liveState: {mission, plan}}: EventRuntimeController) {
  return mission?.status === "active" && !firstHelloSkipped && plan?.revealStatus !== "countingDown" &&
    bootstrap!.event.moduleIds.includes("first_hello_check_in") ? mission : null;
}

/** The person to find, large, and what to ask them. */
function HelloSpotlight({controller, format, mission}: {
  controller: EventRuntimeController; format: CatchFormat | null; mission: NonNullable<ReturnType<typeof leadingHello>>;
}) {
  return (
    <CatchSurface block="spotlight" color={format ?? "ink"}>
      <CatchStack gap={8}>
        <CatchText variant="label-kicker">{copy.helloKicker}</CatchText>
        <CatchText as="h2" variant="display-lg">{copy.firstHelloFind(mission.targetDisplayName)}</CatchText>
        <CatchText variant="body">{mission.targetContext}</CatchText>
        <CatchText as="h3" variant="title-bar">{mission.question}</CatchText>
        <HelloAnswers controller={controller} mission={mission} />
        <CatchStack align="start">
          <CatchButton label={copy.firstHelloSkip} onPressed={controller.skipFirstHello} variant="quiet" />
        </CatchStack>
      </CatchStack>
    </CatchSurface>
  );
}

function HelloAnswers({controller, mission}: {
  controller: EventRuntimeController; mission: NonNullable<EventRuntimeController["liveState"]["mission"]>;
}) {
  return (
    <ChoiceGroup disabled={controller.pending || mission.status !== "active"}
      isSelected={(id) => mission.selectedAnswerId === id} label={copy.firstHelloAnswer}
      onSelect={(id) => void controller.completeFirstHello(id)} options={mission.answerOptions} />
  );
}

/** What the page leads with in place of the step: the hello, your place after a round, or your new group. */
function pageLead(controller: EventRuntimeController, nowMillis: number) {
  const {plan, standings} = controller.liveState;
  if (leadingHello(controller)) return {group: null, place: null};
  const round = visibleEventRuntimeStandingRound(plan, standings);
  const yours = yourUnitLabels(controller);
  if (standings && round?.entries.some((entry) => yours.has(entry.unitLabel))) return {group: null, place: {round, standings}};
  const group = leadingGroup(controller, nowMillis);
  return group ? {group, place: null} : null;
}

/** How long a new group keeps the top of the page. */
const groupLeadMs = 20 * 60_000;

/**
 * The guest's own group while where to go and who with is the first
 * question: until the second step begins, and for a while after the host
 * gives it out or changes it. A plan of several rotations names no one
 * group, and a group waiting for the reveal stays hidden.
 */
function leadingGroup(controller: EventRuntimeController, nowMillis: number) {
  const event = controller.bootstrap!.event;
  if (controller.liveState.standings ||
      (event.moduleIds.includes("live_reveal") && controller.liveState.plan?.revealStatus !== "revealed")) return null;
  const group = controller.liveState.assignments.find((assignment) =>
    assignment.moduleId === "micro_pods" && !assignment.groupRotationSlots?.length);
  if (!group) return null;
  const givenOutAt = eventRuntimeTimestampMillis(group.updatedAt);
  const fresh = givenOutAt !== null && nowMillis - givenOutAt < groupLeadMs;
  return fresh || currentItineraryIndex(event, sortedItinerary(event), nowMillis) <= 0 ? group : null;
}

/** Ticks the reveal ceremony on the server's clock while it runs. */
function useCeremonyFrame(ceremony: EventRuntimeCeremony | null, revealStatus: "idle" | "countingDown" | "revealed") {
  const [ceremonyNowMillis, setCeremonyNowMillis] = useState(() => Date.now());
  // The ceremony is rebuilt on every render; its end time says when it is a new one.
  const completesAtMillis = ceremony?.timeline.completesAtMillis ?? null;
  useEffect(() => {
    if (completesAtMillis === null || revealStatus === "idle") return;
    setCeremonyNowMillis(Date.now());
    const interval = window.setInterval(
      () => setCeremonyNowMillis(Date.now()),
      eventRuntimeCeremonyTickMs
    );
    return () => window.clearInterval(interval);
  }, [completesAtMillis, revealStatus]);
  return resolveEventRuntimeMarqueeFrame(ceremony, revealStatus, ceremonyNowMillis);
}

/** A minute clock that never runs behind the server's bootstrap time. */
function useClock(serverTimeMillis: number) {
  const [now, setNow] = useState(() => Date.now());
  useEffect(() => {
    const interval = window.setInterval(() => setNow(Date.now()), 30_000);
    return () => window.clearInterval(interval);
  }, []);
  return Math.max(now, serverTimeMillis);
}

/** The live modules a host has switched on: the hello, the prompts, your place and the scores. */
function LiveModules({controller}: {controller: EventRuntimeController}) {
  const event = controller.bootstrap!.event;
  const plan = controller.liveState.plan;
  const modules = new Set(event.moduleIds);
  const mission = controller.liveState.mission;
  const standings = controller.liveState.standings;
  const standingRound = visibleEventRuntimeStandingRound(plan, standings);
  const revealBlocked = modules.has("live_reveal") && plan?.revealStatus !== "revealed";
  const lateArrival = controller.liveState.lateArrival;
  const showLateArrival = lateArrival !== null &&
    lateArrival.targetRoundIndex > (plan?.publishedRotationRoundIndex ?? -1);
  const socialMission = modules.has("social_missions") ?
    resolveEventRuntimeSocialMission(event.interactionModel, plan?.activeStepIndex ?? 0) : null;
  // The group leading the page is listed again only for its place on the room map.
  const lead = pageLead(controller, useClock(event.serverTimeMillis));
  const assignments = controller.liveState.assignments.filter((assignment) =>
    assignment !== lead?.group || shouldRenderEventRuntimeRoomMap(event.layout, assignment));
  const yours = yourUnitLabels(controller);

  return (
    <>
      {modules.has("first_hello_check_in") && !controller.firstHelloSkipped && !leadingHello(controller) &&
        (mission || !controller.eventEnded) ? (
        <CatchSurface block="tile">
          <CatchStack gap={8}>
            <CatchText tone="secondary" variant="label-kicker">{copy.helloKicker}</CatchText>
            {!mission ? (
              <>
                <CatchText as="h2" variant="display-sm">{copy.firstHelloBody}</CatchText>
                <CatchStack align="start" direction="row" gap={8} wrap>
                  <CatchButton label={copy.firstHelloStart} onPressed={() => void controller.startFirstHello()} status={controller.pending ? "loading" : "idle"} />
                  <CatchButton label={copy.firstHelloSkip} onPressed={controller.skipFirstHello} variant="quiet" />
                </CatchStack>
              </>
            ) : (
              <>
                <CatchText as="h2" variant="display-sm">{firstHelloQuestion(mission)}</CatchText>
                <CatchText tone="secondary" variant="body-small">{mission.targetContext}</CatchText>
                <HelloAnswers controller={controller} mission={mission} />
                {mission.status === "active" ? (
                  <CatchStack align="start">
                    <CatchButton label={copy.firstHelloSkip} onPressed={controller.skipFirstHello} variant="quiet" />
                  </CatchStack>
                ) : <CatchText tone="success" variant="body-small">{copy.firstHelloComplete}</CatchText>}
              </>
            )}
          </CatchStack>
        </CatchSurface>
      ) : null}

      {socialMission ? (
        <CatchSurface block="tile">
          <CatchStack gap={8}>
            <CatchText tone="secondary" variant="label-kicker">{socialMission.disclosureLabel}</CatchText>
            <CatchText as="h2" variant="title-bar">{socialMission.title}</CatchText>
            <CatchText variant="body">{socialMission.body}</CatchText>
          </CatchStack>
        </CatchSurface>
      ) : null}

      {showLateArrival ? (
        <CatchSurface block="tile">
          <CatchStack gap={4}>
            <CatchText as="h2" variant="title-bar">{copy.lateArrivalTitle}</CatchText>
            <CatchText variant="body">{lateArrival.reason}</CatchText>
          </CatchStack>
        </CatchSurface>
      ) : null}

      {standings ? (
        standingRound ? (
          <StandingsSection round={standingRound} standings={standings}
            title={lead?.place ? copy.everyoneTitle : copy.scoresAfterRound(standingRound.roundIndex + 1)} yours={yours} />
        ) : (
          <CatchSection title={copy.standingsTitle}>
            <CatchSurface><CatchText tone="secondary" variant="body-small">{copy.revealWaiting}</CatchText></CatchSurface>
          </CatchSection>
        )
      ) : lead?.group && !assignments.length ? null : revealBlocked || !assignments.length ? (
        <CatchSection title={copy.assignmentTitle}>
          <CatchSurface>
            <CatchText tone="secondary" variant="body-small">{revealBlocked ? copy.revealWaiting : copy.assignmentEmpty}</CatchText>
          </CatchSurface>
        </CatchSection>
      ) : (
        <CatchSection container="tile" title={copy.assignmentTitle}>
          {assignments.map((assignment) => (
            <CatchIndexRow
              body={assignment.whySummary}
              footer={shouldRenderEventRuntimeRoomMap(event.layout, assignment) ? (
                <CatchFloorPlan
                  assignedLabel={copy.roomMapAssigned}
                  assignedUnitId={assignment.layoutUnitId!}
                  confirmedLabel={copy.roomMapConfirmed}
                  confirmedUnitId={assignment.confirmedLayoutUnitId}
                  positions={normalizeEventRuntimeLayoutUnits(event.layout.units)}
                  selfLabel={copy.roomMapSelf}
                  subtitle={copy.roomMapSubtitle}
                  title={copy.roomMapTitle}
                  units={event.layout.units}
                />
              ) : undefined}
              key={assignment.moduleId}
              meta={assignment.label}
              subtitle={assignment.displaySubtitle ?? undefined}
              title={assignment.displayTitle}
              wrap
            />
          ))}
        </CatchSection>
      )}

      {modules.has("compatibility_questionnaire") ? (
        <CatchSurface block="tile">
          <CatchStack gap={16}>
            <CatchStack gap={4}>
              <CatchText as="h2" variant="title-bar">{controller.questionnaire.title}</CatchText>
              <CatchText tone="secondary" variant="body-small">{copy.compatibilityBody}</CatchText>
            </CatchStack>
            <QuestionnaireQuestions controller={controller} />
            <CatchButton label={copy.compatibilitySave} onPressed={() => void controller.saveCompatibilityAnswers()} />
          </CatchStack>
        </CatchSurface>
      ) : null}

      {modules.has("wingman_requests") ? (
        <CatchSurface block="tile">
          <CatchStack gap={12}>
            <CatchStack gap={4}>
              <CatchText as="h2" variant="title-bar">{copy.wingmanTitle}</CatchText>
              <CatchText tone="secondary" variant="body-small">{copy.wingmanBody}</CatchText>
            </CatchStack>
            {controller.wingmanCandidates.length ? (
              <CatchField
                hintText={copy.wingmanSelect}
                id="event-runtime-wingman"
                itemLabelBuilder={(candidate) => candidate.displayName}
                itemValueBuilder={(candidate) => candidate.uid}
                onChanged={(candidate) => controller.setWingmanTargetUid(candidate?.uid ?? "")}
                recipe="select"
                title={copy.wingmanSelect}
                value={controller.wingmanCandidates.find(
                  (candidate) => candidate.uid === controller.wingmanTargetUid) ?? null}
                values={controller.wingmanCandidates}
              />
            ) : <CatchText tone="secondary" variant="body-small">
              {controller.wingmanCandidatesFailed ? copy.wingmanLoadFailed : copy.wingmanEmpty}
            </CatchText>}
            {controller.liveState.wingmanTargetUid ? (
              <CatchButton label={copy.wingmanWithdraw} onPressed={() => void controller.withdrawWingmanRequest()} variant="secondary" />
            ) : (
              <CatchButton label={copy.wingmanSubmit}
                onPressed={controller.wingmanTargetUid ? () => void controller.submitWingmanRequest() : null} />
            )}
          </CatchStack>
        </CatchSurface>
      ) : null}
    </>
  );
}

/** The question with the person's name in it, whichever way the server worded it. */
function firstHelloQuestion({question, targetDisplayName}: {question: string; targetDisplayName: string}) {
  return question.includes(targetDisplayName) ? question : `${copy.firstHelloMeet(targetDisplayName)} ${question}`;
}

function ShareTile({controller}: {controller: EventRuntimeController}) {
  return (
    <CatchSurface block="tile">
      <CatchStack gap={8}>
        <CatchText as="h2" variant="title-bar">{copy.shareTitle}</CatchText>
        <CatchText tone="secondary" variant="body-small">{copy.shareBody}</CatchText>
        <CatchStack align="start">
          <CatchButton
            label={controller.attendeeInviteLink ? copy.shareAction : copy.shareRetry}
            onPressed={() => controller.attendeeInviteLink ?
              void controller.shareEvent() : controller.retryAttendeeInviteLink()}
            status={controller.attendeeInviteLinkLoading ? "loading" : "idle"}
            variant="secondary"
          />
        </CatchStack>
      </CatchStack>
    </CatchSurface>
  );
}

/** Once the event is over: thanks, a quick rating, and what this host has next. */
function AfterTheNight({controller}: {controller: EventRuntimeController}) {
  const {event, organizerNext, participant} = controller.bootstrap!;
  if (!controller.eventEnded) return null;
  return (
    <>
      <CatchText as="h2" variant="display-lg">
        {copy.thanks(participant?.runtimeProfile?.displayName || controller.displayName || "")}
      </CatchText>
      {event.moduleIds.includes("decomposed_feedback") ? <FeedbackTile controller={controller} /> : null}
      {organizerNext ? <OrganizerNext next={organizerNext} /> : null}
    </>
  );
}

/** The host's next event with its way in, or their page while nothing is planned. */
function OrganizerNext({next}: {next: NonNullable<EventRuntimeBootstrap["organizerNext"]>}) {
  const {event} = next;
  return (
    <CatchSection container="tile" title={copy.nextFrom(next.name)}
      footer={event ? <CatchButton fill href={event.path} label={event.bookable ? copy.nextBook : copy.nextSee}
        variant="secondary" /> : undefined}>
      {event ? (
        <CatchIndexRow density="regular"
          meta={[event.priceLabel, event.placesLeft === null ? "" :
            event.placesLeft > 0 ? copy.nextPlaces(event.placesLeft) : copy.nextFull].filter(Boolean).join(" · ")}
          subtitle={[weekdayDayMonthTime(event.startTimeMillis, event.timezone), event.locationName].filter(Boolean).join(" · ")}
          title={event.title} wrap />
      ) : <CatchIndexRow density="regular" href={next.path} subtitle={copy.nextNothing} title={next.name} wrap />}
    </CatchSection>
  );
}

/** Once the event is over: who the guest remembers talking to. */
function ConversationTile({controller}: {controller: EventRuntimeController}) {
  if (!controller.eventEnded) return null;
  const graph = controller.conversationGraph;
  return (
    <CatchSurface block="tile">
      <CatchStack gap={12}>
        <CatchStack gap={4}>
          <CatchText as="h2" variant="title-bar">{graph?.prompt ?? copy.conversationTitle}</CatchText>
          <CatchText tone="secondary" variant="body-small">{copy.conversationBody}</CatchText>
        </CatchStack>
        {controller.conversationGraphLoading ? (
          <CatchText tone="secondary" variant="body-small">{copy.conversationLoading}</CatchText>
        ) : graph?.candidates.length ? (
          <>
            <CatchStack aria-label={graph.prompt} direction="row" gap={6} role="group" wrap>
              {graph.candidates.map((candidate) => (
                <CatchChip key={candidate.uid} kind="filter"
                  label={copy.conversationChip(candidate.displayName, candidate.assigned ? copy.conversationSuggested : null)}
                  onPressed={() => controller.toggleConversationUid(candidate.uid)}
                  selected={controller.selectedConversationUids.includes(candidate.uid)} />
              ))}
            </CatchStack>
            <CatchStack direction="row" gap={8} wrap>
              <CatchButton label={copy.conversationSave} onPressed={() => void controller.submitConversationGraph()} status={controller.pending ? "loading" : "idle"} />
              <CatchButton label={copy.conversationSkip}
                onPressed={controller.pending ? null : () => void controller.submitConversationGraph(true)} variant="secondary" />
            </CatchStack>
          </>
        ) : graph ? (
          <CatchText tone="secondary" variant="body-small">{copy.conversationEmpty}</CatchText>
        ) : null}
        <CatchText tone="tertiary" variant="body-small">{copy.conversationPrivacy}</CatchText>
      </CatchStack>
    </CatchSurface>
  );
}

/** The feedback form answers beside its own button; every other message sits at the foot of the page. */
function feedbackStatus({message}: FormStatus) {
  return message === copy.feedbackMissing || message === copy.feedbackSaved;
}

function FeedbackTile({controller}: {controller: EventRuntimeController}) {
  return (
    <CatchSurface block="tile">
      <CatchForm onSubmit={(submitEvent) => {
        submitEvent.preventDefault();
        void controller.submitFeedback();
      }} pending={controller.pending}>
        <CatchStack gap={16}>
          <CatchStack gap={4}>
            <CatchText as="h2" variant="title-bar">{copy.feedbackEvent(controller.bootstrap!.event.title)}</CatchText>
            <CatchText tone="secondary" variant="body-small">{copy.feedbackBody}</CatchText>
          </CatchStack>
          <RatingGroup label={copy.welcomeRating} onChange={controller.setWelcomeRating} value={controller.welcomeRating} />
          <RatingGroup label={copy.structureRating} onChange={controller.setStructureRating} value={controller.structureRating} />
          <CatchNumberField id="event-runtime-people-met" label={copy.peopleMet}
            onChanged={(value) => controller.setMetNewPeopleCount(value && Math.min(100, value))} value={controller.metNewPeopleCount} />
          <CatchCheckboxInput label={copy.safetyConcern}
            onChanged={(checked) => controller.setSafetyConcern(checked)} value={controller.safetyConcern} />
          <CatchField id="event-runtime-private-note" maxLength={500} maxLines={3}
            onChanged={(value) => controller.setPrivateNote(value)} recipe="input"
            title={copy.privateNote} value={controller.privateNote} />
          <CatchButton fill label={copy.feedbackSave} onPressed={noop} type="submit" />
          {feedbackStatus(controller.status) ? <RuntimeStatus status={controller.status} /> : null}
        </CatchStack>
      </CatchForm>
    </CatchSurface>
  );
}

const ratingOptions = [1, 2, 3, 4, 5].map((score) => ({id: String(score), label: String(score)}));

function RatingGroup({label, onChange, value}: {label: string; onChange: (value: number) => void; value: number | null}) {
  return <ChoiceGroup isSelected={(id) => id === String(value)} label={label}
    onSelect={(id) => onChange(Number(id))} options={ratingOptions} />;
}

/** After a round and at the reveal: your place, large, in the format's color. */
function PlaceSpotlight({format, kicker, round, standings, yours}: {
  format: CatchFormat | null;
  kicker: string;
  round: EventRuntimeStandingRound;
  standings: EventRuntimeStandings;
  yours: ReadonlySet<string>;
}) {
  const mine = round.entries.find((entry) => yours.has(entry.unitLabel)) ?? null;
  return (
    <CatchSurface block="spotlight" color={format ?? "ink"}>
      <CatchStack gap={8}>
        <CatchText variant="label-kicker">{kicker}</CatchText>
        {mine ? (
          <>
            <CatchText as="h2" numeric variant="display-hero">{copy.placeOrdinal(mine.position)}</CatchText>
            <CatchText variant="title-bar">
              {standings.unitOutcome === "score" ?
                copy.placeScore(mine.unitLabel, mine.value) : copy.placeRank(mine.unitLabel, mine.value)}
            </CatchText>
          </>
        ) : (
          <CatchText as="h2" variant="display-lg">{copy.standingsTitle}</CatchText>
        )}
      </CatchStack>
    </CatchSurface>
  );
}

function StandingsSection({title, round, standings, yours}: {
  title: string;
  round: EventRuntimeStandingRound;
  standings: EventRuntimeStandings;
  yours: ReadonlySet<string>;
}) {
  return (
    <CatchSection container="tile" title={title}>
      {round.entries.map((entry) => {
        const mine = yours.has(entry.unitLabel);
        return (
          <CatchIndexRow
            density="compact"
            key={entry.unitId}
            rank={entry.position}
            selected={mine}
            title={mine ? copy.yourRow(entry.unitLabel) : entry.unitLabel}
            value={standings.unitOutcome === "score" ? copy.scoreValue(entry.value) : copy.placeOrdinal(entry.value)}
            wrap
          />
        );
      })}
    </CatchSection>
  );
}

/** The run of show as a timeline, then route and pace groups and where the moving group is. */
function ArrivalGuidance({event}: {event: RuntimeEvent}) {
  const nowMillis = useClock(event.serverTimeMillis);
  const itinerary = sortedItinerary(event);
  const currentIndex = currentItineraryIndex(event, itinerary, nowMillis);
  const routePlan = event.routePlan ?? null;
  const livePosition = [...(event.livePositions ?? [])].sort((left, right) =>
    right.recordedAtMillis - left.recordedAtMillis
  )[0] ?? null;
  // Only an event that moves has a group to find.
  const moves = routePlan !== null || livePosition !== null;
  const nextPublishedStop = itinerary.find((item) =>
    itemStartMillis(event, item) >= event.serverTimeMillis &&
    (item.kind === "stop" || item.kind === "finish" || Boolean(item.location))
  ) ?? null;
  const paceGroups = [...(routePlan?.paceGroups ?? [])].sort((left, right) => left.sortOrder - right.sortOrder);

  return (
    <>
      {itinerary.length ? (
        <CatchSection container="tile" dividers="none" timeline title={copy.runOfShowTitle}>
          {itinerary.map((item, index) => (
            <CatchIndexRow
              density="compact"
              key={item.id}
              marker={timelineMarker(index, currentIndex)}
              subtitle={copy.liveMeta([item.description ?? "", item.location?.name ?? ""].filter(Boolean)) || undefined}
              time={time(itemStartMillis(event, item), readerTimeZone)}
              title={item.title}
              wrap
            />
          ))}
        </CatchSection>
      ) : null}

      {routePlan ? (
        <CatchSection container="tile" note={routePlan.path?.length ? copy.mappedRoute(routePlan.path.length) : undefined}
          title={copy.movementTitle}>
          {paceGroups.map((group) => (
            <CatchIndexRow
              density="compact"
              key={group.id}
              title={group.label}
              value={group.targetPaceSecondsPerKm ? copy.paceTarget(group.targetPaceSecondsPerKm) : undefined}
              wrap
            />
          ))}
        </CatchSection>
      ) : null}

      {moves && (livePosition || nextPublishedStop) ? (
        <CatchSurface block="tile">
          <CatchStack gap={8}>
            <CatchText as="h2" variant="title-bar">{copy.movingGroupTitle}</CatchText>
            <CatchText variant="body-small">
              {livePosition ? copy.movingGroupBody : copy.movingGroupScheduledBody}
            </CatchText>
            {livePosition ? (
              <>
                <CatchText tone="secondary" variant="body-meta">{copy.movingGroupUpdated(livePosition.recordedAtMillis)}</CatchText>
                <CatchRouteTrace
                  ariaLabel={copy.movingGroupMapLabel}
                  help={copy.movingGroupMapHelp}
                  marker={livePosition}
                  path={routePlan?.path ?? []}
                />
              </>
            ) : null}
            {nextPublishedStop ? (
              <CatchText variant="label-action">{copy.nextPublishedStop(nextPublishedStop.title)}</CatchText>
            ) : null}
          </CatchStack>
        </CatchSurface>
      ) : null}
    </>
  );
}

function timelineMarker(index: number, currentIndex: number): CatchMarkerProps {
  if (index < currentIndex) return {tone: "muted", size: 12};
  if (index === currentIndex) return {kind: "dot", tone: "format", size: 12, live: true};
  return {kind: "ring", size: 12};
}

function sortedItinerary(event: RuntimeEvent): ItineraryItem[] {
  return [...(event.itinerary ?? [])].sort((left, right) =>
    left.offsetMinutes - right.offsetMinutes || left.id.localeCompare(right.id)
  );
}

function itemStartMillis(event: RuntimeEvent, item: ItineraryItem) {
  return event.startTimeMillis + item.offsetMinutes * 60_000;
}

/** A step ends after its own duration, or when the next step starts. */
function itemEndMillis(event: RuntimeEvent, itinerary: readonly ItineraryItem[], index: number): number | null {
  const item = itinerary[index]!;
  if (item.durationMinutes) return itemStartMillis(event, item) + item.durationMinutes * 60_000;
  const next = itinerary[index + 1];
  return next ? itemStartMillis(event, next) : null;
}

function currentItineraryIndex(event: RuntimeEvent, itinerary: readonly ItineraryItem[], nowMillis: number) {
  let current = -1;
  itinerary.forEach((item, index) => {
    if (itemStartMillis(event, item) <= nowMillis) current = index;
  });
  return current;
}

