import type {ReactNode} from "react";
import type {CatchIconName} from "../icons/catchIconRoles";
import {CatchButton} from "./CatchButton";
import type {CatchButtonStatus, CatchButtonVariant} from "./CatchButton";
import {CatchIcon} from "./CatchIcon";
import {CatchIconAction} from "./CatchIconAction";
import {CatchLegacyIcon} from "./CatchLegacyIcon";
import {CatchMenu} from "./CatchMenu";
import {CatchWordmark} from "./CatchWordmark";
import {useCatchViewport} from "./catchViewportContext";
import styles from "./CatchTopBar.module.css";

/** A labelled action: a link with href, or a button with onPressed. */
export interface CatchTopBarAction {
  label: string;
  href?: string;
  /** Null disables a button action, as in Flutter. */
  onPressed?: (() => void) | null;
  /**
   * site: a dropdown drawn in this link's place among the links, such as a
   * CatchNavMenu with the link appearance (the canvas's "For hosts ▾"). The
   * phone menu leaves it out, so pass its pages in menuExtras.
   */
  menu?: ReactNode;
  /** site: in the phone menu, a divider above this entry, such as the first page of a dropdown's column. */
  startsSection?: boolean;
  /** site: marks the link as the page the visitor is on. */
  current?: boolean;
}

/** site: the header's contact link, such as WhatsApp: a mark with a short label the phone drops. */
export interface CatchTopBarContact {
  href: string;
  /** The visible label, such as "Talk to us". */
  label: string;
  /** The accessible name when it says more than the label, such as "Talk to us on WhatsApp". */
  accessibleLabel?: string;
  onPressed?: () => void;
}

/**
 * The bar's one labelled button, such as "New event" or "Save changes". The
 * bar sizes it as Flutter's does, md on compact windows and sm on the wide
 * row; the screen picks only its label, variant and status.
 */
export interface CatchTopBarButton {
  label: string;
  /** Null disables the button, as in Flutter. A link button may leave it out. */
  onPressed?: (() => void) | null;
  /** Web only: renders a link with the button's look. */
  href?: string;
  /** Web only: opens the link in a new tab. */
  newTab?: boolean;
  /** An icon role before the label. */
  icon?: CatchIconName;
  variant?: CatchButtonVariant;
  status?: CatchButtonStatus;
  /**
   * How the bar shows the button on a compact row: the labelled button, or
   * the icon with the label as its accessible name and tooltip. `icon` needs
   * an icon.
   */
  compact?: CatchTopBarButtonMode;
}

/** How a CatchTopBarButton shows on a compact top bar row. */
export type CatchTopBarButtonMode = "button" | "icon";

export interface CatchTopBarBack extends CatchTopBarAction {
  /** Draw a close mark instead of a back arrow. */
  close?: boolean;
}

/**
 * tab-home: a tab's own screen. tool: a sub-screen with back. step: a step in a flow, with
 * progress. live: a live console with its badge. moment: a full-screen moment with close only.
 * site: the website header, with the wordmark (title), page links and actions such as "Get the app".
 */
export type CatchTopBarVariant = "tab-home" | "tool" | "step" | "live" | "moment" | "site";

