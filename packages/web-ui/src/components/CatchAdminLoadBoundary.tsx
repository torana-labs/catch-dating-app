import {CatchErrorState} from "./CatchErrorState";
import {CatchSkeleton} from "./CatchSkeleton";
import type {ReactNode} from "react";

export type CatchAdminLoadState = "loading" | "error" | "ready";

const sentence = (text: string) => text.charAt(0).toUpperCase() + text.slice(1);

/**
 * How every Admin list and page loads: grey rows while it loads, what went
 * wrong with Try again when it fails, and `empty` only once it has loaded and
 * there is nothing. So "couldn't load" never reads as "nothing here".
 */
export function CatchAdminLoadBoundary({state, what, error, onRetry, empty, rows, children}: {
  state: CatchAdminLoadState;
  /** What is loading, as it reads mid-sentence: "the inbox", "payment issues". */
  what: string;
  /** The server's own reason, when it gave one. */
  error?: string | null;
  onRetry: () => void;
  /** Shown in place of the content when it loaded with nothing in it; null when there is something. */
  empty?: ReactNode;
  /** How many grey rows stand in while loading. */
  rows?: number;
  /** The loaded content; a function when it reads data that only exists once loaded. */
  children: ReactNode | (() => ReactNode);
}) {
  if (state === "loading") return <CatchSkeleton count={rows} label={`Loading ${what}`} shape="rows" />;
  if (state === "error") {
    return <CatchErrorState message={error || "Check your connection, then try again."} mode="inline"
      onRetry={onRetry} retryLabel="Try again" title={`${sentence(what)} could not be loaded`} />;
  }
  if (empty) return <>{empty}</>;
  return <>{typeof children === "function" ? children() : children}</>;
}
