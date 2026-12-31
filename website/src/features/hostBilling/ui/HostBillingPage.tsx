import {
  CatchButton,
  CatchEmptyState,
  CatchFlowLayout,
  CatchGroundCard,
  CatchIndexRow,
  CatchLoadingIndicator,
  CatchMetricTile,
  CatchNotice,
  CatchPageTabBar,
  CatchRoot,
  CatchSection,
  CatchStack,
  CatchSurface,
  CatchText,
} from "@catch/web-ui";
import {interpolateContent as fill} from "@content/interpolate";
import {hostBillingCopy as copy} from "../../../content/hostBilling";
import {hostHomeCopy} from "../../../content/hostHome";
import {publicSiteCopy} from "../../../content/site";
import {PublicSiteFooter, PublicSiteHeader, WebsitePageMain} from "../../../shared/site";
import {SignInButton} from "../../account/ui/SignInSheet";
import {
  billPeriod,
  dayLabel,
  gstLine,
  isOverdue,
  percent,
  planActions,
  rupees,
  trialText,
  type Bill,
  type PlanView,
  type TrialStatus,
} from "../model/hostBillingModel";
import {useHostBillingController, type HostBillingController} from "../controllers/useHostBillingController";
import {MessageChargesSection} from "./MessageChargesSection";


export function HostBillingPage() {
  return <HostBillingView {...useHostBillingController()} />;
}

/**
 * /host/billing/ on the LiveBilling board: the organizer owner's billing on
 * the web, the only place Catch's prices, paying bills and choosing the
 * tools-only plan appear (the native Host app shows status only). It is the
 * kit's flow: signed out, its head asks for the owner's sign-in; signed in,
 * a wide frame names the organizer and sets the trial, the plan, the bills
 * and the message charges side by side. The page is private and out of search.
 */
export function HostBillingView(props: HostBillingController) {
  const {phase} = props;
  const signedOut = phase === "signedOut";
  const organizerName = props.organizers.find((item) => item.organizerId === props.organizerId)?.organizerName;
  return (
    <CatchRoot theme="day">
      <PublicSiteHeader breadcrumbs={{links: [publicSiteCopy.forHosts, hostHomeCopy.crumb], current: copy.title}} variant="host" />
      <WebsitePageMain id="host-billing">
        <CatchFlowLayout
          banner={phase === "ready" ? <OverdueBills {...props} /> : undefined}
          kicker={signedOut ? copy.title : organizerName ? fill(copy.kicker, {name: organizerName}) : undefined}
          lead={signedOut ? copy.signedOut.message : copy.subtitle}
          navigation={props.organizers.length > 1 && props.organizerId ? <CatchPageTabBar
            label={copy.organizer} onChanged={props.selectOrganizer} selected={props.organizerId} size="sm"
            options={props.organizers.map((item) => ({value: item.organizerId, label: item.organizerName}))} /> : undefined}
          title={signedOut ? copy.signedOut.title : copy.title}
          wide={phase === "ready"}
        >
          {phase === "loading" ? <CatchStack align="center" gap={8} role="status">
            <CatchLoadingIndicator />
            <CatchText tone="secondary" variant="body-small">{copy.loading}</CatchText>
          </CatchStack> : null}
          {signedOut ? <CatchGroundCard ground="white" outlined>
            <CatchStack align="start"><SignInButton label={copy.signedOut.action} size="md" variant="primary" /></CatchStack>
          </CatchGroundCard> : null}
          {phase === "noOrganizers" ? <CatchEmptyState message={copy.noOrganizers.message}
            title={copy.noOrganizers.title} /> : null}
          {phase === "notOwner" ? <CatchEmptyState message={copy.notOwner} /> : null}
          {phase === "failed" ? <CatchEmptyState
            actions={<CatchButton label={copy.retry} onPressed={props.refresh} size="md" variant="secondary" />}
            message={copy.failed} /> : null}
          {phase === "ready" ? <BillingSections {...props} /> : null}
        </CatchFlowLayout>
      </WebsitePageMain>
      <PublicSiteFooter variant="host" />
    </CatchRoot>
  );
}

/** What the organizer pays for, beside what it owes: the wide frame's two columns, one under the other on a phone. */
function BillingSections(props: HostBillingController) {
  return (
    <>
      <CatchStack gap={28}>
        {props.trial ? <TrialSection trial={props.trial} /> : null}
        {props.planView ? <PlanSection {...props} view={props.planView} /> : null}
      </CatchStack>
      <CatchStack gap={28}>
        <BillsSection {...props} />
        <MessageChargesSection {...props.messages} />
      </CatchStack>
    </>
  );
}

