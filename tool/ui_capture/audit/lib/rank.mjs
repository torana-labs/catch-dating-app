// Per-screen problems and points, ported from the prototype's rank.py (its
// drawing comparisons are left out: the audit has no drawings). A screen's
// own problems and its text-fit problems carry points; kit-wide findings,
// the same piece misbehaving wherever it is used, carry none, because one
// kit fix clears them on every screen. Which checks count where, and their
// points, come from the rules file's `ranking` section.
import {pyRound} from "./score.mjs";

const plural = (n, one, many) => (n === 1 ? one : many);

function matches(rule, x) {
  if (rule.pieces && !rule.pieces.includes(x.piece)) return false;
  if (rule.variants && !rule.variants.includes(x.variant)) return false;
  if (rule.min !== undefined && !(x.value >= rule.min)) return false;
  if (rule.max !== undefined && !(x.value <= rule.max)) return false;
  return true;
}

/**
 * The screen's own problems from one variant's findings, as rank.py words
 * them. Returns [{check, points, text, rects}].
 */
export function screenIssues(findings, pageWidth, rules) {
  const issues = [];
  const R = rules.ranking.screen;
  for (const rule of R) {
    if (rule.maxPageWidth !== undefined && pageWidth > rule.maxPageWidth) continue;
    const xs = (findings[rule.check] ?? []).filter(x => matches(rule, x));
    if (!xs.length) continue;
    const rects = xs.flatMap(x => x.rects ?? (x.r ? [x.r] : []));
    const add = (text, sub = rects) => issues.push({check: rule.check, points: rule.points ?? 0, text, rects: sub});
    switch (rule.check) {
      case "primaryScreen":
        add(`${xs[0].value} filled main buttons are on screen at once; the rule allows one per block.`);
        break;
      case "primary2":
        add(`${xs.length === 1 ? "Two or more" : xs.length + " sets of"} filled main buttons sit in one block (${xs[0].piece}).`);
        break;
      case "spot2":
        add(`${xs[0].value} spotlight blocks are on screen at once; the rule allows one.`);
        break;
      case "gap": {
        const values = [...new Set(xs.map(x => x.value))].sort((a, b) => a - b).slice(0, 3);
        add(`Space between sections is ${values.join(", ")} instead of ${rules.sections.gap} in ${xs.length} ${plural(xs.length, "place", "places")}.`);
        break;
      }
      case "edge":
        add(`A section starts ${xs[0].value} from the page edge instead of ${rules.sections.pageEdge}.`);
        break;
      case "badgeSentence":
        add(`${xs.length} ${plural(xs.length, "badge holds", "badges hold")} a date, time or sentence (for example “${xs[0].label}”); badges are for a short fixed state.`);
        break;
      case "looseRow":
        add(`${xs.length === 1 ? "A row sits" : `${xs.length} rows sit`} on the page outside a box (starting “${xs[0].label ?? ""}”).`);
        break;
      case "listInTile":
        add(`A list of ${xs[0].value} rows sits inside a tile (starting “${(xs[0].label ?? "").split(" | ")[0]}”).`);
        break;
      case "repeat":
        for (const x of xs) {
          add(x.kind === "record" ?
            `“${x.label}” is on the screen twice, with the same name and date.` :
            `“${x.label}” is shown ${x.value} times; a ${x.kind === "date" ? "date" : "name or place"} is shown once.`, x.rects);
        }
        break;
      case "outline":
        add(`${xs.length} outlined ${plural(xs.length, "box", "boxes")} (${[...new Set(xs.map(x => x.piece))].join(", ")}) ${plural(xs.length, "is", "are")} not a control.`);
        break;
      case "size": {
        // One problem per (size, variant), as rank.py does.
        const groups = new Map();
        for (const x of xs) {
          const key = `${x.value}|${x.variant}`;
          if (!groups.has(key)) groups.set(key, []);
          groups.get(key).push(x);
        }
        for (const g of groups.values()) {
          add(`${g.length} text ${plural(g.length, "run", "runs")} at ${g[0].value} pt (${g[0].variant}), a size the rules do not have.`, g.map(x => x.r).filter(Boolean));
        }
        break;
      }
      default:
        add(`${xs.length} ${rule.check} ${plural(xs.length, "finding", "findings")}.`);
    }
  }
  return issues;
}

/**
 * Kit-wide findings on one screen, each with a stable key (check, piece,
 * value) so the report can list it once with the screens it appears on.
 */
