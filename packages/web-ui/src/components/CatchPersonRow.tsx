import type {ReactNode} from "react";
import {CatchAvatar} from "./CatchAvatar";
import {CatchButton} from "./CatchButton";
import {CatchIndexRow, type CatchIndexRowAction} from "./CatchIndexRow";
import type {CatchRowBadge} from "./CatchLinkRow";

export interface CatchPersonRowProps {
  name: string;
  imageUrl?: string;
  /** A group or an organizer, whose picture is a square. */
  square?: boolean;
  /** A line about them. It wraps and is never cut. */
  support?: ReactNode;
  badge?: CatchRowBadge;
  /** Opens the person. */
  onTap?: (() => void) | null;
  /** A time or an amount: when they last wrote, what they paid. */
  value?: string;
  /** One small button in place of the chevron. */
  action?: CatchIndexRowAction;
  /** Another thing to do about them, as a quiet button under their line. */
  secondAction?: CatchIndexRowAction;
  /** The person is picked, or open in the pane beside the list. */
  selected?: boolean;
}

/**
 * Flutter's CatchPersonRow: one person in a list, with their picture, their name and a line about
 * them. It ends in a chevron when it opens the person, or in one action for something else.
 */
export function CatchPersonRow({name, imageUrl, square = false, support, badge, onTap, value, action, secondAction, selected}: CatchPersonRowProps) {
  return <CatchIndexRow action={action} badge={badge} chevron={!action && onTap !== undefined} density="regular"
    footer={secondAction ? <CatchButton label={secondAction.label} onPressed={secondAction.onPressed ?? null}
      semanticsLabel={secondAction.semanticLabel} size="sm" variant="quiet" /> : undefined}
    leading={<CatchAvatar imageUrl={imageUrl} name={name} recipe="system" size="md" variant={square ? "square" : "circle"} />}
    meta={support || undefined} onTap={action ? undefined : onTap} selected={selected} title={name} value={value || undefined} wrap />;
}
