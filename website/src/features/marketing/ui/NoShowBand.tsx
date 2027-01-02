import {CatchCtaSection, CatchForm, CatchGroundCard, CatchMoneyField, CatchNumberField, CatchStack, CatchText} from "@catch/web-ui";
import {hostLandingCopy} from "@content/hostLanding";
import {interpolateContent as fill} from "@content/interpolate";
import {wholeMarketCurrency} from "@content/markets/money";
import {formatNoShowCount as count, formatNoShowMoney as money} from "../model/noShowCalculatorModel";
import {useNoShowCalculator} from "../controllers/useNoShowCalculator";

const copy = hostLandingCopy.noShow;

/**
 * The no-show tool in four fields, on the host page before the price (the
 * PlaybookHosts board's free tool): what empty places come to in a year at the
 * host's own numbers, worked out by the calculator page's own sums, with a
 * way to the whole calculator. A free event has no ticket to lose, so it
 * counts the places instead. It sends nothing and asks for no number.
 */
export function NoShowBand({id}: {id: string}) {
  const {inputs, figures, ...set} = useNoShowCalculator();
  const answer = figures.free ?
    {label: copy.free, value: count(figures.emptyPerYear), note: copy.freeNote} :
    {label: copy.cost, value: money(figures.costPerYear), note: fill(copy.costNote, {count: count(figures.emptyPerMonth)})};
  return (
    <CatchCtaSection
      actions={[{label: copy.full, href: copy.fullHref, variant: "secondary"}]}
      form={(
        <CatchGroundCard ground="paper" padding="spacious">
          <CatchForm aria-label={copy.title} noValidate onSubmit={(event) => event.preventDefault()}>
            <CatchStack gap={20}>
              <CatchStack direction="row" equal gap={12}>
                <CatchNumberField label={copy.fields.events} onChanged={set.setEvents} value={inputs.events} />
                <CatchNumberField label={copy.fields.places} onChanged={set.setPlaces} value={inputs.places} />
              </CatchStack>
              <CatchStack direction="row" equal gap={12}>
                <CatchNumberField label={copy.fields.rate} onChanged={set.typeRate} value={inputs.rate} />
                <CatchMoneyField amount={inputs.price} currency={wholeMarketCurrency} label={copy.fields.price} onChanged={set.setPrice} />
              </CatchStack>
              <CatchGroundCard ground="coral">
                <CatchStack aria-live="polite" gap={2} role="status">
                  <CatchText variant="label-action">{answer.label}</CatchText>
                  <CatchText numeric variant="display-section">{answer.value}</CatchText>
                  <CatchText variant="body-small">{answer.note}</CatchText>
                </CatchStack>
              </CatchGroundCard>
              <CatchText tone="secondary" variant="body-meta">{copy.startingNote}</CatchText>
            </CatchStack>
          </CatchForm>
        </CatchGroundCard>
      )}
      id={id}
      kicker={copy.kicker}
      kickerAccent="coral"
      lead={copy.lead}
      title={copy.title}
    />
  );
}