export function kitFindings(findings, rules) {
  const out = [];
  for (const rule of rules.ranking.kit) {
    const xs = (findings[rule.check] ?? []).filter(x => matches(rule, x));
    if (!xs.length) continue;
    const groups = new Map();
    for (const x of xs) {
      const key = `${rule.check}|${x.piece}|${x.value}`;
      if (!groups.has(key)) groups.set(key, []);
      groups.get(key).push(x);
    }
    for (const [key, g] of groups) {
      out.push({key, check: rule.check, piece: g[0].piece, value: g[0].value, count: g.length, text: kitText(rule.check, g[0], rules)});
    }
  }
  return out;
}

function kitText(check, x, rules) {
  const h = rules.heights;
  switch (check) {
    case "bar20": return `Top bar titles are ${x.value} pt; the rules say ${rules.text.barTitleSizes.join(" or ")}.`;
    case "brandFont": return `${x.piece} text at ${x.value} pt is in the brand font; the brand font is for ${rules.brandFont.allowedBars.join(" and ")} screens${rules.brandFont.allowedOwners.length ? " and inside " + rules.brandFont.allowedOwners.join(", ") : ""} only.`;
    case "btnH": return `Buttons${x.size ? " (size " + x.size + ")" : ""} are ${x.value} tall; the rules allow ${h.button.allowed.join(", ")}.`;
    case "chipH": return `Chips${x.size ? " (size " + x.size + ")" : ""} are ${x.value} tall; the rules say ${h.chip.allowed.join(" or ")}.`;
    case "badgeH": return `Badges${x.size ? " (size " + x.size + ")" : ""} are ${x.value} tall; the rules say ${h.badge.allowed.join(" or ")}.`;
    case "corner": return `${x.piece} has ${pyRound(x.value, 1)} corners; the rules allow ${rules.corners.allowed.join(", ")} or a pill.`;
    case "weight": return `${x.piece === "" ? "Text" : x.piece} uses weight ${x.value}; the rules allow ${rules.text.weights.join(", ")}.`;
    case "outline": return `${x.piece} has an outline; outlines are for controls.`;
    case "shadow": return `${x.piece} casts a shadow; only floating pieces should.`;
    default: return `${check}: ${x.piece} ${x.value}`;
  }
}


/** Deduplicated text-fit findings: the same text at the same rect once. */
export function dedupeFit(fit) {
  const seen = new Set();
  const keep = list => (list ?? []).filter(x => {
    const key = JSON.stringify([x.kind, x.r, x.t]);
    if (seen.has(key)) return false;
    seen.add(key);
    return true;
  });
  return {cut: keep(fit?.cut), broken: keep(fit?.broken), errors: keep(fit?.errors)};
}

/**
 * Text-fit problems, as rank.py scores them: the primary width (390, or a
 * wide entry's own size) counts first; the narrow width only when the
 * primary is clean. Layout overflow errors add their own points.
 */
export function fitIssues({primary, primaryLabel, narrow, narrowLabel}, rules) {
  const fr = rules.ranking.fit;
  const issues = [];
  const count = fit => (fit ? fit.cut.length + fit.broken.length : 0);
  const rects = fit => (fit ? [...fit.cut, ...fit.broken].map(x => x.r) : []);
  const n1 = count(primary);
  const n2 = count(narrow);
  const pts = (rule, n) => Math.min(rule.max, rule.base + Math.floor(n / rule.perFindings));
  if (n1) {
    issues.push({check: "fit", variant: primaryLabel, points: pts(fr.primary, n1), text: `${n1} text ${plural(n1, "run is", "runs are")} cut off or broken at ${primaryLabel === "wide" ? "its own size" : primaryLabel + " wide"}.`, rects: rects(primary)});
  } else if (n2) {
    issues.push({check: "fit", variant: narrowLabel, points: pts(fr.narrow, n2), text: `${n2} text ${plural(n2, "run is", "runs are")} cut off or broken at ${narrowLabel} wide.`, rects: rects(narrow)});
  }
  for (const [fit, label] of [[primary, primaryLabel], [narrow, narrowLabel]]) {
    const overflow = (fit?.errors ?? []).filter(e => e.kind === "overflow");
    if (overflow.length) {
      issues.push({check: "overflow", variant: label, points: fr.overflowPoints, text: `${overflow.length} layout ${plural(overflow.length, "overflow", "overflows")} at ${label === "wide" ? "its own size" : label + " wide"} (${overflow[0].t}).`, rects: overflow.map(e => e.r).filter(Boolean)});
    }
  }
  return issues;
}
