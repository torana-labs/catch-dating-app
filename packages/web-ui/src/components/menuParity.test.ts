// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// Flutter's CatchMenu and CatchMenuRow are the reference (blueprint D11). These
// tests read their sources so the web menu keeps their geometry and roles.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
const menu = read("../../../catch_ui/lib/src/components/catch_menu.dart");
const row = read("../../../catch_ui/lib/src/components/catch_menu_row.dart");
const layout = read("../../../catch_tokens/lib/src/semantic/catch_layout.dart");
const css = read("./CatchMenu.module.css");
const ts = read("./CatchMenu.tsx");
const placement = read("./catchAnchoredPlacement.ts");

const layoutNumber = (name: string) => Number(layout.match(new RegExp(`${name} = ([\\d.]+);`))?.[1]);

describe("CatchMenu parity", () => {
  it("keeps the row height, padding, gap, icon and check sizes", () => {
    expect(css).toContain(`min-height: ${layoutNumber("menuRowMinHeight")}px;`);
    expect(layoutNumber("menuRowVerticalPadding")).toBe(10);
    expect(row).toContain("horizontal: _sheet ? 0 : CatchSpacing.micro14");
    expect(css).toContain("padding: var(--catch-space-micro10) var(--catch-space-micro14);");
    expect(layoutNumber("menuRowGap")).toBe(12);
    expect(css).toContain("gap: var(--catch-space-s3);");
    const icon = layoutNumber("menuRowIconSize");
    expect(css).toContain(`width: ${icon}px;\n  height: ${icon}px;\n  color: var(--catch-theme-ink2);`);
    const check = layoutNumber("menuRowCheckSize");
    expect(css).toContain(`width: ${check}px;\n  height: ${check}px;\n  color: var(--catch-theme-ink);`);
  });

  it("sets the copy in Flutter's roles and colours", () => {
    expect(row).toContain("variant: CatchTextVariant.bodyInput,");
    expect(ts).toContain('variant="body-input"');
    expect(row).toContain("const SizedBox(height: CatchSpacing.micro2)");
    expect(css).toContain("gap: var(--catch-space-micro2);");
    expect(row).toContain("variant: CatchTextVariant.bodyMeta,");
    expect(ts).toContain('tone="secondary" maxLines={2} variant="body-meta"');
    expect(row).toContain("if (!item.enabled) return CatchTextTone.tertiary;");
    expect(css).toContain(".row:disabled { color: var(--catch-theme-ink3); cursor: default; }");
    expect(row).toContain("item.danger ? CatchTextTone.danger : CatchTextTone.primary");
    expect(css).toContain(".row[data-danger] { color: var(--catch-theme-danger); }");
  });

  it("draws Flutter's floating panel inside the viewport inset", () => {
    expect(menu).toContain("radius: CatchRadius.xl,");
    expect(css).toContain("border-radius: var(--catch-radius-xl);");
    // A shadow lifts it, not an outline; at night it is lighter than the page.
    expect(menu).toContain("emphasis: CatchSurfaceEmphasis.floating,");
    expect(menu).toContain("backgroundColor: CatchTokens.of(context).raised,");
    const panel = css.match(/^\.panel \{([^}]*)\}/m)?.[1] ?? "";
    expect(panel).toContain("background: var(--catch-theme-raised);");
    expect(panel).toContain("box-shadow: var(--catch-elevation-overlay);");
    expect(panel).not.toContain("border:");
    expect(layout).toContain("menuViewportInset = CatchSpacing.s4");
    expect(placement).toContain("export const catchAnchoredViewportInset = 16;");
    expect(ts).toContain("catchAnchoredPlacement(rect,");
    expect(css).toContain("max-height: calc(100dvh - 32px);");
  });
});
