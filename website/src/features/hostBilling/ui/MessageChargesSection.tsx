import {
  CatchBarIndicator,
  CatchButton,
  CatchEmptyState,
  CatchField,
  CatchIndexRow,
  CatchLoadingIndicator,
  CatchMetricTile,
  CatchPageTabBar,
  CatchSection,
  CatchStack,
  CatchText,
} from "@catch/web-ui";
import {interpolateContent as fill} from "@content/interpolate";
import {hostBillingCopy} from "../../../content/hostBilling";
import {dayLabel, rupees} from "../model/hostBillingModel";
import {
  chargeBars,
  chargePeriods,
  messageRate,
  messagesAloneMinimumMinor,
  type ChargePeriod,
  type MessageCharges,
} from "../model/messageChargesModel";
import type {MessageChargesController} from "../controllers/useMessageCharges";

const copy = hostBillingCopy.messages;
const number = (value: number): string => value.toLocaleString("en-IN");
const messageCount = (count: number): string =>
  count === 1 ? copy.countOne : fill(copy.count, {count: number(count)});

/**
 * What WhatsApp messages from the platform's number cost over this cycle,
 * the last one or any dates: the total, when they were sent, and the same
 * total by kind and by event. Charged at cost on every plan and in the trial.
 */
export function MessageChargesSection(props: MessageChargesController) {
  const {period, dates, state, charges} = props;
  return (
    <CatchSection dividers="none" title={copy.title}>
      <CatchStack gap={16}>
        <CatchPageTabBar label={copy.periodLabel} onChanged={(value) => props.selectPeriod(value as ChargePeriod)}
          options={chargePeriods.map((value) => ({value, label: copy.periods[value]}))} selected={period} size="sm" />
        {period === "dates" ? <CatchStack gap={8}>
          <CatchField keyboardType="date" onChanged={(from) => props.setDates({...dates, from})} recipe="input"
            title={copy.from} value={dates.from} />
          <CatchField keyboardType="date" onChanged={(to) => props.setDates({...dates, to})} recipe="input"
            title={copy.to} value={dates.to} />
        </CatchStack> : null}
        {state === "invalidDates" ? <CatchText as="p" role="alert" tone="danger" variant="body-small">
          {copy.datesInvalid}</CatchText> : null}
        {state === "loading" ? <CatchStack align="center" gap={8} role="status">
          <CatchLoadingIndicator />
          <CatchText tone="secondary" variant="body-small">{copy.loading}</CatchText>
        </CatchStack> : null}
        {state === "failed" ? <CatchEmptyState message={copy.failed} variant="inline"
          actions={<CatchButton label={hostBillingCopy.retry} onPressed={props.retry} size="md" variant="secondary" />} /> : null}
        {state === "ready" && charges ? charges.count > 0 ? <Charges charges={charges} /> :
          <CatchEmptyState message={period === "last" && charges.fromMillis === null ? copy.noBill : copy.empty}
            variant="inline" /> : null}
        <CatchText as="p" tone="secondary" variant="body-small">
          {fill(copy.note, {minimum: rupees(messagesAloneMinimumMinor)})}
        </CatchText>
      </CatchStack>
    </CatchSection>
  );
}

function Charges({charges}: {charges: MessageCharges}) {
  const {fromMillis, toMillis, billing, otherEvents} = charges;
  return (
    <>
      <CatchMetricTile layout="inline" value={rupees(charges.amountMinor)}
        label={charges.count === 1 ? copy.deliveredOne : fill(copy.delivered, {count: number(charges.count)})}
        note={[fromMillis !== null && toMillis !== null ?
          fill(copy.range, {from: dayLabel(fromMillis), to: dayLabel(toMillis - 1)}) : null,
        billing ? copy.billing[billing] : null].filter(Boolean).join(" · ")} />
      <CatchBarIndicator bars={chargeBars(charges)} label={copy.chart} recipe="chart" />
      <CatchSection container="tile" dividers="between">
        {charges.byKind.map((row) => <CatchIndexRow density="regular" key={row.category}
          meta={[row.chargedCount > 0 ? row.rateMicros === null ?
            fill(copy.rates, {count: number(row.chargedCount)}) :
            fill(copy.rate, {count: number(row.chargedCount), rate: messageRate(row.rateMicros)}) : null,
          row.count > row.chargedCount ? fill(copy.notCharged, {count: number(row.count - row.chargedCount)}) : null]
            .filter(Boolean).join(" · ")}
          subtitle={copy.kinds[row.category].body} title={copy.kinds[row.category].title}
          value={rupees(row.amountMinor)} wrap />)}
      </CatchSection>
      <CatchSection container="tile" dividers="between" kicker={copy.byEvent}>
        {charges.byEvent.map((row) => <CatchIndexRow density="regular" key={row.eventId ?? ""}
          subtitle={messageCount(row.count)} value={rupees(row.amountMinor)} wrap
          title={row.eventId === null ? copy.noEvent : row.name ?? copy.unnamedEvent} />)}
        {otherEvents ? <CatchIndexRow density="regular" subtitle={messageCount(otherEvents.count)}
          title={copy.otherEvents} value={rupees(otherEvents.amountMinor)} wrap /> : null}
      </CatchSection>
    </>
  );
}