export interface CatchTopBarProps {
  variant?: CatchTopBarVariant;
  title?: ReactNode;
  /** A muted line above the title; on wide screens a breadcrumb before it. */
  kicker?: ReactNode;
  back?: CatchTopBarBack;
  /** A text action on the right ("Reset", "Preview", "Save"). */
  action?: CatchTopBarAction;
  /** The one labelled button, after the text action; the bar sizes it. */
  button?: CatchTopBarButton;
  /** Small icon buttons and menus on the right, after the button. */
  actions?: ReactNode;
  /** step: where the flow is. */
  step?: {index: number; total: number};
  /** live: the badge, such as "Live · 9:04 PM". */
  live?: ReactNode;
  /** site: page links beside the wordmark; they fold away on phones. */
  links?: readonly CatchTopBarAction[];
  /** site: where the wordmark goes. */
  homeHref?: string;
  /** site: the links' accessible name. */
  linksLabel?: string;
  /** site: the phone menu's button label; under 600px the links move into this menu. */
  menuLabel?: string;
  /** site: a product line after the wordmark, such as "for hosts". */
  subBrand?: string;
  /**
   * site: the visitor's account control, "Sign in" or the signed-in avatar,
   * before the actions from 600px, where the canvas draws Sign in. Both
   * states share this one slot, so signing in swaps the control without
   * moving anything.
   */
  account?: ReactNode;
  /** site: a contact link before the account control, such as WhatsApp on host pages. */
  contact?: CatchTopBarContact;
  /** site: entries the phone menu adds after the links, such as the account entry the bar drops under 600px. */
  menuExtras?: readonly CatchTopBarAction[];
  /**
   * site: a whole phone menu (under 600px) in place of the built-in Menu
   * dropdown, such as a signed-in reader's account sheet that also lists the
   * links. menuExtras is ignored when it is given.
   */
  siteMenu?: ReactNode;
  /**
   * site: actions shown from 600px only, after `actions`. A page whose phone
   * bar (CatchSiteDock) already carries an action passes it here, so a phone
   * header keeps to the wordmark, its one control and the menu.
   */
  wideActions?: ReactNode;
}

function BarIconButton({action, icon}: {action: CatchTopBarAction; icon: "back" | "close"}) {
  const content = <CatchLegacyIcon icon={icon} size="control" />;
  return action.href
    ? <a aria-label={action.label} className={styles.iconButton} href={action.href} onClick={action.onPressed ?? undefined}>{content}</a>
    : <button aria-label={action.label} className={styles.iconButton} onClick={action.onPressed ?? undefined} type="button">{content}</button>;
}

function TextAction({action}: {action: CatchTopBarAction}) {
  const onPressed = action.onPressed ?? undefined;
  return action.href
    ? <a className={styles.textAction} href={action.href} onClick={onPressed}>{action.label}</a>
    : <button className={styles.textAction} disabled={action.onPressed === null} onClick={onPressed} type="button">{action.label}</button>;
}

/** site: a page link as the canvas sets it, plain text in the header's link type. */
function SiteLink({action}: {action: CatchTopBarAction}) {
  const onPressed = action.onPressed ?? undefined;
  return action.href
    ? <a aria-current={action.current ? "page" : undefined} className={styles.siteLink} href={action.href} onClick={onPressed}>{action.label}</a>
    : <button className={styles.siteLink} onClick={onPressed} type="button">{action.label}</button>;
}

/**
 * Flutter's CatchTopBar on the web: the top of a screen. On tablets and desktops every variant is
 * the same 56px row (back, a one-line title with its kicker as a breadcrumb, small actions) that
 * lines up with the navigation's header and every pane header. On phones the variants keep their
 * own shapes. Inside CatchViewport it gains a hairline once the body scrolls.
 */
