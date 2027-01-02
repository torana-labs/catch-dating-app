"use client";

import {useId, type CSSProperties, type HTMLAttributes, type ReactNode} from "react";
import {catchBandActions, catchBandColor, catchBandFootnoteMark, catchBandKickerAccent, type CatchBandAction, type CatchBandFootnote, type CatchBandLink} from "./catchBandParts";
import {CatchBandHeader} from "./CatchBandHeader";
import {CatchChip} from "./CatchChip";
import {CatchDateTile, type CatchDateTileProps} from "./CatchDateTile";
import {catchDeviceFrameVariables} from "./CatchDeviceFrame";
import {CatchGroundProvider} from "./CatchGroundProvider";
import {CatchIcon} from "./CatchIcon";
import {useCatchPicture} from "./catchPictureContext";
import {useCatchSizeSwitch} from "./catchSizeSwitch";
import {CatchStack} from "./CatchStack";
import {CatchSurface} from "./CatchSurface";
import {CatchText} from "./CatchText";
import type {Ground} from "./palette";
import styles from "./CatchHeroSection.module.css";

/** One proof line, such as a rating, with an optional footnote mark. */
export interface CatchHeroSectionProofItem {
  text: string;
  footnote?: CatchBandFootnote;
}

/**
 * The homepage's plan chip floating over the media (the kit's .hchip): a
 * date square beside the title and one line under it.
 */
export interface CatchHeroSectionAside {
  title: string;
  /** The plan chip's date square; the month is read, not shown. */
  date?: Omit<CatchDateTileProps, "size">;
  /** One line under the title, such as "Lantern Lane Tavern · 6 left". */
  meta?: string;
}

/** A cut-out's place on the screen it was cut from: shares (0 to 1) of that screen. */
export interface CatchHeroSectionFragmentRect {
  x: number;
  y: number;
  width: number;
  height: number;
}

/**
 * A cut-out of one widget from the media's own screen: a capture of the real
 * app, cropped to that widget, so its names and numbers agree with the
 * screen. It is lifted in place, over its own spot on the phone, so nothing
 * shows twice. Never a drawn card.
 */
export interface CatchHeroSectionFragment {
  /** The cut-out's image URL. */
  src: string;
  /** Its size in pixels. */
  width: number;
  height: number;
  /** Where it was cut from on the screen. */
  rect: CatchHeroSectionFragmentRect;
}

/**
 * A white card under the actions (the homepage's .notify): a title, one line
 * and the page's own form, such as a WhatsApp notify field. The page owns the
 * form's state and submit.
 */
export interface CatchHeroSectionNotice {
  title: string;
  /** Makes the card an anchor, such as whats-on. */
  id?: string;
  body?: string;
  children: ReactNode;
  /** A picture before the words, such as the host landing's QR code (PlaybookHosts .qr): it sits beside them. */
  leading?: ReactNode;
  /** Leaves the card out on phones (the compact size class), as for a QR code that a phone cannot scan. */
  wideOnly?: boolean;
}

export interface CatchHeroSectionProps extends Omit<HTMLAttributes<HTMLElement>, "children" | "className" | "color" | "style" | "title"> {
  /** The headline. Resolved copy; the caller localizes it. */
  title: string;
  kicker?: string;
  lead?: string;
  /** Short labels under the lead, drawn as tag chips. */
  labels?: readonly string[];
  /** Proof lines, such as counts and ratings, each with an optional footnote mark. */
  proof?: readonly CatchHeroSectionProofItem[];
  /** D20 buttons: the first primary and the rest secondary unless named. */
  actions?: readonly CatchBandAction[];
  /** A small line under the actions. */
  note?: string;
  /** A white card under the actions, such as a WhatsApp notify form. */
  notice?: CatchHeroSectionNotice;
  /** A side link under everything: an underlined link with an arrow, at the start edge. */
  link?: CatchBandLink;
  /** A sentence before the side link that says who it is for, such as "Running a venue?". */
  linkLead?: string;
  /** The media column, usually a CatchScreenPreview. It sits on the band's bottom edge. */
  media?: ReactNode;
  /** The media stands inside the band, centered beside the copy, as a photo or a card does. A phone screen hangs from the band's bottom edge instead, unless the copy is taller than the phone. */
  mediaInset?: boolean;
  /** The plan chip floating over the media. */
  aside?: CatchHeroSectionAside;
  /**
   * Up to three cut-outs of the media's own phone screen, each lifted
   * in place over its spot (a little larger, raised, nudged toward the
   * nearer edge); below the expanded width only the first two show. A hero
   * never captions its media.
   */
  fragments?: readonly CatchHeroSectionFragment[];
  /** The band's Website v2 ground; text takes its inks, and ink the dark theme. Defaults to the plain band. */
  ground?: Ground;
}

/** A cut-out's spot on the screen layer, as shares of the screen. */
function fragmentPlace(rect: CatchHeroSectionFragmentRect): CSSProperties {
  return {"--catch-hero-fragment-x": rect.x, "--catch-hero-fragment-y": rect.y, "--catch-hero-fragment-width": rect.width} as CSSProperties;
}

/** The width a cut-out draws at: its share of the hero phone (360px, 230px on phones). */
const fragmentDrawnWidth = (rect: CatchHeroSectionFragmentRect) =>
  `(width < 840px) ${Math.ceil(rect.width * 230)}px, ${Math.ceil(rect.width * 360)}px`;

/** The edge a cut-out leans toward: the nearer one, alternating for a full-width row. */
function fragmentSide(rect: CatchHeroSectionFragmentRect, index: number): "start" | "end" {
  const centre = rect.x + rect.width / 2;
  if (Math.abs(centre - 0.5) < 0.04) return index % 2 === 0 ? "start" : "end";
  return centre < 0.5 ? "start" : "end";
}

