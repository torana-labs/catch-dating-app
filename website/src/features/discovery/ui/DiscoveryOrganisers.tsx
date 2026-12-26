import {CatchBandHeader, CatchButton, CatchFeatureTile, CatchOrganizerCard, CatchStack, CatchSurface} from "@catch/web-ui";
import {discoveryPagesCopy as copy} from "@content/discovery/discoveryPages";
import {interpolateContent as fill} from "@content/interpolate";
import {useId} from "react";
import type {DiscoveryOrganizerCardView} from "../model/discoveryCards";

/** The mint card after the organisers (the kit's claim card): a way in for an organiser who is not listed yet. */
export interface DiscoveryOrganisersClaim {
  title: string;
  body: string;
  action: {label: string; href: string};
}

export interface DiscoveryOrganisersProps {
  kicker: string;
  title: string;
  lead?: string;
  cards: readonly DiscoveryOrganizerCardView[];
  claim?: DiscoveryOrganisersClaim;
  /** A secondary button under the cards, such as "See all organisers". */
  action?: {label: string; href: string};
}

/**
 * "Who runs them" on Explore and the city-by-format pages (the kit's
 * KitCards org band on the tint panel): each organiser as the kit's Follow
 * card (monogram, name, what they run, their next plan and Follow), then,
 * where the page has one, the mint card for an organiser who is not listed.
 * Follow opens the organiser's page, where following happens (phone sign-in
 * and the WhatsApp tick); an organiser without a page has no button. An
 * organiser who has not claimed their listing, with a page or joining
 * without one, carries the unclaimed label in words at the card's foot and
 * a link to report or remove it; a claimed one carries neither. It
 * arranges library parts (D18).
 */
export function DiscoveryOrganisers({kicker, title, lead, cards, claim, action}: DiscoveryOrganisersProps) {
  const titleId = `${useId()}-organisers`;
  return (
    <CatchSurface aria-labelledby={titleId} as="section" block="band" color="tile">
      <CatchStack gap={24}>
        <CatchBandHeader ground="paper" kicker={kicker} kickerAccent="mint" lead={lead} size="section" title={title} titleId={titleId} />
        <CatchStack as="ul" columns={4}>
          {cards.map((card) => (
            <CatchOrganizerCard
              action={card.href || card.listing ? (
                <CatchStack gap={4}>
                  {card.href ? (
                    <CatchButton fullWidth href={card.href} label={copy.follow} semanticsLabel={fill(copy.followLabel, {name: card.name})} size="sm"
                      variant="secondary" />
                  ) : null}
                  {card.listing ? (
                    <CatchButton fullWidth href={card.listing.report.href} label={card.listing.report.label}
                      semanticsLabel={card.listing.report.semanticsLabel} size="sm" variant="quiet" />
                  ) : null}
                </CatchStack>
              ) : undefined}
              footnote={card.listing?.label}
              ground="white"
              href={card.href}
              initials={card.initials}
              key={card.key}
              logoUrl={card.logoUrl}
              monogramGround={card.monogramGround}
              name={card.name}
              next={card.next}
              subtitle={card.subtitle}
            />
          ))}
          {claim ? <CatchFeatureTile body={claim.body} ground="mint" link={claim.action} title={claim.title} /> : null}
        </CatchStack>
        {action ? (
          <CatchStack direction="row" gap={12}>
            <CatchButton href={action.href} label={action.label} variant="secondary" />
          </CatchStack>
        ) : null}
      </CatchStack>
    </CatchSurface>
  );
}
