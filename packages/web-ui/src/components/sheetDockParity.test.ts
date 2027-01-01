// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// Flutter's CatchSheet and CatchDock are the reference (blueprint D11). These
// tests read their sources so the web twins keep their geometry and copy roles.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
const sheet = read("../../../catch_ui/lib/src/components/catch_sheet.dart");
const header = read("../../../catch_ui/lib/src/components/catch_sheet_header.dart");
// The web dock still draws the pre-redesign recipes until its port to the
// system placements; what both share is checked against Flutter's CatchDock.
const dock = read("../../../catch_ui/lib/src/components/catch_dock.dart");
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
    expect(sheet).toContain("_dockedCorners = BorderRadius.vertical(\n    top: Radius.circular(CatchRadius.xl),\n  );");
    expect(sheetCss).toContain("border-radius: var(--catch-radius-xl) var(--catch-radius-xl) 0 0;");
    expect(layoutValue("sheetTopPadding")).toBe("CatchSpacing.micro10");
    expect(layoutValue("sheetHorizontalPadding")).toBe("CatchSpacing.screenPx");
    expect(layoutValue("sheetBottomPadding")).toBe("26.0");
    expect(layoutValue("sheetBottomSafeAreaGap")).toBe("CatchSpacing.s4");
    expect(sheetCss).toContain("padding: var(--catch-space-micro10) var(--catch-layout-page-gutter) max(26px, calc(env(safe-area-inset-bottom) + var(--catch-space-s4)));");
    expect(layoutValue("sheetGrabberWidth")).toBe("CatchSpacing.s10");
    expect(layoutValue("sheetGrabberHeight")).toBe("CatchSpacing.s1");
    expect(layoutValue("sheetGrabberBottomMargin")).toBe("CatchSpacing.s4");
    expect(sheetCss).toContain(`width: ${spacing("s10")}px;\n  height: ${spacing("s1")}px;\n  margin-bottom: var(--catch-space-s4);`);
    expect(layoutValue("sheetHeaderBodyGap")).toBe("CatchSpacing.micro18");
    expect(sheetCss).toContain("margin-bottom: var(--catch-space-micro18);");
    expect(layoutValue("sheetHeaderGap")).toBe("CatchSpacing.s3");
    expect(layoutValue("sheetGlyphTileSize")).toBe("CatchSpacing.s11");
    expect(sheetCss).toContain(`width: ${spacing("s11")}px;`);
    expect(header).toContain("borderRadius: BorderRadius.circular(CatchRadius.sm)");
    expect(sheetCss).toContain("border-radius: var(--catch-radius-sm);");
    expect(layoutValue("sheetViewportMaxHeightFraction")).toBe("0.9");
    expect(sheetCss).toContain(".sheet[data-bounded] .surface { max-height: 90dvh; }");
    expect(layoutValue("maxContentWidth")).toBe("600");
    expect(sheetCss).toContain("max-width: 600px;");
    expect(sheet).toContain("if (footer != null && !pinFooter) ...[gapH16, footer]");
    expect(sheetCss).toContain(".footer { margin-top: var(--catch-space-s4); }");
  });

  it("sets the header copy in Flutter's roles", () => {
    expect(header).toContain("variant: CatchTextVariant.titleBar,");
    expect(sheetTs).toContain('variant="title-bar"');
    expect(header).toContain("variant: CatchTextVariant.bodySmall,\n                  tone: CatchTextTone.secondary,");
    expect(sheetTs).toContain('tone="secondary" variant="body-small"');
    expect(header).toContain("gapH2,");
    expect(sheetCss).toMatch(/\.heading \{[^}]*gap: var\(--catch-space-micro2\);/);
    expect(sheet).toContain("CatchButton.sheet(\n            label: _filterCloseLabel,");
    expect(sheetTs).toContain('recipe="sheet" role="dismiss"');
    expect(sheet).toContain("CatchBadge.functional(label: badge!, tone: badgeTone)");
    expect(sheetTs).toContain('<CatchBadge label={badge} recipe="functional" tone={badgeTone} />');
  });
});

describe("CatchDock parity", () => {
  it("keeps the large full-width primary and the line-coloured top hairline", () => {
    expect(dock).toContain("CatchButtonSize.lg");
    expect(dockTs).toContain('size="lg"');
    expect(dock).toContain("fullWidth: place != CatchDockPlacement.pane,");
    expect(dockTs).toContain("fullWidth");
    expect(dock).toContain("Border(top: BorderSide(color: tokens.line))");
    expect(dockCss).toContain("border-top: var(--catch-stroke-hairline) solid var(--catch-theme-line);");
  });

  it("bounds the header and footer at a fifth of the screen at large text", () => {
    expect(dock).toContain("maxHeight: MediaQuery.sizeOf(context).height / 5,");
  });
});