/** Late bills lead the page, each with its own pay button; the list below keeps them too. */
function OverdueBills({bills, nowMillis, openPayment}: HostBillingController) {
  const overdue = bills.filter((bill) => isOverdue(bill, nowMillis));
  if (!overdue.length) return null;
  return <CatchStack gap={12}>
    {overdue.map((bill) => {
      const {paymentUrl} = bill;
      const amount = rupees(bill.totalMinor);
      return <CatchNotice key={bill.billId} recipe="inline" tone="danger" title={billStatus(bill, nowMillis).text}
        body={fill(bill.invoiceNumber ? copy.bills.overdueInvoice : copy.bills.overdueBill,
          {number: bill.invoiceNumber ?? "", period: billPeriod(bill), amount})}
        footer={paymentUrl ? <CatchStack align="start">
          <CatchButton label={fill(copy.bills.pay, {amount})} onPressed={() => openPayment(paymentUrl)} size="md" />
        </CatchStack> : undefined} />;
    })}
  </CatchStack>;
}

function TrialSection({trial}: {trial: TrialStatus}) {
  if (trial.state === "active" && trial.daysLeft !== null && trial.endsAtMillis !== null) {
    return (
      <CatchSection title={copy.trial.title}>
        <CatchSurface block="tile"><CatchStack gap={8}>
          <CatchMetricTile layout="inline"
            value={trial.daysLeft === 1 ? copy.trial.oneDay : fill(copy.trial.days, {count: String(trial.daysLeft)})}
            label={fill(copy.trial.left, {date: dayLabel(trial.endsAtMillis)})} />
          <CatchText as="p" variant="body">{copy.trial.free}</CatchText>
        </CatchStack></CatchSurface>
      </CatchSection>
    );
  }
  return (
    <CatchSection container="tile" dividers="between" title={copy.trial.title}>
      <CatchIndexRow density="regular" title={trialText(trial)} wrap />
    </CatchSection>
  );
}

function PlanSection(props: HostBillingController & {view: PlanView}) {
  const {view, nowMillis, acting} = props;
  const prices = view.prices;
  const actions = planActions(view, nowMillis);
  const plan = view.plan;
  const toolsOnlyActive = plan.plan === "toolsOnly" && plan.status === "active" &&
    (plan.endsAtMillis === null || plan.endsAtMillis > nowMillis);
  const cycleDays = String(prices?.cycleDays ?? 30);
  const ticketingBody = !prices ? "" : prices.commissionCapMinor === null ?
    fill(copy.plan.ticketingBodyUncapped, {rate: percent(prices.commissionRateBasisPoints), cycleDays}) :
    fill(copy.plan.ticketingBody, {rate: percent(prices.commissionRateBasisPoints),
      cap: rupees(prices.commissionCapMinor), cycleDays});
  const toolsBody = !prices ? "" : fill(copy.plan.toolsOnlyBody, {fee: rupees(prices.toolsOnlyFeeMinor), cycleDays});
  const toolsStatus = plan.plan !== "toolsOnly" ? undefined :
    plan.status === "pendingPayment" ? copy.plan.pending :
      plan.endsAtMillis !== null && toolsOnlyActive ? fill(copy.plan.until, {date: dayLabel(plan.endsAtMillis)}) :
        plan.startsAtMillis !== null && plan.startsAtMillis > nowMillis ?
          fill(copy.plan.from, {date: dayLabel(plan.startsAtMillis)}) :
          toolsOnlyActive ? copy.plan.current : undefined;
  const fee = prices ? rupees(view.amountDueMinor ?? prices.toolsOnlyFeeMinor) : "";
  return (
    <CatchSection container="tile" dividers="between" title={copy.plan.title}
      footer={<CatchStack align="start" gap={12}>
        {prices ? <CatchText as="p" tone="secondary" variant="body-small">
          {copy.plan[gstLine(prices)]}
        </CatchText> : null}
        {actions.canBuy ? <>
          <CatchText as="p" tone="secondary" variant="body-small">{fill(copy.plan.buyBody, {amount: fee})}</CatchText>
          <CatchButton label={copy.plan.buy} onPressed={acting ? undefined : props.buyToolsOnly} size="md" variant="secondary" />
        </> : null}
        {actions.canPay && view.paymentUrl ? <CatchButton label={fill(copy.plan.pay, {amount: fee})}
          onPressed={() => props.openPayment(view.paymentUrl!)} size="md" variant="primary" /> : null}
        {actions.canCancel ? <CatchButton label={plan.status === "pendingPayment" ? copy.plan.cancelPending : copy.plan.cancel}
          onPressed={acting ? undefined : props.cancelToolsOnly} size="md" variant="secondary" /> : null}
        {acting ? <CatchText as="p" role="status" tone="secondary" variant="body-small">{copy.plan.working}</CatchText> : null}
        {props.actionError ? <CatchText as="p" role="alert" tone="danger" variant="body-small">
          {props.actionError === "changed" ? copy.plan.changed : copy.plan.actionFailed}
        </CatchText> : null}
      </CatchStack>}>
      <CatchIndexRow density="regular" title={copy.plan.ticketing} subtitle={ticketingBody}
        status={!toolsOnlyActive && plan.status !== "pendingPayment" ? copy.plan.current : undefined}
        statusTone="secondary" wrap />
      <CatchIndexRow density="regular" title={copy.plan.toolsOnly} subtitle={toolsBody}
        status={toolsStatus} statusTone={plan.status === "pendingPayment" ? "warning" : "secondary"} wrap />
    </CatchSection>
  );
}

