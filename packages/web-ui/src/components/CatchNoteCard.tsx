import {CatchBadge} from "./CatchBadge";
import {CatchGroundScope} from "./CatchGroundScope";
import {CatchText} from "./CatchText";
import styles from "./CatchNoteCard.module.css";

export interface CatchNoteCardProps {
  /** When the note was posted, as the page says it ("Yesterday", "5 days ago"). */
  when: string;
  body: string;
  /** A pinned note leads the list and carries the pinned badge. */
  pinned?: boolean;
}

/**
 * Proposal WebOrgNote: one note from an organizer on their page, on a tile:
 * when it was posted (and whether it is pinned) and the note.
 */
export function CatchNoteCard({when, body, pinned = false}: CatchNoteCardProps) {
  return (
    <article className={styles.note} data-pinned={pinned ? "" : undefined}>
      <CatchGroundScope ground="tile">
        <div className={styles.head}>
          <CatchText as="span" tone="secondary" variant="body-meta">{when}</CatchText>
          {pinned ? <CatchBadge label="Pinned" /> : null}
        </div>
        <CatchText as="p" variant="body-small">{body}</CatchText>
      </CatchGroundScope>
    </article>
  );
}
