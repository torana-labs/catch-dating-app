import {monthDayYear, readerTimeZone} from "@catch/web-data/dates";
import {brand} from "@catch/brand";
import {
  CatchButton,
  CatchField,
  CatchIndexRow,
  CatchMomentField,
  CatchMoneyField,
  CatchNumberField,
  CatchSection,
  CatchStack,
  CatchText,
  CatchWorkspaceHeader,
} from "@catch/web-ui";
import {fieldCurrency} from "../../../shared/config/money";
import type {
  MessagingBudgetController,
  MessagingBudgetPurpose,
  MessagingBudgetRoute,
} from "../controllers/useMessagingBudgetController";
import type {
  OrganizerEntitlementController,
  OrganizerEntitlementSku,
  OrganizerEntitlementSource,
  OrganizerEntitlementUnit,
} from "../controllers/useOrganizerEntitlementController";

type Grant = NonNullable<OrganizerEntitlementController["entitlement"]>["grants"][number];
type SkuCatalog = NonNullable<OrganizerEntitlementController["entitlement"]>["skuCatalog"];

const skuValues: OrganizerEntitlementSku[] = [
  "wedding_essentials", "wedding_pro", "wedding_signature", "wedding_transport_addon", "planner_annual",
];
/** What a plan is called until its catalog has loaded. */
const skuNames: Record<OrganizerEntitlementSku, string> = {
  wedding_essentials: "Wedding Essentials",
  wedding_pro: "Wedding Pro",
  wedding_signature: "Wedding Signature",
  wedding_transport_addon: "Arrivals desk",
  planner_annual: "Planner, for a year",
};
const unitOptions: Array<{label: string; value: OrganizerEntitlementUnit}> = [
  {label: "For one wedding or program", value: "program"},
  {label: "For the organizer, for a year", value: "organizerYear"},
];
const sourceOptions: Array<{label: string; value: OrganizerEntitlementSource}> = [
  {label: "An invoice we sent", value: "manualInvoice"},
  {label: "Checkout", value: "checkout"},
  {label: "Promotion", value: "promo"},
];
const routeOptions: Array<{label: string; value: MessagingBudgetRoute}> = [
  {label: `${brand.name} SMS`, value: "catchEventSms"},
  {label: `${brand.name} RCS`, value: "catchEventRcs"},
  {label: "Organizer WhatsApp", value: "organizerEventWhatsapp"},
];
const purposeOptions: Array<{label: string; value: MessagingBudgetPurpose}> = [
  {label: "News about joining", value: "joiningUpdate"},
  {label: "How to join", value: "joiningInstructions"},
  {label: "Plan changed", value: "planChanged"},
  {label: "Event canceled", value: "eventCancelled"},
  {label: "Event finished", value: "eventFinished"},
  {label: "Something a guest must do", value: "guestRequirement"},
  {label: "Their place changed", value: "assignmentChanged"},
  {label: "Asking if they are taking part", value: "participationCheck"},
  {label: "Follow-up", value: "followUp"},
];
const decisionOptions: Array<{label: string; value: MessagingBudgetController["decisionKind"]}> = [
  {label: "Wait, we need to know more", value: "hold"},
  {label: "Approve the limits", value: "approve"},
  {label: "Turn it down", value: "reject"},
];

const count = new Intl.NumberFormat("en-IN");

function Select<T extends string>({title, value, options, onChanged}: {
  title: string;
  value: T;
  options: ReadonlyArray<{label: string; value: T}>;
  onChanged: (value: T) => void;
}) {
  return (
    <CatchField
      itemLabelBuilder={(option) => options.find((entry) => entry.value === option)?.label ?? option}
      onChanged={(next) => onChanged((next ?? options[0]!.value) as T)}
      recipe="select"
      title={title}
      value={value}
      values={options.map((option) => option.value)}
    />
  );
}

function Fact({title, value}: {title: string; value: string}) {
  return <CatchIndexRow subtitle={value} title={title} titleVariant="label-action" />;
}

function Warning({children}: {children: string}) {
  return <CatchText as="p" tone="warning" variant="body-meta">{children}</CatchText>;
}

function grantStatus(grant: Grant): string {
  if (grant.revoked) return "Revoked";
  if (grant.active) return "Active";
  if (grant.quantityRemaining <= 0) return "Used up";
  if (grant.validFromMillis > Date.now()) return "Scheduled";
  return "Ended";
}

