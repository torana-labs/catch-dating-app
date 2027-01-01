"use client";

import {useState, type CSSProperties} from "react";
import {useCatchPicture} from "./catchPictureContext";
import styles from "./CatchHeroImage.module.css";

export interface CatchHeroImageProps {
  imageUrl?: string | null;
  /** The photo's alternative text. Without one the photo is decorative. */
  semanticLabel?: string;
  showScrim?: boolean;
  /**
   * Web only: frames the image as a detail page's media, 16:10 at radius lg
   * (4:3 below 840px), instead of filling the caller's box.
   */
  framed?: boolean;
  /** Web only: shows the whole photo at its own shape, its width over its height, no taller than most of the window. */
  aspect?: number;
  /** Web only: load the photo once it nears the window, for photos below the first screen. */
  lazy?: boolean;
  /** Web only: the width the photo is drawn at, as an img `sizes` list. Defaults to the window's. */
  drawnWidth?: string;
}

/**
 * Flutter's CatchHeroImage: a graded photo that fills its box, or the branded
 * no-photo gradient when there is no photo or it fails to load, under the
 * detail-hero scrim. The caller sizes the box unless it is framed.
 */
export function CatchHeroImage({imageUrl, semanticLabel, showScrim = true, framed = false, aspect, lazy = false, drawnWidth = "100vw"}: CatchHeroImageProps) {
  const [failedUrl, setFailedUrl] = useState<string | null>(null);
  const picture = useCatchPicture();
  const src = imageUrl?.trim();
  const hasImage = Boolean(src) && failedUrl !== src;
  return (
    <span className={styles.hero} data-framed={framed || undefined}
      data-scrim={showScrim || undefined} data-whole={aspect ? true : undefined}
      style={aspect ? {"--catch-hero-aspect": aspect} as CSSProperties : undefined}>
      {hasImage ? (
        <span className={styles.graded}>
          <img alt={semanticLabel ?? ""} className={styles.photo} loading={lazy ? "lazy" : undefined} onError={() => setFailedUrl(src ?? null)}
            {...picture(src, drawnWidth, {lazy})} src={src} />
        </span>
      ) : (
        <span aria-hidden="true" className={styles.fallback} />
      )}
    </span>
  );
}
