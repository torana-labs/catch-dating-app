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
const opacity = read("../../../catch_tokens/lib/src/semantic/catch_opacity.dart");
const css = read("./CatchIndexRow.module.css");
const ts = read("./CatchIndexRow.tsx");

describe("CatchIndexRow parity", () => {
  it("keeps the website's own browse row, and Flutter's lanes", () => {
    // The apps draw every row as the system row; the 66px browse row with its
    // own line is the website's alone.
    expect(css).toContain("min-height: 66px;");
    expect(css).toContain("border-bottom: var(--catch-stroke-hairline) solid var(--catch-theme-line);");
    expect(css).toContain("margin-inline-end: var(--catch-space-s4);");
    // In the apps the lead keeps a 12px lane before the copy, and an end 12px after it.
    // Only Host's Android rows widen the lead's lane, to 16px, as Android's own lists do.
    expect(row).toContain("leadGap: android ? CatchSpacing.s4 : CatchSpacing.s3,");
    expect(rowLayout).toContain("lead.size.width + _spec.leadGap");
    expect(row).toContain("endGap: CatchSpacing.s3,");
    expect(css).toContain("margin-inline-start: var(--catch-space-s3);");
  });

  it("stacks the subtitle and footer as Flutter does", () => {
    expect(row).toContain("padding: pad,");
    expect(rowLayout).toContain("contentHeight + pad * 2");
    expect(css).toContain(".row[data-stacked] { padding-block: var(--catch-space-s3); }");
    expect(row).toMatch(/spacing: CatchSpacing\.micro2,\s*children: \[\s*firstLine,/u);
    expect(ts).toContain('tone="secondary" maxLines={2} variant="body-small"');
    expect(css).toContain("gap: var(--catch-space-micro2);");
    // The footer spans the row under the end; the layout places it.
    expect(row).toContain("footer: foot,");
    expect(row).toContain("footerGap: CatchSpacing.micro6,");
    expect(css).toContain("margin-top: calc(var(--catch-space-micro6) - var(--catch-space-micro2));");
    expect(ts).toContain("system || titleVariant === undefined");
    expect(row).toContain("this.titleMaxLines = 1,");
    expect(ts).toContain("titleMaxLines = 1,");
  });

  it("draws a chosen row in a box white, 4 in from the box's sides, as Flutter does", () => {
    expect(row).toContain("selectedColor: selected ? t.nested : null,");
    expect(row).toContain("band.outsets - const EdgeInsets.all(CatchSpacing.s1)");
    expect(css).toContain('.row[data-density][data-on="tile"][aria-current] { background: var(--catch-theme-nested); }');
    // The box keeps 16 at its sides and the chosen row reaches 12 of them.
    const section = read("./CatchSection.module.css");
    expect(section).toContain('.section[data-container="tile"] > .list {\n  padding: var(--catch-space-s1) var(--catch-space-s4);');
    expect(section).toContain("--catch-row-inset: var(--catch-row-bleed, var(--catch-space-s3));");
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
