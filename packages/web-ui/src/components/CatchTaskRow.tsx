import {CatchIndexRow, type CatchIndexRowAction} from "./CatchIndexRow";
import type {CatchMarkerTone} from "./CatchMarker";

export interface CatchTaskRowProps {
  title: string;
  /** Why it waits. It wraps and is never cut. */
  support?: string;
  /** The dot before the text. Give every row of a list a dot or none. */
  tone?: CatchMarkerTone;
  /** Opens the task; null while it can't. */
  onTap?: (() => void) | null;
  /** One button that does the task here instead: Send, Done, Try again. */
  action?: CatchIndexRowAction;
}

/**
 * Flutter's CatchTaskRow: one thing that waits for someone, with a tap that opens it or one button
 * that does it here. Several tasks of one kind are one row with a count that opens the list.
 */
export function CatchTaskRow({title, support, tone, onTap, action}: CatchTaskRowProps) {
  return <CatchIndexRow action={action} chevron={!action} density="regular" marker={tone ? {tone} : undefined} meta={support || undefined}
    onTap={action ? undefined : onTap} title={title} wrap />;
}