function grantWindow(grant: Grant): string {
  return `${monthDayYear(grant.validFromMillis, readerTimeZone)} to ${grant.validUntilMillis === null ? "no end date" : monthDayYear(grant.validUntilMillis, readerTimeZone)}`;
}

function priceLabel(sku: SkuCatalog[string]): string {
  return sku.priceMinor === null ? "Price on request" : `${sku.currency} ${count.format(Math.round(sku.priceMinor / 100))}`;
}

function limitLabel(sku: SkuCatalog[string]): string {
  const parts: Array<[string, number | null]> = [
    ["guests", sku.limits.guests], ["functions", sku.limits.functions],
    ["team members", sku.limits.staffAssignments], ["moments a function", sku.limits.momentsPerFunction],
  ];
  return parts.map(([label, value]) => `${value === null ? "unlimited" : count.format(value)} ${label}`).join(" · ");
}

function back(onDone: () => void) {
  return {label: "Back to Payments", onPressed: onDone};
}

/** Plans granted by hand: load an organizer's ledger, grant a plan against an invoice, revoke one. */
export function renderPlansEditor(controller: OrganizerEntitlementController, onDone: () => void) {
  return <PlansEditor controller={controller} onDone={onDone} />;
}

function PlansEditor({controller, onDone}: {controller: OrganizerEntitlementController; onDone: () => void}) {
  const entitlement = controller.entitlement;
  const catalog = entitlement?.skuCatalog ?? null;
  const sku = catalog?.[controller.grantForm.sku] ?? null;
  const revoking = entitlement?.grants.find((grant) => grant.grantId === controller.revokeTargetGrantId) ?? null;
  return (
    <>
      <CatchWorkspaceHeader back={back(onDone)} kicker="Settings · Payments" title="Plans granted by hand" />
      <CatchStack gap={28}>
        <CatchText as="p" tone="secondary" variant="body-small">
          Use this when an organizer paid for a plan outside checkout. We write down the plan and they see it in the Host app. It takes no payment and sends no message.
        </CatchText>
        <CatchStack align="end" direction="row" gap={12}>
          <CatchField onChanged={controller.setOrganizerId} recipe="input" title="Organizer ID" value={controller.organizerId} />
          <CatchButton label={controller.isLoading ? "Loading" : "Load"} onPressed={controller.isLoading ? null : () => void controller.load()} variant="secondary" />
        </CatchStack>
        {entitlement ? (
          <CatchSection count={entitlement.grants.length}  title="Their plans">
            <Fact title="Used so far" value={`${count.format(entitlement.meters.flightDaysUsed)} flight days · ${count.format(entitlement.meters.waConversationsUsed)} WhatsApp conversations`} />
            {entitlement.grants.length === 0 ? <CatchText as="p" tone="secondary" variant="body-meta">No plan has been granted to this organizer.</CatchText> : null}
            {entitlement.grants.map((grant) => (
              <CatchIndexRow
                key={grant.grantId}
                subtitle={`${grantStatus(grant)} · ${count.format(grant.quantityRemaining)} of ${count.format(grant.quantityTotal)} left · ${grantWindow(grant)}`}
                title={grant.skuLabel}
                titleVariant="label-action"
                trailing={grant.revoked ? undefined : (
                  <CatchButton label="Take back" onPressed={() => controller.setRevokeTargetGrantId(grant.grantId)} size="sm" variant="secondary" />
                )}
              />
            ))}
          </CatchSection>
        ) : null}
        {revoking || controller.pendingRevoke ? (
          <CatchSection title={revoking ? `Take back ${revoking.skuLabel}` : "Finish taking a plan back"}>
            {controller.pendingRevoke ? (
              <Warning>{"We couldn't confirm that the plan was taken back. Try again: it can't happen twice. Or load this organizer's plans to see whether it worked."}</Warning>
            ) : null}
            <CatchField maxLines={2} onChanged={controller.setRevokeReason} recipe="input" title="Why" value={controller.revokeReason} />
            {controller.revokeDisabledReason ? <Warning>{controller.revokeDisabledReason}</Warning> : null}
            <CatchStack direction="row" gap={12} wrap>
              <CatchButton
                label={controller.isRevoking ? "Taking it back" : controller.pendingRevoke ? "Try again" : "Take it back"}
                onPressed={controller.revokeDisabledReason || controller.isRevoking ? null : () => void controller.revoke()}
              />
              <CatchButton label="Keep it" onPressed={() => controller.setRevokeTargetGrantId(null)} variant="secondary" />
            </CatchStack>
          </CatchSection>
        ) : null}
        <CatchSection title="Grant a plan">
          {controller.pendingGrant ? (
            <Warning>{`We couldn't confirm that ${controller.pendingGrant.organizerId} got ${catalog?.[controller.pendingGrant.sku]?.label ?? "the plan"}. Try again: it can't be given twice. The form stays as it is until we know.`}</Warning>
          ) : null}
          <Select
            onChanged={(value) => controller.setGrantField("sku", value)}
            options={skuValues.map((value) => ({value, label: catalog?.[value]?.label ?? skuNames[value]}))}
            title="Plan"
            value={controller.grantForm.sku}
          />
          {sku ? <Fact title={`${sku.label} · ${priceLabel(sku)}`} value={`${limitLabel(sku)} · includes ${count.format(sku.includedFlightDays)} flight days and ${count.format(sku.includedWaConversations)} WhatsApp conversations`} /> : null}
          <Select onChanged={(value) => controller.setGrantField("unit", value)} options={unitOptions} title="What it covers" value={controller.grantForm.unit} />
          <CatchNumberField label="How many" onChanged={(value) => controller.setGrantField("quantity", value)} value={controller.grantForm.quantity} />
          <CatchMomentField label="Starts (optional)" onChanged={(value) => controller.setGrantField("validFrom", value)} value={controller.grantForm.validFrom} />
          <CatchMomentField label="Ends (optional)" onChanged={(value) => controller.setGrantField("validUntil", value)} value={controller.grantForm.validUntil} />
          <Select onChanged={(value) => controller.setGrantField("source", value)} options={sourceOptions} title="Paid by" value={controller.grantForm.source} />
          <CatchField inputHint="2026-27/004" onChanged={(value) => controller.setGrantField("receiptRef", value)} recipe="input" title="Invoice number" value={controller.grantForm.receiptRef} />
          <CatchField maxLines={2} onChanged={(value) => controller.setGrantField("note", value)} recipe="input" title="Note" value={controller.grantForm.note} />
          {controller.grantDisabledReason ? <Warning>{controller.grantDisabledReason}</Warning> : null}
          <CatchButton
            label={controller.isGranting ? "Granting" : controller.pendingGrant ? "Try again" : "Grant the plan"}
            onPressed={controller.grantDisabledReason || controller.isGranting ? null : () => void controller.grant()}
          />
        </CatchSection>
      </CatchStack>
    </>
  );
}

