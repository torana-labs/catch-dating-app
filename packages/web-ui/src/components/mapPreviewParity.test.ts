// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// The Flutter MapPreview is the reference (blueprint D11). These tests read its
// fallback so the web preview shows the same glyph, label and inset.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
const preview = read("../../../platform/lib/maps/map_preview.dart");
const icon = read("../../../catch_tokens/lib/src/primitives/catch_icon_size.dart");
const surface = read("../../../catch_ui/lib/src/primitives/catch_surface.dart");
const css = read("./MapPreview.module.css");
const ts = read("./MapPreview.tsx");

describe("MapPreview parity", () => {
  it("draws Flutter's fallback: a tile, a large ink3 glyph and the label under it", () => {
    expect(preview).toMatch(/return CatchSurface\(\s*padding: CatchSurfacePadding\.md,/);
    expect(surface).toMatch(/case CatchSurfaceBlock\.tile:[\s\S]*?fill: tokens\.tile,\s*radius: tileCorners,/);
    expect(surface).toMatch(/static BorderRadius tileCornersOf[\s\S]*?\? CatchRadius\.md\s*: CatchRadius\.lg,/);
    expect(css).toMatch(/border-radius: var\(--catch-radius-lg\);\s*background: var\(--catch-theme-tile\);/);
    expect(preview).toMatch(/CatchIcons\.map,\s*color: t\.ink3,\s*size: CatchIconSize\.lg/);
    const large = Number(icon.match(/static const double lg = ([\d.]+);/)?.[1]);
    expect(css).toContain(`width: ${large}px;\n  height: ${large}px;`);
    expect(css).toContain("stroke: var(--catch-theme-ink3);");
    expect(preview).toContain("gapH6,");
    expect(css).toContain("gap: var(--catch-space-micro6);");
    expect(surface).toContain("md(CatchSpacing.s4),");
    expect(css).toContain("padding: var(--catch-space-s4);");
    expect(preview).toMatch(/maxLines: 2,\s*align: TextAlign\.center,\s*variant: CatchTextVariant\.bodySmall,\s*tone: CatchTextTone\.secondary,/);
    expect(ts).toContain('tone="secondary" maxLines={2} align="center" variant="body-small"');
  });

  it("shows the map only for a coordinate and names it by the fallback label", () => {
    expect(preview).toContain("if (coordinate == null || !enableNetworkTiles)");
    expect(preview).toContain("label: fallbackLabel");
    expect(ts).toContain("coordinate != null && src ?");
    expect(ts).toContain("<img alt={label}");
  });
});
