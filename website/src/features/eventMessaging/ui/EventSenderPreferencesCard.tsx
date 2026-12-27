import {CatchButton, CatchGroundCard, CatchSkeleton, CatchStack, CatchText} from "@catch/web-ui";
import type {SenderPreferenceControls, SenderPreferenceState, SenderPreferenceView} from "../model/senderPreferencePort";

interface View extends SenderPreferenceView {
  sender: {displayName: string; displayPhoneNumber?: string} | null;
  eventTitle?: string; phoneLastFour: string | null; consent: {text: string};
}
type Copy = Record<"title" | "earlierTitle" | "loading" | "loadFailed" | "refresh" |
  "senderUnavailable" | "earlierExplanation" | "explanation" | "phonePrefix" |
  "enabled" | "disabled" | "expired" | "retry" | "saving" | "turnOff" | "turnOn" |
  "rejected" | "changed" | "manageEarlier" | "previousSender" | "nextSender" | "backToCurrent", string>;

/** A status line: danger for a failure, secondary otherwise. */
function Status({error = false, message}: {error?: boolean; message: string}) {
  return <CatchText aria-live="polite" as="p" role="status" tone={error ? "danger" : "secondary"} variant="body-small">{message}</CatchText>;
}

export function EventSenderPreferencesCard({state, navigation, enable, disable, retry,
  refresh, next, previous, current, manageEarlier, copy, unavailableText}: SenderPreferenceControls & {
    state: SenderPreferenceState<View>; copy: Copy; unavailableText: string;
  }) {
  if (state.kind === "hidden" && !navigation.showNext) return null;
  const navigating = <T,>(handler: T): T | null => navigation.busy ? null : handler;
  return <CatchGroundCard as="section" ground="white" outlined>
    <CatchStack gap={12}>
      <CatchText as="h2" variant="title-row">{navigation.earlier ? copy.earlierTitle : copy.title}</CatchText>
      {state.kind === "loading" ? <CatchSkeleton count={2} label={copy.loading} shape="rows" /> : null}
      {state.kind === "error" ? <>
        <Status error message={copy.loadFailed} />
        <CatchStack align="start"><CatchButton label={copy.refresh} onPressed={navigating(refresh)} size="md" variant="secondary" /></CatchStack>
      </> : null}
      {state.kind === "ready" ? <>
        <CatchStack gap={2}>
          <CatchText as="p" variant="title-row">{state.view.sender?.displayName ?? copy.senderUnavailable}</CatchText>
          {state.view.sender && "displayPhoneNumber" in state.view.sender ?
            <CatchText as="p" numeric tone="secondary" variant="body-small">{state.view.sender.displayPhoneNumber}</CatchText> : null}
          {state.view.eventTitle ? <CatchText as="p" tone="secondary" variant="body-small">{state.view.eventTitle}</CatchText> : null}
        </CatchStack>
        <CatchText as="p" variant="body">{state.earlier ? copy.earlierExplanation : copy.explanation}</CatchText>
        {state.view.phoneLastFour ? <CatchText as="p" variant="body">{copy.phonePrefix} {state.view.phoneLastFour}.</CatchText> : null}
        {!state.earlier ? <CatchText as="p" tone="secondary" variant="body-small">{state.view.consent.text}</CatchText> : null}
        {state.view.preference !== "notSet" ? <Status message={
          state.view.preference === "enabled" ? copy.enabled :
            state.view.preference === "disabled" ? copy.disabled : copy.expired} /> : null}
        {state.uncertain ? <CatchStack align="start"><CatchButton label={copy.retry} onPressed={retry} size="md" /></CatchStack> :
          state.view.preference === "enabled" ?
            <CatchStack align="start"><CatchButton label={state.pending ? copy.saving : copy.turnOff}
              onPressed={disable} size="md" status={state.pending ? "loading" : "idle"} variant="secondary" /></CatchStack> :
            !state.earlier && state.view.canEnable ?
              <CatchStack align="start"><CatchButton label={state.pending ? copy.saving : copy.turnOn}
                onPressed={enable} size="md" status={state.pending ? "loading" : "idle"} /></CatchStack> :
              !state.earlier ? <CatchText as="p" tone="secondary" variant="body-small">{unavailableText}</CatchText> : null}
        {state.notice ? <Status error={state.uncertain || state.notice === copy.rejected ||
          state.notice === copy.changed} message={state.notice} /> : null}
      </> : null}
      <CatchStack direction="row" gap={8} wrap>
        {navigation.showEarlier ? <CatchButton label={copy.manageEarlier} onPressed={navigating(manageEarlier)} size="md" variant="secondary" /> : null}
        {navigation.showPrevious ? <CatchButton label={copy.previousSender} onPressed={navigating(previous)} size="md" variant="secondary" /> : null}
        {navigation.showNext ? <CatchButton label={copy.nextSender} onPressed={navigating(() => void next())} size="md" variant="secondary" /> : null}
        {navigation.showCurrent ? <CatchButton label={copy.backToCurrent} onPressed={navigating(current)} size="md" variant="secondary" /> : null}
      </CatchStack>
    </CatchStack>
  </CatchGroundCard>;
}
