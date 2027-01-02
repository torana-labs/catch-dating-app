import type {ReactNode} from "react";
import {CatchIndexRow, type CatchIndexRowIconTone} from "./CatchIndexRow";
import type {CatchBadgeTone} from "./CatchBadge";
import type {CatchIconName} from "../icons/catchIconRoles";

/** One status after a row's title that is not the normal case ("Overdue"). */
export interface CatchRowBadge {
  label: string;
  tone?: CatchBadgeTone;
}

export interface CatchLinkRowProps {
  title: string;
  /** Null while it can't open, such as during a save. The row keeps its chevron, so nothing moves. */
  onTap?: (() => void) | null;
  /** Web only: the page it opens. */
  href?: string;
  /** What is behind the row. It wraps and is never cut. */
  support?: ReactNode;
  /** Give every row of a list an icon or none, so their titles line up. */
  icon?: CatchIconName;
  iconTone?: CatchIndexRowIconTone;
  /** What is chosen now, or one short count or status. */
  value?: string;
  badge?: CatchRowBadge;
  /** Web only: this is the one open in the pane beside the list. */
  selected?: boolean;
  semanticLabel?: string;
}

/**
 * Flutter's CatchLinkRow: a row that opens something, such as a page, a sheet or a picker. It ends
 * in a chevron, after the value when there is one. Text that opens nothing is a CatchFactRow.
 */
export function CatchLinkRow({title, onTap, href, support, icon, iconTone, value, badge, selected, semanticLabel}: CatchLinkRowProps) {
  return <CatchIndexRow badge={badge} chevron density="regular" href={href} icon={icon} iconTone={iconTone} meta={support || undefined}
    onTap={onTap} selected={selected} semanticLabel={semanticLabel} title={title} value={value || undefined} wrap />;
}
