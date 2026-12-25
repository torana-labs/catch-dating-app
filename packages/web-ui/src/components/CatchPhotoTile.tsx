import {CatchHeroImage} from "./CatchHeroImage";
import {CatchLegacyText} from "./CatchLegacyText";
import type {Ground} from "./palette";
import styles from "./CatchPhotoTile.module.css";

export interface CatchPhotoTileProps {
  /** What the tile shows. A photo may go without one, and then has no scrim. */
  title?: string;
  caption?: string;
  /** A large figure above the title, such as a count. */
  figure?: string;
  imageUrl?: string | null;
  /** The photo's alternative text. Without one the photo is decorative. */
  imageAlt?: string;
  /** The tile's ground when it has no photo. */
  ground?: Ground;
  /** An empty slot a photo will fill, outlined on white, such as before a page is claimed. */
  placeholder?: boolean;
}

/**
 * Website v2 photo tile: a past moment as a graded photo under a scrim, or a
 * ground when there is no photo, with an optional figure, a title and a
 * caption at its foot. A photo without words shows on its own. A placeholder
 * marks where a photo will go.
 */
export function CatchPhotoTile({title, caption, figure, imageUrl, imageAlt, ground = "paper", placeholder = false}: CatchPhotoTileProps) {
  const photo = !placeholder && Boolean(imageUrl?.trim());
  const words = Boolean(title || caption || figure);
  return (
    <figure
      className={styles.tile}
      data-ground={photo ? undefined : placeholder ? "white" : ground}
      data-photo={photo || undefined}
      data-placeholder={placeholder || undefined}
    >
      {photo ? <span className={styles.media}><CatchHeroImage imageUrl={imageUrl} lazy semanticLabel={imageAlt} showScrim={words} /></span> : null}
      {words ? (
        <figcaption className={styles.copy}>
          {figure ? <><CatchLegacyText as="span" variant="displayXl">{figure}</CatchLegacyText>{" "}</> : null}
          {title ? <CatchLegacyText as="span" variant="titleS">{title}</CatchLegacyText> : null}
          {caption ? <>{" "}<CatchLegacyText as="span" color="ink2" variant="supporting">{caption}</CatchLegacyText></> : null}
        </figcaption>
      ) : null}
    </figure>
  );
}