export function billStatus(bill: Bill, nowMillis: number): {text: string; tone: "secondary" | "warning" | "danger" | "success"} {
  if (bill.status === "sent") {
    if (bill.dueAtMillis === null) return {text: copy.bills.dueNoDate, tone: "warning"};
    return isOverdue(bill, nowMillis) ?
      {text: fill(copy.bills.overdue, {date: dayLabel(bill.dueAtMillis)}), tone: "danger"} :
      {text: fill(copy.bills.due, {date: dayLabel(bill.dueAtMillis)}), tone: "warning"};
  }
  if (bill.status === "paid") {
    return {text: bill.paidAtMillis === null ? copy.bills.paidNoDate :
      fill(copy.bills.paid, {date: dayLabel(bill.paidAtMillis)}), tone: "success"};
  }
  return {text: bill.status === "free" ? copy.bills.free : copy.bills.writtenOff, tone: "secondary"};
}

function BillsSection(props: HostBillingController) {
  const {bills, nowMillis} = props;
  return (
    <CatchSection container="tile" count={bills.length} dividers="between" title={copy.bills.title}
      empty={<CatchEmptyState message={copy.bills.empty} variant="inline" />}>
      {bills.map((bill) => {
        const status = billStatus(bill, nowMillis);
        const details = [
          fill(copy.bills.sales, {sales: rupees(bill.salesMinor)}),
          bill.toolsOnly ? copy.bills.toolsOnly : bill.capped ? copy.bills.capped : null,
          bill.refundCreditMinor ? fill(copy.bills.refundCredit, {credit: rupees(bill.refundCreditMinor)}) : null,
          bill.refundCreditCarriedMinor ?
            fill(copy.bills.refundCreditCarried, {credit: rupees(bill.refundCreditCarriedMinor)}) : null,
          bill.invoiceNumber ? fill(copy.bills.invoice, {number: bill.invoiceNumber}) : null,
          bill.gstMinor > 0 ? fill(copy.bills.gst, {gst: rupees(bill.gstMinor)}) : null,
          bill.messagesMinor ? fill(copy.bills.messages, {amount: rupees(bill.messagesMinor)}) : null,
        ].filter(Boolean).join(" · ");
        return (
          <CatchIndexRow
            action={bill.paymentUrl ? {label: fill(copy.bills.pay, {amount: rupees(bill.totalMinor)}),
              onPressed: () => props.openPayment(bill.paymentUrl!), variant: "primary"} : undefined}
            density="regular"
            key={bill.billId}
            meta={bill.paymentUrl ? <CatchText tone={status.tone} variant="body-small">{status.text}</CatchText> : undefined}
            status={bill.paymentUrl ? undefined : status.text}
            statusTone={status.tone}
            subtitle={details}
            title={bill.status === "free" || bill.paymentUrl ? billPeriod(bill) :
              `${billPeriod(bill)} · ${rupees(bill.totalMinor)}`}
            wrap
          />
        );
      })}
    </CatchSection>
  );
}