/** One event's messaging budget: review the setup, record a decision, stage approved ceilings. */
export function renderMessagingBudgetEditor(controller: MessagingBudgetController, onDone: () => void) {
  return <MessagingBudgetEditor controller={controller} onDone={onDone} />;
}

function MessagingBudgetEditor({controller, onDone}: {controller: MessagingBudgetController; onDone: () => void}) {
  const review = controller.reviewResult?.review ?? null;
  const decision = controller.reviewResult?.decision ?? null;
  const currency = review?.budgets.kind === "reviewed" ? review.budgets.currency : null;
  return (
    <>
      <CatchWorkspaceHeader back={back(onDone)} kicker="Settings · Payments" title="Messaging budgets" />
      <CatchStack gap={28}>
        <CatchText as="p" tone="secondary" variant="body-small">
          Decide how much one event may spend on messages. Nothing here sends a message. Putting new limits in place switches them off at first, so if this sender is sending now, its messages stop.
        </CatchText>
        <CatchSection title="Which event">
          <CatchField onChanged={(value) => controller.setScope("organizerId", value)} recipe="input" title="Organizer ID" value={controller.scope.organizerId} />
          <CatchField onChanged={(value) => controller.setScope("eventId", value)} recipe="input" title="Event ID" value={controller.scope.eventId} />
          <Select onChanged={(value) => controller.setScope("routeId", value)} options={routeOptions} title="Sent by" value={controller.scope.routeId} />
          <CatchField onChanged={(value) => controller.setScope("senderId", value)} recipe="input" title="Sender ID" value={controller.scope.senderId} />
          <Select onChanged={(value) => controller.setScope("purpose", value)} options={purposeOptions} title="What the messages are for" value={controller.scope.purpose} />
          <CatchButton label={controller.isReviewing ? "Checking" : "Check this event"} onPressed={controller.isReviewing ? null : () => void controller.review()} />
        </CatchSection>
        {review ? (
          <CatchSection title="What is set up">
            <Fact
              title="Event messages"
              value={!review.runtime.appliesToPurpose ? "Not needed for this kind of message" : !review.runtime.selected ? `${runtimeNames[review.runtime.status]}, but not sent this way` : runtimeNames[review.runtime.status]}
            />
            <Fact title="Sender" value={review.sender ? `${review.sender.displayName} · ${senderNames[review.sender.availability]}` : "No sender with this ID"} />
            <Fact
              title="Limits now"
              value={review.budgets.kind === "reviewed" ? `Whole event: ${budgetLabel(review.budgets.event)} · This sender today: ${budgetLabel(review.budgets.senderDay)}` : "No sender to limit"}
            />
            <Fact title="Decided so far" value={decision ? decisionNames[decision.decisionStatus] : "Nothing yet"} />
          </CatchSection>
        ) : null}
        {review ? (
          <CatchSection title="Decide">
            <Select onChanged={controller.setDecisionKind} options={decisionOptions} title="Decision" value={controller.decisionKind} />
            {controller.decisionKind === "approve" && currency ? (
              <>
                <CatchMoneyField amount={controller.eventLimit} currency={fieldCurrency(currency)} label="Most for the whole event" onChanged={controller.setEventLimit} />
                <CatchMoneyField amount={controller.senderDayLimit} currency={fieldCurrency(currency)} label="Most from this sender, for all its events, on the day you put this in place" onChanged={controller.setSenderDayLimit} />
                <CatchMomentField label="Approval ends" onChanged={controller.setValidUntil} value={controller.validUntil} />
              </>
            ) : null}
            <CatchField maxLines={3} onChanged={controller.setDecisionNote} recipe="input" title="Note" value={controller.decisionNote} />
            {controller.decisionDisabledReason ? <Warning>{controller.decisionDisabledReason}</Warning> : null}
            <CatchButton
              label={controller.isDeciding ? "Saving" : "Save the decision"}
              onPressed={controller.decisionDisabledReason || controller.isDeciding ? null : () => void controller.decide()}
            />
          </CatchSection>
        ) : null}
        {decision?.decisionStatus === "approved" ? (
          <CatchSection title="Put the limits in place, switched off">
            <CatchField maxLines={2} onChanged={controller.setStagingNote} recipe="input" title="Note" value={controller.stagingNote} />
            {controller.stageDisabledReason ? <Warning>{controller.stageDisabledReason}</Warning> : null}
            <CatchButton
              label={controller.isStaging ? "Saving" : "Put them in place"}
              onPressed={controller.stageDisabledReason || controller.isStaging ? null : () => void controller.stage()}
            />
          </CatchSection>
        ) : null}
        {controller.stagedResult ? (
          <CatchText as="p" tone="success" variant="body-meta">
            The limits are in place, switched off. This sender sends nothing until an engineer switches them on.
          </CatchText>
        ) : null}
      </CatchStack>
    </>
  );
}

