import type {CatchTextColor} from "./CatchLegacyText";
import {roleColor} from "./typographyRoleColor";
import styles from "./CatchMetadataText.module.css";

/** Fixed native member API: metadata always occupies one line. */
export interface CatchMetadataTextProps {
  label: string;
  color: CatchTextColor;
  uppercase?: boolean;
}
/** Sentence-case factual metadata, with only the existing optional uppercase recipe. */
export function CatchMetadataText({label, color, uppercase = false}: CatchMetadataTextProps) {
  return <span className={styles.metadata} data-uppercase={uppercase || undefined}
    style={{color: roleColor(color)}}>{uppercase ? label.toUpperCase() : label}</span>;
}
