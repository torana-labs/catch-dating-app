"use client";

import {useState} from "react";
import {CatchIcon} from "./CatchIcon";
import {CatchText} from "./CatchText";
import styles from "./CatchVideoEmbed.module.css";

export interface CatchVideoEmbedStill {
  src: string;
  /** What the still shows; the play button names the video itself. */
  alt: string;
}

export interface CatchVideoEmbedProps {
  /** The video's title, under the frame and in the play button's name. */
  title: string;
  /** A line under the title, such as when it was filmed. */
  caption?: string;
  /** The picture until play; without one the frame stays dark. */
  still?: CatchVideoEmbedStill;
  /** Where the video lives and whose it is ("YouTube · Lantern Lane Social"), on the frame's foot. */
  source: string;
  /**
   * The player's embed address, loaded only once the reader presses play, so
   * nothing is fetched from the video host before then. Prefer the host's
   * privacy-enhanced embed (for YouTube, youtube-nocookie.com).
   */
  embedSrc: string;
  /** Pressing play, such as to count it. */
  onPlay?: () => void;
}

/**
 * One video on an event or organizer page, as a still
 * with a play button and its source. Pressing play swaps the
 * still for the player in place, at 16:9; the page never navigates away.
 */
export function CatchVideoEmbed({title, caption, still, source, embedSrc, onPlay}: CatchVideoEmbedProps) {
  const [playing, setPlaying] = useState(false);
  return (
    <figure className={styles.video}>
      <div className={styles.frame} data-playing={playing ? "" : undefined}>
        {playing ? (
          <iframe
            allow="autoplay; encrypted-media; picture-in-picture; fullscreen"
            allowFullScreen
            className={styles.player}
            referrerPolicy="strict-origin-when-cross-origin"
            src={embedSrc}
            title={title}
          />
        ) : (
          <>
            {still ? <img alt={still.alt} className={styles.image} decoding="async" loading="lazy" src={still.src} /> : null}
            <span className={styles.foot}>
              <span>{source}</span>
            </span>
            {/* The whole still plays; only the disc is drawn inside the button, so its name is all it says. */}
            <button aria-label={`Play ${title}`} className={styles.still} onClick={() => {onPlay?.(); setPlaying(true);}} type="button">
              <span aria-hidden="true" className={styles.play}><CatchIcon name="play" size={24} /></span>
            </button>
          </>
        )}
      </div>
      <figcaption className={styles.caption}>
        <CatchText as="span" variant="label-action">{title}</CatchText>
        {caption ? <CatchText as="span" tone="secondary" variant="body-meta">{caption}</CatchText> : null}
      </figcaption>
    </figure>
  );
}
