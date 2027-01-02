import type {ReactNode} from "react";
import {CatchIndexRow, type CatchIndexRowAction} from "./CatchIndexRow";
import type {CatchRowBadge} from "./CatchLinkRow";

export interface CatchFactRowProps {
  label: string;
  /** Null while it is not known; the row then shows its label alone. */
  value?: string | null;
  /** What the label means, under it. It wraps and is never cut. */
  support?: ReactNode;
  /** Where it stands, after the label: "Paid", "Overdue". */
  badge?: CatchRowBadge;
  /** One thing to do with the value where it stands: Copy, Change. The value then goes under the label. */
  action?: CatchIndexRowAction;
}

/** The longest value that ends its label's line; a longer one goes under it. */
const besideLength = 32;

/**
 * Flutter's CatchFactRow: a label and its value, to read and not to tap. A short value ends the
 * label's line. A longer one goes under it and wraps, so an address is never cut.
 */
export function CatchFactRow({label, value, support, badge, action}: CatchFactRowProps) {
  const text = value?.trim() ?? "";
  const beside = !action && text.length <= besideLength && !text.includes("\n");
  return <CatchIndexRow action={action} badge={badge} body={beside || !support ? undefined : text || undefined} density="regular"
    meta={support || (beside ? undefined : text || undefined)} title={label} value={beside ? text || undefined : undefined} wrap />;
}
