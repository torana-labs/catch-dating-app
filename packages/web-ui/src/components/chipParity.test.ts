// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";
const read = (path: string) => fs.readFileSync(fileURLToPath(new URL(path, import.meta.url)), "utf8");
const dart = read("../../../catch_ui/lib/src/components/catch_chip.dart");
const css = read("./CatchChip.module.css");
const ts = read("./CatchChip.tsx");
const buttonTokens = read("../../../catch_tokens/lib/src/components/catch_button_tokens.dart");
const layout = read("../../../catch_tokens/lib/src/semantic/catch_layout.dart");
const tokens = read("../../../web-config/generated/catch-tokens.css");
const opacity = read("../../../catch_tokens/lib/src/semantic/catch_opacity.dart");
function luminance(hex: string) {
  const channels = [0, 2, 4].map((offset) => parseInt(hex.slice(offset, offset + 2), 16) / 255)
    .map((v) => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4);
  return channels.reduce((sum, value, index) => sum + value * [0.2126, 0.7152, 0.0722][index], 0);
}
describe("CatchChip Dart parity", () => {
  it("has the constructor a web page uses as a recipe, and the choice recipe of its own", () => {
    for (const name of ["selectable", "removable"]) expect(dart).toContain(`const CatchChip.${name}(`);
    for (const name of ["selectable", "choice"]) expect(ts).toContain(`recipe: "${name}"`);
    // Apps only: no web page removes a chip or colors it by activity.
    expect(ts).not.toMatch(/onRemove|accent/);
    expect(ts).toContain('CatchChipMode = "single" | "multiple"');
  });
  it("uses the native text roles and token padding instead of surface typography", () => {
    expect(dart).toContain("CatchTextVariant.labelAction");
    expect(ts).toContain('variant="label-action"');
    expect(dart).toContain("horizontal: CatchButtonTokens.rowPaddingX");
    expect(dart).toContain("vertical: CatchSpacing.s1");
    expect(buttonTokens).toContain("rowPaddingX = CatchSpacing.micro14");
    expect(css).toContain("padding: var(--catch-space-s1) var(--catch-space-micro14)");
  });
  it("is as tall as the tools beside it, whichever way it is made", () => {
    expect(layout).toMatch(/chipContentMinHeight =\s*CatchButtonTokens\.rowHeight - CatchStroke\.hairline \* 2;/);
    expect(buttonTokens).toContain("rowHeight = CatchSpacing.s9");
    expect(tokens).toContain("--catch-space-s9: 36px;");
    expect(css).toContain("min-height: 36px;");
    expect(css).toMatch(/\.system \{[^}]*\n {2}height: 36px;/);
    expect(ts).not.toContain("data-size");
  });
  it("shows a choice by its fill alone: no tick and no shadow", () => {
    expect(dart).toContain("// no tick and no shadow.");
    expect(ts).not.toContain("data-check");
    expect(css.match(/\.chip\[data-selected\] \.surface \{([^}]*)\}/)?.[1]).not.toContain("box-shadow");
  });
  it("pins press scale, disabled opacity and feedback to the native recipe", () => {
    expect(dart).toContain("_pressedScale = 0.97"); expect(css).toContain("transform: scale(0.97)");
    expect(opacity).toContain("disabledControl = 0.40"); expect(css).toContain("opacity: var(--catch-locked-opacity, 0.40)");
    expect(opacity).toContain("controlOverlayPressed = 0.08"); expect(css).toContain("opacity: 0.08");
    expect(css).toContain("var(--catch-opacity-control-overlay-hover)");
    expect(css).toMatch(/prefers-reduced-motion: reduce[\s\S]*transition: none/);
  });
  it("requires 4.5:1 label contrast on every activity fill, the same in both themes", () => {
    const known = [...tokens.matchAll(/--catch-activity-([a-z-]+)-accent: #([A-Fa-f0-9]{6});/g)];
    expect(known).toHaveLength(16);
    const token = (name: string) => {
      const value = tokens.match(new RegExp(`--catch-${name}: #([A-Fa-f0-9]{6});`))?.[1];
      expect(value, name).toBeDefined(); return value!;
    };
    for (const [, name] of known) {
      const a = luminance("FFFFFF"), b = luminance(token(`activity-${name}-deep`));
      expect((Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05), name).toBeGreaterThanOrEqual(4.5);
    }
  });
});
