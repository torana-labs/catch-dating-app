import {brand} from "@catch/brand";
import {
  CatchBarIndicator,
  CatchButton,
  CatchEmptyState,
  CatchStack,
  CatchIndexRow,
  CatchMetaRow,
  CatchSection,
  CatchText,
} from "@catch/web-ui";
import {
  billingPlanLabel,
  billPeriodName,
  billReviewLabel,
  billState,
  moneyNowMillis,
  monthLabel,
  billAmount,
  trialLabel,
} from "../model/moneyLabels";
import {
  organizerSalesMinor,
  useOrganizerBillsController,
  type OrganizerBillsController,
} from "../controllers/useOrganizerBillsController";

function amountRow(title: string, amount: string, subtitle?: string) {
  return (
    <CatchIndexRow
      key={title}
      subtitle={subtitle}
      title={title}
      titleVariant="body-small"
      trailing={<CatchText as="span" variant="label-action">{amount}</CatchText>}
    />
  );
}

/**
 * What one organizer's money looks like to Catch: all-time sales and earnings, ticket sales each
 * month, its bills newest first, and its latest month as the organizer lived it. Bills open in Money.
 */
export function OrganizerBillsWorkspace({
  controller,
  nowMillis,
  onOpenBill,
}: {
  controller: OrganizerBillsController;
  nowMillis: number;
  onOpenBill: (billId: string) => void;
}) {
  if (controller.loadState === "loading") {
    return <CatchText as="p" tone="secondary" variant="body-small">Loading bills</CatchText>;
  }
  if (controller.loadState === "error") {
    return <CatchEmptyState title="Bills could not be loaded" message={controller.loadError ?? undefined}
      actions={<CatchButton label="Try again" variant="secondary" size="sm" onPressed={controller.retry} />} />;
  }
  const trial = trialLabel(controller.trial);
  const plan = billingPlanLabel(controller.billingPlan, nowMillis);
  const review = billReviewLabel(controller.billReview);
  const reviewEntries = review ? [{label: "Sending bills", value: review.text, tone: review.tone}] : [];
  const trialRow = (
    <CatchMetaRow entries={[...(trial ? [{label: "Free trial", value: trial}] : []), {label: "Plan", value: plan},
      ...reviewEntries]} />
  );
  const held = Boolean(controller.billReview?.hold);
  const holdControl = controller.billReview?.canHold ? (
    <CatchStack gap={12}>
      <CatchButton
        label={held ? "Release the hold on sending" : "Hold bills from sending automatically"}
        onPressed={controller.isActing ? null : () => void controller.setHold(held ? "releaseOrganizerHold" : "holdOrganizer", null)}
        size="sm"
        variant="secondary"
      />
      {controller.actionError ? <CatchText as="p" tone="danger" variant="body-meta">{controller.actionError}</CatchText> : null}
    </CatchStack>
  ) : null;
  if (controller.bills.length === 0) {
    return (
      <CatchStack gap={32}>
        {trialRow}
        {holdControl}
        <CatchSection dividers="none" empty="No bills yet." title="Bills" />
      </CatchStack>
    );
  }
  const {bills, latest, summary} = controller;
  const oldestFirst = [...bills].reverse().slice(-12);
  return (
    <CatchStack gap={32}>
      <CatchMetaRow entries={[
        {label: "Ticket sales, all time", value: `${billAmount(summary.salesMinor)} · ${summary.paymentCount.toLocaleString("en-IN")} tickets`},
        {label: `${brand.name} earned, all time`, value: billAmount(summary.earnedMinor)},
        ...(trial ? [{label: "Free trial", value: trial}] : []),
        {label: "Plan", value: plan},
        ...reviewEntries,
      ]} />
      {holdControl}
      {oldestFirst.length > 1 ? (
        <CatchSection dividers="none" title="Ticket sales each month">
          <CatchBarIndicator
            bars={oldestFirst.map((bill) => ({
              label: monthLabel(bill.month).slice(0, 3),
              value: Math.round(organizerSalesMinor(bill) / 100),
            }))}
            label="Ticket sales each month, in billAmount"
            recipe="chart"
          />
        </CatchSection>
      ) : null}
      <CatchSection count={bills.length} title="Bills">
        {bills.map((bill) => {
          const state = billState(bill, nowMillis, held);
          return (
            <CatchIndexRow
              key={bill.billId}
              onTap={() => onOpenBill(bill.billId)}
              subtitle={`${billAmount(organizerSalesMinor(bill))} in ticket sales${bill.commission.capped ? " · capped" : ""}` +
                (bill.refundCredit?.appliedMinor ? ` · ${billAmount(bill.refundCredit.appliedMinor)} refund credit` : "") +
                (bill.messages ? ` · ${billAmount(bill.messages.amountMinor)} for messages` : "")}
              title={`${billPeriodName(bill)}: ${bill.status === "free" ? "free" : billAmount(bill.totalMinor)}`}
              titleVariant="body-small"
              trailing={(
                <CatchText as="span" tone={state.tone ?? "primary"} variant="label-action">
                  {state.text}
                </CatchText>
              )}
            />
          );
        })}
      </CatchSection>
      {latest ? (
        <CatchSection title={`${monthLabel(latest.month)}, for them`}>
          {amountRow("Ticket sales", billAmount(latest.salesMinor),
            latest.refundedMinor > 0 ? `After ${billAmount(latest.refundedMinor)} refunded` : undefined)}
          {amountRow("Payment fees", billAmount(-latest.providerFeeMinor), "Taken by their payment provider")}
          {amountRow(`${brand.name} bill`, billAmount(-latest.billMinor), latest.writtenOff ? "Written off" : undefined)}
          {amountRow("They kept", billAmount(latest.keptMinor))}
        </CatchSection>
      ) : null}
    </CatchStack>
  );
}

/** The Money tab's bills, read live; the shell shows them only to those who can open Money. */
export function OrganizerBillsRouteWorkspace({
  onOpenBill,
  organizerId,
}: {
  onOpenBill: (billId: string) => void;
  organizerId: string;
}) {
  const controller = useOrganizerBillsController(organizerId);
  return <OrganizerBillsWorkspace controller={controller} nowMillis={moneyNowMillis()} onOpenBill={onOpenBill} />;
}
