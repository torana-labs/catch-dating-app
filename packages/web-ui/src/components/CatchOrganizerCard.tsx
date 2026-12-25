"use client";

import {useState, type ReactNode} from "react";
import {CatchAvatar} from "./CatchAvatar";
import {CatchButton} from "./CatchButton";
import type {CatchFormat} from "./catchCoreVocabulary";
import {CatchLegacyText} from "./CatchLegacyText";
import {CatchGroundProvider} from "./CatchGroundProvider";
import {CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";
import type {Ground, SharedGround} from "./palette";
import styles from "./CatchOrganizerCard.module.css";

/** The system OrganiserCard: a tile with the logo square, name, a line about them and follow. */
export interface CatchOrganizerCardSystemProps {
  monogramGround?: undefined;
  name: string;
  /** Two letters for the logo square when there is no logo. */
  initials?: string;
  logoUrl?: string;
  /** The logo square's format colour; games by default. */
  color?: CatchFormat;
  meta?: ReactNode;
  following?: boolean;
  onFollow?: () => void;
  followLabel?: string;
  followingLabel?: string;
  href?: string;
}

/** The Website v2 paper card: monogram, name and subtitle, the next plan and a foot. */
export interface CatchOrganizerCardLegacyProps {
  name: string;
  /** What they run, such as "Sunday social runs". */
  subtitle: string;
  /** The monogram ground, usually the accent of the organiser's main format. */
  monogramGround: SharedGround;
  /** Defaults to the name's initials. */
  initials?: string;
  /** The logo picture, in place of the monogram. */
  logoUrl?: string;
  /** The organiser's page; the name links to it when given. */
  href?: string;
  /** The next plan, such as "Next: Fri 6:30 AM · Salt Air Social Run". */
  next: string;
  /** The quiet line at the foot, such as "212 followers" or "Joining at launch". */
  footnote?: string;
  /** The foot's action, such as a Follow button or a claim link. */
  action?: ReactNode;
  /**
   * paper (the default): the Website v2 card on a white band. white: the
   * playbook kit's Follow card (KitCards org) for a tint band: a white raised
   * card, the next plan on a paper inset and the action across the foot.
   */
  ground?: "paper" | "white";
}

export type CatchOrganizerCardProps = CatchOrganizerCardSystemProps | CatchOrganizerCardLegacyProps;

/**
 * A Website v2 organiser card on paper: monogram, name and what they run,
 * the next plan, then a footnote across from an action. On the white ground
 * it is the playbook kit's Follow card.
 */
export function CatchOrganizerCard(props: CatchOrganizerCardProps) {
  return props.monogramGround === undefined ? <SystemOrganizerCard {...props} /> : <PaperOrganizerCard {...props} />;
}

/** The organizer's logo, or their initials when there is none or it fails to load. */
function Logo({logoUrl, initials}: {logoUrl?: string | null; initials: ReactNode}) {
  const [failedUrl, setFailedUrl] = useState<string | null>(null);
  return logoUrl && failedUrl !== logoUrl ? <img alt="" onError={() => setFailedUrl(logoUrl)} src={logoUrl} /> : initials;
}

function SystemOrganizerCard({name, initials, logoUrl, color = "games", meta, following, onFollow, followLabel = "Follow", followingLabel = "Following", href}: CatchOrganizerCardSystemProps) {
  const identity = (
    <>
      <span className={styles.logo} data-format={color}><Logo initials={initials} logoUrl={logoUrl} /></span>
      <span className={styles.text}>
        <CatchText maxLines={2} variant="title-row">{name}</CatchText>
        {meta ? <CatchText maxLines={2} tone="secondary" variant="body-small">{meta}</CatchText> : null}
      </span>
    </>
  );
  return (
    <CatchSurface className={styles.system}>
      {href ? <a className={styles.main} href={href}>{identity}</a> : <span className={styles.main}>{identity}</span>}
      {onFollow ? (
        <CatchButton label={following ? followingLabel : followLabel} onPressed={onFollow} size="sm" variant={following ? "secondary" : "primary"} />
      ) : null}
    </CatchSurface>
  );
}

function PaperOrganizerCard({action, footnote, ground = "paper", href, initials, logoUrl, monogramGround, name, next, subtitle}: CatchOrganizerCardLegacyProps) {
  const title = <CatchLegacyText as="span" color="inherit" maxLines={2} variant="titleS">{name}</CatchLegacyText>;
  return (
    <article className={styles.card} data-catch-theme="light" data-ground={ground}>
      <div className={styles.identity}>
        {logoUrl ? <CatchAvatar imageUrl={logoUrl} initials={initials} name={name} size={52} variant="square" /> :
          <CatchAvatar ground={monogramGround} initials={initials} name={name} recipe="monogram" size={52} />}
        <div className={styles.names}>
          <CatchLegacyText as="h3" color="inherit" variant="titleS">
            {href ? <a className={styles.link} href={href}>{title}</a> : title}
          </CatchLegacyText>
          <CatchLegacyText as="p" color="ink2" variant="bodyS">{subtitle}</CatchLegacyText>
        </div>
      </div>
      <div className={styles.next}><CatchLegacyText as="p" variant="bodyS">{next}</CatchLegacyText></div>
      {footnote || action ? (
        <div className={styles.foot}>
          {footnote ? <CatchLegacyText as="span" color="ink2" variant="supportingStrong">{footnote}</CatchLegacyText> : null}
          {/* The card is the action's ground, so its button keeps its outline on a white card in a tile band. */}
          <CatchGroundProvider ground="ground">{action}</CatchGroundProvider>
        </div>
      ) : null}
    </article>
  );
}
