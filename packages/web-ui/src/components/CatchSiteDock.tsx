import styles from "./CatchSiteDock.module.css";

/** One link in the dock. Resolved copy. */
export interface CatchSiteDockAction {
  label: string;
  href: string;
  /** Called before navigation, such as for click tracking. */
  onClick?: () => void;
}

export interface CatchSiteDockProps {
  /** True while the page's own button is on screen: the bar steps aside and keeps its place, so the page does not jump. */
  concealed?: boolean;
  /** The dock's accessible name, such as "Quick actions". */
  label: string;
  /** The filled button, in coral (the kit's default) or pink (the homepage). */
  primary: CatchSiteDockAction & {accent?: "coral" | "pink"};
  /** An outlined button beside it, such as "See plans". */
  secondary?: CatchSiteDockAction;
  /** A round WhatsApp button at the end; its label is read, not shown. */
  whatsapp?: CatchSiteDockAction;
}

function ChatGlyph() {
  return (
    <svg aria-hidden="true" className={styles.glyph} fill="none" focusable="false" stroke="currentColor" strokeLinecap="round"
      strokeLinejoin="round" strokeWidth="2" viewBox="0 0 24 24">
      <path d="M4 20l1.3-3.9A8 8 0 1 1 8 18.7z" />
    </svg>
  );
}

/**
 * The website's phone action bar (the playbook kit's .mbar): a dark bar that
 * stays 8px above the bottom of the screen with the page's main action, an
 * optional second action and an optional WhatsApp button. It shows only on a
 * phone-width page and sits last on the page, so it rides the screen's foot
 * while the page scrolls and comes to rest under the footer. While the
 * consent banner is open it is gone: the banner has the screen's foot.
 */
export function CatchSiteDock({concealed = false, label, primary, secondary, whatsapp}: CatchSiteDockProps) {
  return (
    <div aria-label={label} className={styles.dock} data-concealed={concealed || undefined} role="group">
      <a className={styles.action} data-accent={primary.accent ?? "coral"} data-kind="primary" href={primary.href} onClick={primary.onClick}>
        {primary.label}
      </a>
      {secondary ? (
        <a className={styles.action} data-kind="secondary" href={secondary.href} onClick={secondary.onClick}>{secondary.label}</a>
      ) : null}
      {whatsapp ? (
        <a aria-label={whatsapp.label} className={styles.whatsapp} href={whatsapp.href} onClick={whatsapp.onClick} rel="noopener noreferrer" target="_blank">
          <ChatGlyph />
        </a>
      ) : null}
    </div>
  );
}
