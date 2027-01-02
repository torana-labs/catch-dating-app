import {CatchHeroImage} from "./CatchHeroImage";
import {CatchText} from "./CatchText";
import type {Ground} from "./palette";
import styles from "./CatchPhotoTile.module.css";

export interface CatchPhotoTileProps {
  /** What the tile shows. A photo may go without one, and then has no scrim. */
  title?: string;
  caption?: string;
  imageUrl?: string | null;
  /** The photo's alternative text. Without one the photo is decorative. */
  imageAlt?: string;
  /** The tile's ground when it has no photo. */
  ground?: Ground;
  /** Opens the photo. The tile is then a square button, so photos sit evenly in a rail. */
  onPress?: () => void;
  /** Names the button, as "Photo 2 of 5". */
  semanticLabel?: string;
}

/**
 * Website v2 photo tile: a past moment as a graded photo under a scrim, or a
 * ground when there is no photo, with a title and a caption at its foot. A
 * photo without words shows on its own.
 */
export function CatchPhotoTile({title, caption, imageUrl, imageAlt, ground = "paper", onPress, semanticLabel}: CatchPhotoTileProps) {
  const photo = Boolean(imageUrl?.trim());
  const words = Boolean(title || caption);
  const attributes = {
    className: styles.tile,
    "data-ground": photo ? undefined : ground,
    "data-photo": photo || undefined,
  };
  if (onPress) {
    return (
      <button {...attributes} aria-label={semanticLabel} data-square onClick={onPress} type="button">
        {photo ? <span className={styles.media}><CatchHeroImage drawnWidth="(width < 600px) 50vw, 25vw" imageUrl={imageUrl} lazy showScrim={words} /></span> : null}
        {title ? <CatchText tone="primary" variant="label-action">{title}</CatchText> : null}
        {caption ? <span className={styles.copy}><CatchText tone="primary" variant="body-small">{caption}</CatchText></span> : null}
      </button>
    );
  }
  return (
    <figure {...attributes}>
      {photo ? <span className={styles.media}><CatchHeroImage drawnWidth="(width < 600px) 50vw, 25vw" imageUrl={imageUrl} lazy semanticLabel={imageAlt} showScrim={words} /></span> : null}
      {words ? (
        <figcaption className={styles.copy}>
          {title ? <CatchText tone="primary" variant="label-action">{title}</CatchText> : null}
          {caption ? <>{" "}<CatchText tone="secondary" variant="body-small">{caption}</CatchText></> : null}
        </figcaption>
      ) : null}
    </figure>
  );
}