/**
 * The opening band of a website page (the playbook kit's hero): a kicker, the page headline, a lead, label chips, proof lines with
 * footnote marks, D20 actions, a white notice card (such as a notify form), a
 * note and a side link, beside a media slot with the plan chip (a date
 * square beside the title) or up to three cut-outs of the media's own screen
 * floating over it, on a Website v2 ground. Below the expanded width the
 * media always sits under the copy and actions, never over them. The headline takes the canvas's hero size (80px, 44px on
 * phones). On a ground the band is an inset panel straight under the header.
 * The band is a section named by its headline, the page's h1.
 */
export function CatchHeroSection({
  title,
  kicker,
  lead,
  labels,
  proof,
  actions,
  note,
  notice,
  link,
  linkLead,
  media,
  mediaInset = false,
  aside,
  fragments,
  ground,
  id,
  ...rest
}: CatchHeroSectionProps) {
  const titleId = `${useId()}-title`;
  const picture = useCatchPicture();
  const bySize = useCatchSizeSwitch();
  const chips = labels?.filter((label) => label.trim() !== "") ?? [];
  const noticeCard = notice ? (
    <div className={styles.notice} data-catch-theme="light" data-leading={notice.leading != null ? "" : undefined} id={notice.id}>
      <CatchGroundProvider ground="ground" theme="day">
        {notice.leading != null ? <div className={styles.noticeLeading}>{notice.leading}</div> : null}
        <div className={styles.noticeCopy}>
          <CatchText as="h2" variant="label-button">{notice.title}</CatchText>
          {notice.body ? <CatchText as="p" className={styles.noticeBody} tone="secondary" variant="body-meta">{notice.body}</CatchText> : null}
          {notice.body || notice.leading != null ? notice.children : <div className={styles.noticeForm}>{notice.children}</div>}
        </div>
      </CatchGroundProvider>
    </div>
  ) : null;
  const copy = (
    <CatchStack className={styles.copy} gap={24}>
      <CatchBandHeader kicker={kicker} kickerAccent={catchBandKickerAccent(ground, "pink")} lead={lead} level={1} size="hero" title={title} titleId={titleId} />
      {chips.length > 0 ? (
        <CatchStack as="ul" className={styles.list} direction="row" gap={8} wrap>
          {chips.map((label, index) => <li key={`${index}:${label}`}><CatchChip label={label} recipe="tag" /></li>)}
        </CatchStack>
      ) : null}
      {proof && proof.length > 0 ? (
        <CatchStack as="ul" className={styles.list} direction="row" gap={12} wrap>
          {proof.map((item, index) => (
            <li className={styles.proof} key={`${index}:${item.text}`}>
              <CatchText variant="label-action">{item.text}{catchBandFootnoteMark(item.footnote)}</CatchText>
            </li>
          ))}
        </CatchStack>
      ) : null}
      {catchBandActions(actions)}
      {notice?.wideOnly ? bySize("medium", null, noticeCard) : noticeCard}
      {note ? <CatchText as="p" tone="secondary" variant="body-meta">{note}</CatchText> : null}
      {link ? (
        <CatchText as="p" className={styles.link} tone="secondary" variant="body-meta">
          {linkLead ? <>{linkLead} </> : null}
          <a className={styles.linkAction} href={link.href}>{link.label}<span aria-hidden="true" className={styles.linkArrow}><CatchIcon name="forward" size={16} /></span></a>
        </CatchText>
      ) : null}
    </CatchStack>
  );

  const cutouts = (fragments ?? []).slice(0, 3);
  const hasMedia = media != null || aside != null;
  const floating = aside != null || (media != null && cutouts.length > 0);
  return (
    <CatchSurface
      {...rest}
      aria-labelledby={titleId}
      as="section"
      block="band"
      color={catchBandColor(ground)}
      id={id}
      padding={hasMedia ? "none" : undefined}
    >
      {hasMedia ? (
        <CatchStack align="end" className={styles.split} collapseBelow="expanded" direction="row" equal gap={64}>
          <div className={styles.text}>{copy}</div>
          <div className={styles.media} data-floating={floating ? "" : undefined} data-inset={mediaInset ? "" : undefined}>
            {media != null && cutouts.length > 0 ? (
              <div className={styles.stage}>
                {media}
                <div aria-hidden="true" className={styles.fragments} style={catchDeviceFrameVariables("phone")}>
                  <ul className={styles.fragmentScreen}>
                    {cutouts.map((fragment, index) => (
                      <li className={styles.fragment} data-side={fragmentSide(fragment.rect, index)} key={fragment.src} style={fragmentPlace(fragment.rect)}>
                        <img alt="" className={styles.fragmentImage} decoding="async" height={fragment.height} width={fragment.width}
                          {...picture(fragment.src, fragmentDrawnWidth(fragment.rect), {width: fragment.width, lazy: false})} src={fragment.src} />
                      </li>
                    ))}
                  </ul>
                </div>
              </div>
            ) : media}
            {aside ? (
              <CatchSurface block="floating" className={styles.aside} data-chip="" padding="none">
                {aside.date ? <CatchDateTile {...aside.date} size="sm" /> : null}
                <div className={styles.asideCopy}>
                  <CatchText as="p" variant="label-button">{aside.title}</CatchText>
                  {aside.meta ? <CatchText as="p" tone="secondary" variant="body-meta">{aside.meta}</CatchText> : null}
                </div>
              </CatchSurface>
            ) : null}
          </div>
        </CatchStack>
      ) : copy}
    </CatchSurface>
  );
}
