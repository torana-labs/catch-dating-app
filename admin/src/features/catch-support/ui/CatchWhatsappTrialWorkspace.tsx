import {CatchButton, CatchCheckboxInput, CatchField, CatchSection, CatchStack, CatchText} from "@catch/web-ui";
import {useAdminOperationPending} from "../../../shared/pendingOperation";
import {useCatchWhatsappTrialController} from
  "../controllers/useCatchWhatsappTrialController";
import {type CatchTrialApi, type CatchTrialScope} from
  "../api/catchWhatsappTrialRepository";
import {useCatchWhatsappAvailabilityController} from "../controllers/useCatchWhatsappAvailabilityController";

export function CatchWhatsappTrialWorkspace({scope, enabled: override, api}: {
  scope: CatchTrialScope; enabled?: boolean; api?: CatchTrialApi;
}) {
  const enabled = useCatchWhatsappAvailabilityController(scope, override);
  const controller = useCatchWhatsappTrialController({scope, enabled, api});
  const operationPending = useAdminOperationPending();
  const locked = controller.busy || operationPending;
  const canEdit = enabled && !locked && !controller.terminal &&
    Boolean(controller.inbound) && !controller.expired;
  return <CatchSection dividers="none" title="WhatsApp support"><CatchStack gap={12}>
    {!enabled ? <CatchText tone="secondary" as="p" variant="body-small">WhatsApp support is currently unavailable.</CatchText> : <>
      <CatchText tone="secondary" as="p" variant="body-small">Review one approved support request, then confirm the exact reply.</CatchText>
      <CatchField
        recipe="input"
        title="Support request ID"
        value={controller.eventId}
        onChanged={controller.setEventId}
        maxLength={69}
        inputMode={locked || controller.terminal ? "inactive" : "editable"}
        autoComplete="off"
      />
      <CatchStack direction="row">
        <CatchButton
          label="Review request"
          onPressed={locked || controller.terminal || !/^cwhe_[a-f0-9]{64}$/u.test(controller.eventId) ?
            null : () => void controller.review()}
          size="sm"
          variant="secondary"
        />
      </CatchStack>
      {controller.inbound ? <>
        <CatchField
          recipe="input"
          title="Received support request"
          value={controller.inbound.inboundText}
          onChanged={() => undefined}
          inputMode="readOnly"
          maxLines={4}
        />
        <CatchText tone="secondary" as="p" variant="body-small">Reply before {new Date(controller.inbound.deadlineMillis)
          .toLocaleString()}.</CatchText>
        <CatchField
          recipe="input"
          title="Exact reply"
          value={controller.replyBody}
          onChanged={controller.editReply}
          maxLines={4}
          maxLength={4096}
          inputMode={!canEdit ? "inactive" : "editable"}
        />
        <CatchCheckboxInput
          label="This message requests support, and I approve the exact reply shown."
          onChanged={canEdit ? controller.confirm : null}
          value={controller.phase === "confirmed"}
        />
        <CatchStack direction="row">
          <CatchButton
            label="Send this reply once"
            onPressed={!canEdit || controller.phase !== "confirmed" ? null : () => void controller.send()}
            size="sm"
          />
        </CatchStack>
      </> : null}
      {controller.expired ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">The reply window has expired.</CatchText> : null}
      {controller.phase === "unknown" ? <CatchText tone="secondary" as="p" variant="body-small" role="status">
        This attempt is reserved. Do not send again while its outcome is unconfirmed.
      </CatchText> : null}
      {controller.result ? <CatchText tone="secondary" as="p" variant="body-small" role="status">
        Reply recorded. Delivery status: {controller.result.deliveryStatus}.
      </CatchText> : null}
    </>}
    {controller.error ? <CatchText tone="secondary" as="p" variant="body-small" role="alert">{controller.error}</CatchText> : null}
  </CatchStack></CatchSection>;
}
