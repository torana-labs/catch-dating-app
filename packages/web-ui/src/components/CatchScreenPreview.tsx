"use client";

import type {HTMLAttributes} from "react";
import {CatchBadge, type CatchBadgeTone} from "./CatchBadge";
import {CatchDeviceFrame, type CatchDeviceFrameTilt} from "./CatchDeviceFrame";
import {CatchGroundProvider} from "./CatchGroundProvider";
import {useCatchPicture} from "./catchPictureContext";
import {CatchQrCode} from "./CatchQrCode";
import {CatchText} from "./CatchText";
import type {Ground} from "./palette";
import styles from "./CatchScreenPreview.module.css";

/**
 * card: a floating screen card. phonecard: the card on a phone screen. phone
 * and tablet: an image in the device frame. photo: an image with a tag.
 */
export type CatchScreenPreviewKind = "card" | "phonecard" | "phone" | "tablet" | "photo";

/** A slight turn, as the boards set screens at an angle. */
export type CatchScreenPreviewTilt = CatchDeviceFrameTilt;

/** A list row: a title and an optional second line, then a tag or a figure. */
export interface CatchScreenPreviewRow {
  title: string;
  subtitle?: string;
  /** A status tag at the end of the row, drawn as a small badge. */
  tag?: string;
  /** The tag's tone; defaults to neutral. */
  tone?: CatchBadgeTone;
  /** A figure at the end of the row, after any tag. */
  value?: string;
}

export interface CatchScreenPreviewProps extends Omit<HTMLAttributes<HTMLElement>, "children" | "className" | "color" | "style" | "title"> {
  /**
   * What the screen shows, read aloud in place of its parts: the whole
   * preview is one image. Resolved copy.
   */
  semanticsLabel: string;
  /** Defaults to card. */
  kind?: CatchScreenPreviewKind;
  /** phone, tablet and photo: the image's URL. It is decorative; semanticsLabel names it. */
  image?: string;
  /** photo: a short tag over the image's corner. */
  tag?: string;
  /** card: a cover image across the card's top. Decorative. */
  cover?: string;
  /** card: without a cover, a poster across the card's top in this ground, with a short name in display type, as a plan card without a photo draws. */
  poster?: {label: string; ground: Ground};
  /** card: a small pill above the title. */
  label?: string;
  title?: string;
  subtitle?: string;
  rows?: readonly CatchScreenPreviewRow[];
  /** card: a QR code of this text, with the text under it. */
  qr?: string;
  /** card, phonecard, phone and tablet. Defaults to none. */
  tilt?: CatchScreenPreviewTilt;
  /** card: a flat card that fills its column, with an outline in place of the shadow. */
  flat?: boolean;
}

function CardBody(props: CatchScreenPreviewProps) {
  const {cover, poster, label, title, subtitle, rows, qr} = props;
  return (
    <>
      {cover ? <img alt="" className={styles.cover} decoding="async" loading="lazy" src={cover} /> : poster ? (
        <span className={styles.poster} data-ground={poster.ground}><CatchText maxLines={2} variant="display-sm">{poster.label}</CatchText></span>
      ) : null}
      {label ? <span className={styles.pill}><CatchText variant="label-kicker">{label}</CatchText></span> : null}
      {title ? <CatchText className={styles.title} variant="title-row">{title}</CatchText> : null}
      {subtitle ? <CatchText tone="secondary" variant="body-small">{subtitle}</CatchText> : null}
      {rows && rows.length > 0 ? (
        <span className={styles.rows}>
          {rows.map((row, index) => (
            <span className={styles.row} key={`${index}:${row.title}`}>
              <span className={styles.rowCopy}>
                <CatchText variant="label-action">{row.title}</CatchText>
                {row.subtitle ? <CatchText tone="secondary" variant="body-meta">{row.subtitle}</CatchText> : null}
              </span>
              {row.tag ? <CatchBadge label={row.tag} tone={row.tone} /> : null}
              {row.value ? <CatchText numeric variant="display-sm">{row.value}</CatchText> : null}
            </span>
          ))}
        </span>
      ) : null}
      {qr ? (
        <span className={styles.qr}>
          <CatchQrCode label={qr} size="l" value={qr} />
          <CatchText variant="label-code">{qr}</CatchText>
        </span>
      ) : null}
    </>
  );
}

function Visual(props: CatchScreenPreviewProps) {
  const picture = useCatchPicture();
  const {kind = "card", image, tag, tilt = "none", flat} = props;
  if (kind === "phone" || kind === "tablet") {
    return (
      <div className={styles.device} data-kind={kind}>
        <CatchDeviceFrame kind={kind} tilt={tilt}>
          {image ? <img alt="" decoding="async" loading="lazy" {...picture(image, kind === "phone" ? "320px" : "(width < 840px) 100vw, 50vw")} src={image} /> : <span className={styles.blank} />}
        </CatchDeviceFrame>
      </div>
    );
  }
  if (kind === "photo") {
    return (
      <div className={styles.photo}>
        {image ? <img alt="" decoding="async" loading="lazy" {...picture(image, "(width < 840px) 100vw, 50vw")} src={image} /> : null}
        {tag ? <span className={styles.tag}><CatchText variant="label-kicker">{tag}</CatchText></span> : null}
      </div>
    );
  }
  if (kind === "phonecard") {
    return (
      <div className={styles.device} data-kind="phone">
        <CatchDeviceFrame kind="phone" tilt={tilt}>
          <div className={styles.screen}>
            <CardBody {...props} />
          </div>
        </CatchDeviceFrame>
      </div>
    );
  }
  return (
    <div className={styles.card} data-flat={flat ? "" : undefined} data-ground="white" data-tilt={tilt}>
      <CardBody {...props} />
    </div>
  );
}

/**
 * An illustrative app screen for a website section (the playbook kit's mock):
 * a screen card, the card on a phone, an image in a device frame or a photo
 * with a tag. It is a picture, not an interface: the
 * whole preview is one image named by semanticsLabel, and nothing in it
 * takes focus. The screen keeps the day theme on any band.
 */
export function CatchScreenPreview({
  semanticsLabel,
  kind = "card",
  image,
  tag,
  cover,
  poster,
  label,
  title,
  subtitle,
  rows,
  qr,
  tilt,
  flat,
  ...rest
}: CatchScreenPreviewProps) {
  const visual = {
    semanticsLabel, kind, image, tag, cover, poster, label, title, subtitle, rows, qr, tilt, flat,
  };
  return (
    <figure {...rest} className={styles.preview} data-kind={kind}>
      <div aria-label={semanticsLabel} className={styles.visual} data-catch-theme="light" role="img">
        {/* The screen is a day screen wherever it sits, so the parts it draws read the plain ground. */}
        <CatchGroundProvider ground="ground" theme="day">
          <Visual {...visual} />
        </CatchGroundProvider>
      </div>
    </figure>
  );
}