export function CatchTopBar({variant = "tool", title, kicker, back, action, button, actions, step, live, links, homeHref, linksLabel = "Site", menuLabel = "Menu", subBrand, account, contact, menuExtras = [], siteMenu, wideActions}: CatchTopBarProps) {
  const menuItems = [...(links ?? []).filter((link) => link.menu == null), ...menuExtras];
  const {scrolled, sizeClass} = useCatchViewport();
  if (variant === "site") {
    return (
      <header className={styles.bar} data-variant="site">
        <span className={styles.siteRow}>
          <span className={styles.site}>
            <CatchWordmark href={homeHref ?? "/"} subBrand={subBrand}>{title}</CatchWordmark>
            {links && links.length > 0 ? (
              <nav aria-label={linksLabel} className={styles.links}>
                {links.map((link) => link.menu != null
                  ? <span className={styles.siteMenuLink} key={link.label}>{link.menu}</span>
                  : <SiteLink action={link} key={link.label} />)}
              </nav>
            ) : null}
          </span>
          <span className={styles.siteActions}>
            {contact ? (
              <a aria-label={contact.accessibleLabel} className={styles.contact} href={contact.href} onClick={contact.onPressed}>
                <CatchIcon name="chat" size={20} />
                <span className={styles.contactLabel}>{contact.label}</span>
              </a>
            ) : null}
            {account ? <span className={styles.account}>{account}</span> : null}
            {actions}
            {wideActions ? <span className={styles.siteWide}>{wideActions}</span> : null}
            {siteMenu != null ? <span className={styles.siteMenu}>{siteMenu}</span> : menuItems.length > 0 ? (
              <span className={styles.siteMenu}>
                <CatchMenu
                  align="end"
                  builder={(menu) => (
                    <button {...menu.triggerProps} aria-label={menuLabel} className={styles.menuButton} onClick={menu.toggle} type="button">
                      <span aria-hidden="true" className={styles.menuBars}><span /><span /><span /></span>
                    </button>
                  )}
                  items={menuItems.map((link) => ({value: link.label, label: link.label, startsSection: link.startsSection}))}
                  label={linksLabel}
                  onSelected={(value) => {
                    const link = menuItems.find((item) => item.label === value);
                    link?.onPressed?.();
                    if (link?.href) window.location.assign(link.href);
                  }}
                  recipe="anchored"
                  width={240}
                />
              </span>
            ) : null}
          </span>
        </span>
      </header>
    );
  }
  const stepLabel = step ? `Step ${step.index} of ${step.total}` : undefined;
  const liveBadge = live ? <span className={styles.live}><span aria-hidden="true" className={styles.liveDot} />{live}</span> : null;
  const barButton = button && sizeClass === "compact" && button.compact === "icon" && button.icon ? (
    <CatchIconAction
      disabled={button.status === "loading" ? true : undefined}
      href={button.href}
      icon={button.icon}
      label={button.label}
      onPressed={button.onPressed}
      shape="square"
      size="md"
      title={button.label}
    />
  ) : button ? (
    <CatchButton
      href={button.href}
      label={button.label}
      leadingIcon={button.icon}
      newTab={button.newTab}
      onPressed={button.onPressed}
      size={sizeClass === "compact" ? "md" : "sm"}
      status={button.status}
      variant={button.variant}
    />
  ) : null;
  const trailing = liveBadge || action || barButton || actions
    ? <span className={styles.actions}>{liveBadge}{action ? <TextAction action={action} /> : null}{barButton}{actions}</span>
    : null;
  const backButton = back ? <BarIconButton action={back} icon={back.close || variant === "moment" ? "close" : "back"} /> : null;

  if (variant === "moment") {
    return <header className={styles.bar} data-variant="moment"><span className={styles.spacer} />{backButton}</header>;
  }

  if (sizeClass !== "compact") {
    const crumb = variant === "step" ? stepLabel ?? kicker : kicker;
    return (
      <header className={styles.bar} data-scrolled={scrolled ? "" : undefined} data-variant={variant} data-wide="">
        {backButton}
        <span className={styles.title}>
          {crumb ? <span className={styles.kicker}>{crumb}</span> : null}
          {title ? <h1 className={styles.name}>{title}</h1> : null}
        </span>
        {trailing}
      </header>
    );
  }

  if (variant === "tab-home") {
    return (
      <header className={styles.bar} data-scrolled={scrolled ? "" : undefined} data-variant="tab-home">
        <span className={styles.titles}>
          {kicker ? <span className={styles.compactKicker}>{kicker}</span> : null}
          {title ? <h1 className={styles.homeName}>{title}</h1> : null}
        </span>
        {trailing}
      </header>
    );
  }

  if (variant === "step") {
    return (
      <header className={styles.bar} data-scrolled={scrolled ? "" : undefined} data-variant="step">
        <span className={styles.row}>{backButton}<span className={styles.stepCounter}>{stepLabel ?? kicker}</span></span>
        {step ? (
          <span aria-label={stepLabel} className={styles.segments} role="img">
            {Array.from({length: step.total}, (_, index) => <span data-done={index < step.index ? "" : undefined} key={index} />)}
          </span>
        ) : null}
        {title ? <h1 className={styles.homeName}>{title}</h1> : null}
      </header>
    );
  }

  return (
    <header className={styles.bar} data-scrolled={scrolled ? "" : undefined} data-variant={variant}>
      <span className={styles.grid}>
        {backButton ?? <span />}
        <span className={styles.titles}>
          {kicker ? <span className={styles.compactKicker}>{kicker}</span> : null}
          {title ? <h1 className={styles.compactName}>{title}</h1> : null}
        </span>
        {trailing ?? <span />}
      </span>
    </header>
  );
}
