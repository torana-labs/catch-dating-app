import {useEffect, useRef, useState, type CSSProperties, type KeyboardEvent, type ReactNode} from "react";
import styles from "./CatchPageTabBar.module.css";

export interface CatchPageTabBarOption {
  value: string;
  label: ReactNode;
  count?: number;
  /** Renders the item as a link when it opens another screen. */
  href?: string;
}

export interface CatchPageTabBarProps {
  options: readonly CatchPageTabBarOption[];
  /** The chosen view's value. Null is a question nobody answered yet: no item is on. */
  selected: string | null;
  onChanged?: (value: string) => void;
  /** md 40px, sm 32px. */
  size?: "md" | "sm";
  /** Fill the width with equal items, which stand one to a line where their words don't fit. */
  fill?: boolean;
  /**
   * Below 600px, breaks into lines instead of scrolling, so every view shows
   * at once: for a website switcher whose choices a visitor should not miss.
   */
  wrap?: boolean;
  /**
   * Answers a question in a form instead of switching views: a radio group of
   * equal items that stand one to a line where their words don't fit.
   */
  answer?: boolean;
  /** Locks every item, while what was picked is saved. */
  disabled?: boolean;
  /** The tab list's or radio group's accessible name. */
  label: string;
}

/**
 * Flutter's CatchPageTabBar on the web: two to five views of the same thing on one screen, with
 * a pill under the chosen view and counts beside labels. Views never clip: when they do not fit
 * the bar scrolls with a fading edge and keeps the chosen view in sight, with wrap breaks
 * into lines on a phone, or with fill stands them one to a line. With answer it picks one of a few short words in a form.
 */
export function CatchPageTabBar({options, selected: active, onChanged, size = "md", fill = false, wrap = false, answer = false, disabled = false, label}: CatchPageTabBarProps) {
  const ref = useRef<HTMLDivElement>(null);
  const [overflows, setOverflows] = useState(false);
  const index = Math.max(0, options.findIndex((item) => item.value === active));
  useEffect(() => {
    const element = ref.current;
    if (!element) return;
    const update = () => {
      // Lines always fit, so a stacked bar is measured as the row it would be.
      const stacked = element.hasAttribute("data-stack");
      element.removeAttribute("data-stack");
      setOverflows(element.scrollWidth > element.clientWidth + 1);
      if (stacked) element.setAttribute("data-stack", "");
    };
    update();
    // A late font can widen the words without the bar changing size.
    void document.fonts?.ready.then(update);
    if (typeof ResizeObserver === "undefined") return;
    const observer = new ResizeObserver(update);
    // Larger text widens the words while the bar keeps its width, so the items are watched too.
    [element, ...element.querySelectorAll('[role="tab"], [role="radio"]')].forEach((part) => observer.observe(part));
    return () => observer.disconnect();
  }, [options]);
  useEffect(() => {
    const element = ref.current;
    const chosen = element?.querySelector<HTMLElement>('[aria-selected="true"]');
    if (element && chosen && overflows && !answer) element.scrollLeft = Math.max(0, chosen.offsetLeft - 24);
  }, [answer, index, overflows]);
  // Equal items are a few short values, as an answer is: they stack where their words need more than a row.
  const stacks = answer || fill;
  const sliding = fill && !overflows && !answer;
  const step = (event: KeyboardEvent<HTMLDivElement>) => {
    // Alt or Cmd with an arrow is the browser's own shortcut.
    if (event.altKey || event.ctrlKey || event.metaKey || event.shiftKey) return;
    const by = {ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1}[event.key];
    if (!by) return;
    event.preventDefault();
    const items = [...event.currentTarget.querySelectorAll<HTMLButtonElement>('[role="radio"]')];
    // It only moves there: picking is for Space or Enter, so passing an answer
    // never throws away what was typed for another.
    items[(items.indexOf(event.target as HTMLButtonElement) + by + items.length) % items.length]?.focus();
  };
  return (
    <div
      aria-label={label}
      className={styles.bar}
      data-answer={answer ? "" : undefined}
      data-fill={fill || answer ? "" : undefined}
      data-scroll={overflows && !stacks ? "" : undefined}
      data-stack={overflows && stacks ? "" : undefined}
      data-size={size}
      data-wrap={wrap ? "" : undefined}
      onKeyDown={answer ? step : undefined}
      ref={ref}
      role={answer ? "radiogroup" : "tablist"}
      style={{"--catch-tabs-count": options.length, "--catch-tabs-index": index} as CSSProperties}
    >
      {sliding ? <span aria-hidden="true" className={styles.pill} /> : null}
      {options.map((item) => {
        const selected = item.value === active;
        const body = <>{item.label}{item.count != null ? <>{" "}<span className={styles.count}>{item.count}</span></> : null}</>;
        return item.href && !selected ? (
          <a
            aria-selected={false}
            className={styles.item}
            href={item.href}
            key={item.value}
            onClick={onChanged ? (event) => {
              if (event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
              event.preventDefault();
              onChanged(item.value);
            } : undefined}
            role="tab"
          >
            {body}
          </a>
        ) : (
          <button
            {...(answer ? {"aria-checked": selected, role: "radio"} : {"aria-selected": selected, role: "tab"})}
            className={styles.item}
            data-sliding={sliding ? "" : undefined}
            disabled={disabled}
            key={item.value}
            onClick={() => onChanged?.(item.value)}
            tabIndex={answer && !selected && (active !== null || item !== options[0]) ? -1 : undefined}
            type="button"
          >
            {body}
          </button>
        );
      })}
    </div>
  );
}
