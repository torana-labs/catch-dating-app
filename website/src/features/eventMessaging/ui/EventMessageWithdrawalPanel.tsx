import {useState} from "react";
import {CatchButton, CatchGroundCard, CatchSkeleton, CatchStack, CatchText} from "@catch/web-ui";
import type {GetEventAssistanceSmsWithdrawalCallablePayload as Credential} from "../../../shared/contracts/generated/getEventAssistanceSmsWithdrawalCallablePayload";
import {eventMessageWithdrawalCopy} from "../../../content/eventMessaging";
import {useEventMessageWithdrawalController, type MessageWithdrawalState, type MessageWithdrawalChannel} from "../controllers/useEventMessageWithdrawalController";

export function EventMessageWithdrawalPanel({credential, channel = "sms"}: {credential: Credential | null; channel?: MessageWithdrawalChannel}) {
  // A counted React key discards the prior scope without exposing its secret.
  const identity = JSON.stringify([channel, credential?.linkId, credential?.secret]);
  const [scope, setScope] = useState({identity, key: 0});
  if (scope.identity !== identity) setScope({identity, key: scope.key + 1});
  return <ScopedMessageWithdrawalPanel key={scope.key} credential={credential} channel={channel} />;
}
function ScopedMessageWithdrawalPanel({credential, channel}: {credential: Credential | null; channel: MessageWithdrawalChannel}) {
  return <EventMessageWithdrawalCard channel={channel} {...useEventMessageWithdrawalController(credential, channel)} />;
}
export function EventMessageWithdrawalCard({state, withdraw, refresh, channel = "sms"}: {
  channel?: MessageWithdrawalChannel;
  state: MessageWithdrawalState; withdraw: () => void; refresh: () => void;
}) {
  const copy = eventMessageWithdrawalCopy[channel];
  if (state.kind === "hidden") return null;
  const scoped = state.kind === "ready" && (state.uncertain || state.view.preference === "enabled");
  return <CatchGroundCard as="section" ground="white" outlined>
    <CatchStack gap={12}>
      <CatchText as="h2" variant="title-row">{copy.title}</CatchText>
      {state.kind === "loading" ? <CatchSkeleton count={2} label={copy.loading} shape="rows" /> : null}
      {state.kind === "error" ? <>
        <Status error message={copy.loadFailed} />
        <CatchStack align="start"><CatchButton label={copy.refresh} onPressed={refresh} size="md" variant="secondary" /></CatchStack>
      </> : null}
      {state.kind === "ready" ? <>
        {scoped ? <CatchText as="p" variant="body">{copy.withdrawalScope}</CatchText> : null}
        {scoped ?
          <CatchStack align="start"><CatchButton label={state.pending ? copy.saving : state.uncertain ? copy.retry : copy.turnOff}
            onPressed={withdraw} size="md" status={state.pending ? "loading" : "idle"} variant="secondary" /></CatchStack> :
          <Status message={state.view.preference === "expired" ? copy.expired : copy.withdrawalSaved} />}
        {state.notice ? <Status error={state.uncertain || state.notice === copy.rejected} message={state.notice} /> : null}
      </> : null}
    </CatchStack>
  </CatchGroundCard>;
}

function Status({error = false, message}: {error?: boolean; message: string}) {
  return <CatchText aria-live="polite" as="p" role="status" tone={error ? "danger" : "secondary"} variant="body-small">{message}</CatchText>;
}
