// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// Flutter's CatchSheet and CatchDock are the reference (blueprint D11). These
// tests read their sources so the web twins keep their geometry and copy roles.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
const sheet = read("../../../catch_ui/lib/src/components/catch_sheet_layout.dart");
const header = read("../../../catch_ui/lib/src/components/catch_sheet_header.dart");
// The web dock draws only its own utility and pane recipes; what both share is
// checked against Flutter's CatchDock.
const dock = read("../../../catch_ui/lib/src/components/catch_dock.dart");
const dockRow = read("../../../catch_ui/lib/src/components/catch_action_row.dart");
const layout = read("../../../catch_tokens/lib/src/semantic/catch_layout.dart");
const sheetCss = read("./CatchSheet.module.css");
const sheetTs = read("./CatchSheet.tsx");
const dockCss = read("./CatchDock.module.css");
const dockTs = read("./CatchDock.tsx");
const tokensCss = read("../../../web-config/generated/catch-tokens.css");

// Sizes are pixel literals in CSS; Flutter names them by spacing step.
const spacing = (step: string) => Number(tokensCss.match(new RegExp(`--catch-space-${step}:\\s*([\\d.]+)px`))?.[1]);

const layoutValue = (name: string) => layout.match(new RegExp(`${name} = ([^;]+);`))?.[1];

describe("CatchSheet parity", () => {
  it("keeps the radius, padding, grabber and header rhythm", () => {
    expect(sheet).toContain("corners = BorderRadius.vertical(\n    top: Radius.circular(CatchRadius.xl),\n  );");
    expect(sheetCss).toContain("border-radius: var(--catch-radius-xl) var(--catch-radius-xl) 0 0;");
    expect(layoutValue("sheetTopPadding")).toBe("CatchSpacing.s2");
    expect(layoutValue("sheetHorizontalPadding")).toBe("CatchSpacing.screenPx");
    expect(layoutValue("sheetBottomPadding")).toBe("CatchSpacing.s5");
    expect(layoutValue("sheetBottomSafeAreaGap")).toBe("CatchSpacing.s4");
    const bottom = "max(var(--catch-space-s5), calc(env(safe-area-inset-bottom) + var(--catch-space-s4)))";
    expect(sheetCss).toContain(`padding: var(--catch-space-s2) var(--catch-layout-page-gutter) ${bottom};`);
    expect(layoutValue("sheetGrabberWidth")).toBe("CatchSpacing.s10");
    expect(layoutValue("sheetGrabberHeight")).toBe("CatchSpacing.s1");
    expect(layoutValue("sheetGrabberBottomMargin")).toBe("CatchSpacing.s4");
    expect(sheetCss).toContain(`width: ${spacing("s10")}px;\n  height: ${spacing("s1")}px;\n  margin-bottom: var(--catch-space-s4);`);
    expect(layoutValue("sheetHeaderBodyGap")).toBe("CatchSpacing.s4");
    expect(sheetCss).toMatch(/\.header \{[^}]*margin-bottom: var\(--catch-space-s4\);/);
    expect(layoutValue("sheetViewportMaxHeightFraction")).toBe("0.9");
    expect(sheetCss).toContain("max-height: 90dvh;");
    expect(layoutValue("maxContentWidth")).toBe("600");
    expect(sheetCss).toContain("max-width: 600px;");
  });

  it("keeps the footer in view under a body that fades out above it", () => {
    expect(layoutValue("sheetFooterGap")).toBe("CatchSpacing.s4");
    expect(sheet).toContain("height: CatchLayout.sheetFooterGap,");
    expect(sheetCss).toMatch(/\.sheet\[data-footer\] \.scroll \{\s*padding-bottom: var\(--catch-space-s4\);\s*mask-image: linear-gradient\(to top, transparent, var\(--catch-palette-ink\) var\(--catch-space-s4\)\);/);
  });

  it("sets the header copy in Flutter's roles", () => {
    expect(header).toContain("variant: CatchTextVariant.titleBar,");
    expect(sheetTs).toContain('variant="title-bar"');
    expect(header).toMatch(/variant: CatchTextVariant\.bodySmall,\s+tone: CatchTextTone\.secondary,/);
    expect(sheetTs).toContain('tone="secondary" variant="body-small"');
    expect(header).toContain("spacing: CatchSpacing.micro2,");
    expect(sheetCss).toMatch(/\.header \{[^}]*gap: var\(--catch-space-micro2\);/);
  });
});

describe("CatchDock parity", () => {
  it("fills the row with the page's 48 tall button in the apps only", () => {
    const primary = dockRow.match(/class CatchPrimaryActionButton[\s\S]*/)?.[0] ?? "";
    expect(primary).toMatch(/_buttonOf\([\s\S]*\bfills: true,/);
    expect(dockRow).toContain("fullWidth: fills && !quiet,");
    expect(dockRow).not.toContain("size:");
    // The web dock has no one-action recipe: no web page sets it.
    expect(dockTs).not.toMatch(/"primaryContent"|"pageAction"|recipe: "primary"/);
  });

  it("draws no line in the apps, and the web's hairline in the line color", () => {
    expect(dock).not.toContain("BorderSide");
    expect(dockCss).toContain("border-top: var(--catch-stroke-hairline) solid var(--catch-theme-line);");
  });

  it("bounds the header and footer at a fifth of the screen at large text", () => {
    expect(dock).toContain("maxHeight: MediaQuery.sizeOf(context).height / 5,");
  });
});