type SetupReview = NonNullable<MessagingBudgetController["reviewResult"]>["review"];
type Decision = NonNullable<NonNullable<MessagingBudgetController["reviewResult"]>["decision"]>;
type Budget = Extract<SetupReview["budgets"], {kind: "reviewed"}>["event"];

const runtimeNames: Record<SetupReview["runtime"]["status"], string> = {
  configured: "On",
  unconfigured: "Not set up",
  paused: "Paused",
  sourceChanged: "The event changed since they were set up",
  expired: "Ran out",
  eventClosed: "The event is over",
};
const senderNames: Record<NonNullable<SetupReview["sender"]>["availability"], string> = {
  eligible: "ready to send",
  setupRequired: "not set up yet",
  approvalExpired: "its approval ran out",
  templateUnavailable: "the message wording isn't approved",
};
const decisionNames: Record<Decision["decisionStatus"], string> = {
  approved: "Approved", held: "Waiting to know more", rejected: "Turned down",
};
const budgetIssues: Record<NonNullable<Extract<Budget, {kind: "recorded"}>["issue"]>, string> = {
  paused: "paused", expired: "ran out of time", currencyChanged: "in another currency",
  agentChanged: "set for an older version", exhausted: "used up",
};

function budgetLabel(budget: Budget): string {
  if (budget.kind === "unavailable") return budget.reason === "missing" ? "none" : "can't be read";
  return budget.issue ? budgetIssues[budget.issue] : "in place";
}
