import type {ReactNode} from "react";
import styles from "./CatchAdminEntryLayout.module.css";

export interface CatchAdminEntryLayoutProps {
  /** The panel's title, copy and controls. */
  children: ReactNode;
  /**
   * There is nothing to act on yet: the children sit bare in the middle of the
   * page, without the panel, and the page reports busy.
   */
  busy?: boolean;
}

/**
 * Admin T4 (D18): a whole Admin page with no shell around it, such as sign-in,
 * a missing role or the session handoff: one 390px panel in the middle of the
 * window. Registered in design/admin/components.json; only Admin renders it.
 */
export function CatchAdminEntryLayout({children, busy = false}: CatchAdminEntryLayoutProps) {
  return (
    <main aria-busy={busy || undefined} className={styles.page}>
      {busy ? children : <section className={styles.panel}>{children}</section>}
    </main>
  );
}
