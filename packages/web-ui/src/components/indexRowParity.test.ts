// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// The Flutter CatchIndexRow is the reference (blueprint D11). These tests read
// its sources so the web row keeps its height, lanes, copy and feedback.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
const row = read("../../../catch_ui/lib/src/components/catch_index_row.dart");
// The row hands its padding and lanes to this layout, which places the parts.
const rowLayout = read("../../../catch_ui/lib/src/components/catch_row_end_layout.dart");
const layout = read("../../../catch_tokens/lib/src/semantic/catch_layout.dart");
const opacity = read("../../../catch_tokens/lib/src/semantic/catch_opacity.dart");
const css = read("./CatchIndexRow.module.css");
const ts = read("./CatchIndexRow.tsx");

describe("CatchIndexRow parity", () => {
  it("keeps Flutter's minimum height, hairline and lanes", () => {
    const height = layout.match(/eventTypeIndexRowHeight = ([\d.]+);/)?.[1];
    expect(css).toContain(`min-height: ${Number(height)}px;`);
    expect(row).toContain("minHeight: system ? 0 : CatchLayout.eventTypeIndexRowHeight,");
    expect(row).toContain("border: system ? null : Border(bottom: BorderSide(color: t.line)),");
    expect(css).toContain("border-bottom: var(--catch-stroke-hairline) solid var(--catch-theme-line);");
    // The lead keeps its 12px (system) or 16px lane before the copy.
    expect(row).toContain("leadGap: system ? CatchSpacing.s3 : CatchSpacing.s4,");
    expect(rowLayout).toContain("lead.size.width + _spec.leadGap");
    expect(css).toContain("margin-inline-end: var(--catch-space-s4);");
    // The value, trailing control and chevron share one end lane 12px after the copy.
    // Flutter's 8px step is only for an edge after a side part, already 12px from the copy.
    expect(row).toMatch(/if \(edge\.isNotEmpty && !onTitle\) \.\.\.\[\s*if \(side == null\) gapW12 else gapW8,/u);
    expect(row).toContain("endGap: CatchSpacing.s3,");
    expect(row).toMatch(/final edge = <Widget>\[\s*if \(side != valueStack\) \?valueStack,[\s\S]*?CatchIcons\.disclosure/u);
    expect(css).toContain("margin-inline-start: var(--catch-space-s3);");
  });

  it("stacks the subtitle and footer as Flutter does", () => {
    expect(row).toMatch(/: stacked\s*\? CatchSpacing\.s3\s*: 0\.0;/u);
    expect(row).toContain("padding: pad,");
    expect(rowLayout).toContain("contentHeight + pad * 2");
    expect(css).toContain(".row[data-stacked] { padding-block: var(--catch-space-s3); }");
    expect(row).toContain("final lineGap = system ? gapH3 : gapH2;");
    expect(row).toMatch(/else\s*Text\(\s*subtitleText,\s*maxLines: largeText \? null : 2,/);
    expect(row).toContain("CatchTextStyles.supporting(context, color: t.ink2)");
    expect(ts).toContain('tone="secondary" maxLines={2} variant="body-small"');
    expect(css).toContain("gap: var(--catch-space-micro2);");
    // The footer spans the row under the end; the layout places it.
    expect(row).toContain("footer: foot,");
    expect(row).toContain("footerGap: CatchSpacing.micro6,");
    expect(css).toContain("margin-top: calc(var(--catch-space-micro6) - var(--catch-space-micro2));");
    expect(row).toContain("final base = CatchTextVariant.titleRow.style(sizeClass);");
    expect(row).toMatch(/titleStyle \?\?\s*switch \(emphasis\) \{\s*CatchIndexRowEmphasis\.regular => base,/u);
    expect(ts).toContain("system || titleVariant === undefined");
    expect(row).toContain("this.titleMaxLines = 1,");
    expect(ts).toContain("titleMaxLines = 1,");
  });

  it("draws the design system's selected block, which Flutter only announces", () => {
    expect(row).toContain("selected: selected,");
    expect(css).toMatch(/\.row\[aria-current\] \{[^}]*background: var\(--catch-theme-bg\);/);
    expect(css).toMatch(/\.row\[aria-current\] \{[^}]*--catch-row-radius: var\(--catch-radius-md\);/);
    expect(css).toContain("margin-inline: calc(-1 * var(--catch-row-inset, 0px));");
  });

  it("uses CatchRowPressSurface's overlays", () => {
    expect(opacity).toMatch(/controlOverlayPressed = 0\.08;/);
    expect(css).toContain(":active::after { opacity: 0.08; }");
    expect(css).toContain(":hover::after { opacity: var(--catch-opacity-control-overlay-hover); }");
  });
});
