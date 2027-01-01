// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// The Flutter CatchButton is the reference (blueprint D11, D20). These tests
// read its sources so the web button cannot drift from its sizes, feedback or
// variants.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
// The button library and its parts: the values it takes, the room its words
// need, and the size and color tables.
const button =
  read("../../../catch_ui/lib/src/components/catch_button.dart") +
  read("../../../catch_ui/lib/src/components/catch_button_kinds.dart") +
  read("../../../catch_ui/lib/src/components/catch_button_measures.dart") +
  read("../../../catch_ui/lib/src/components/catch_button_specs.dart");
const tokens = read("../../../catch_tokens/lib/src/components/catch_button_tokens.dart");
const css = read("./CatchButton.module.css");
const border = read("../../../catch_tokens/lib/src/semantic/catch_border.dart");
const tokensCss = read("../../../web-config/generated/catch-tokens.css");
const ts = read("./CatchButton.tsx");

// Heights are the D20 sizes as pixel literals; Flutter names them by spacing step.
const spacingPx = (step: string) => Number(tokensCss.match(new RegExp(`--catch-space-${step}:\\s*([\\d.]+)px`))?.[1]);
const tokenSpacing = (name: string) => tokens.match(new RegExp(`${name} = CatchSpacing\\.(\\w+);`))?.[1];
const tokenNumber = (name: string) => tokens.match(new RegExp(`${name} = ([\\d.]+);`))?.[1];
const enumValues = (name: string) =>
  button.match(new RegExp(`enum ${name} \\{([^}]+)\\}`))?.[1].split(",").map((value) => value.trim()).filter(Boolean);
const tsUnion = (name: string) =>
  ts.match(new RegExp(`export type ${name} = ([^;]+);`))?.[1].split("|").map((value) => value.trim().replace(/"/g, ""));

const webOnlyVariants = ["ghost", "accent"];

describe("CatchButton parity", () => {
  it("keeps Flutter's variant, size, mode, status, tone and emphasis values", () => {
    for (const name of ["CatchButtonVariant", "CatchButtonSize", "CatchButtonMode", "CatchButtonStatus", "CatchButtonTone", "CatchButtonEmphasis"]) {
      // The web leads with the system's ghost and accent until the Dart port adds them.
      const web = name === "CatchButtonVariant" ? tsUnion(name)?.filter((value) => !webOnlyVariants.includes(value)) : tsUnion(name);
      expect(web, name).toEqual(enumValues(name));
    }
  });

  it("draws the canvas pill (D26) and Flutter's size table: sm 32, md 40, lg 48 by default", () => {
    expect(tokens).toContain("radius = CatchRadius.button");
    expect(css).toContain("border-radius: var(--catch-radius-button)");
    const sizes = {sm: ["small", "s8", "s3"], md: ["medium", "s10", "s4"], lg: ["large", "s12", "s5"]} as const;
    for (const [size, [name, height, padding]] of Object.entries(sizes)) {
      expect(button).toMatch(new RegExp(`CatchButtonSize\\.${size} => const _ButtonSizeSpec\\(\\s*height: CatchButtonTokens\\.${name}Height,\\s*padding: CatchButtonTokens\\.${name}PaddingX`));
      expect(tokenSpacing(`${name}Height`)).toBe(height);
      expect(tokenSpacing(`${name}PaddingX`)).toBe(padding);
    }
    const height = (name: string) => spacingPx(tokenSpacing(`${name}Height`) ?? "");
    expect([height("small"), height("medium"), height("large")]).toEqual([32, 40, 48]);
    expect(css).toContain(`--catch-button-height: ${height("large")}px;\n  --catch-button-pad: var(--catch-space-s5);`);
    expect(css).toMatch(new RegExp(`\\[data-size="md"\\] \\{\\s*--catch-button-height: ${height("medium")}px;\\s*--catch-button-pad: var\\(--catch-space-s4\\);`));
    // A surface such as the site header may set its own small size; Flutter's is the fallback.
    expect(css).toMatch(new RegExp(`\\[data-size="sm"\\] \\{\\s*--catch-button-height: var\\(--catch-button-sm-height, ${height("small")}px\\);\\s*--catch-button-pad: var\\(--catch-button-sm-pad, var\\(--catch-space-s3\\)\\);\\s*font-size: var\\(--catch-button-sm-size, var\\(--catch-typography-web-context-size\\)\\);`));
    expect(button).toContain("this.size = CatchButtonSize.lg,");
    expect(ts).toContain('size = rowEnd ? "sm" : props.size ?? "lg";');
    expect(button).toContain("CatchTextStyles.bodyS(context).copyWith(fontWeight: FontWeight.w600)");
  });

  it("lets a long label come to 12 of the edge of a button that fills its width", () => {
    expect(button).toMatch(/_leastPadding =>[^;]*\bfullWidth\s*\? math\.min\(_spec\.padding, CatchButtonTokens\.leastPaddingX\)/);
    const least = tokenSpacing("leastPaddingX") ?? "";
    expect(spacingPx(least)).toBe(12);
    expect(css.match(/\.button\[data-full-width\] \{([^}]+)\}/)?.[1]).toContain(`padding-inline: var(--catch-space-${least});`);
  });

  it("starts a quiet button's words where the content starts, with the tint 8 past them", () => {
    const bare = css.match(/\.button\[data-bare\] \{([^}]+)\}/)?.[1] ?? "";
    expect(spacingPx("s2")).toBe(8);
    expect(bare).toContain("--catch-button-pad: var(--catch-space-s2);");
    expect(bare).toContain("margin-inline: calc(-1 * (var(--catch-space-s2) + var(--catch-stroke-control)));");
    // And 16 from the button beside it, whatever smaller gap the row asks for.
    expect(spacingPx("s4")).toBe(16);
    expect(read("./CatchStack.module.css")).toMatch(/:has\(> \[data-bare\] \+ \[data-recipe\], > \[data-recipe\] \+ \[data-bare\]\) \{\s*column-gap: var\(--catch-space-s4\);/);
  });

  it("never lets a full row squeeze a button under its longest word", () => {
    // A minimum width of the button's own replaces the browser's, which is the word.
    expect(css.match(/^\.button \{([^}]+)\}/m)?.[1]).not.toContain("min-width");
  });

  it("is CatchButton.row at the end of a row: 36 on the tile's grey, or the white of a box in a box", () => {
    expect(button).toMatch(/static const _ButtonSizeSpec row = _ButtonSizeSpec\(\s*height: CatchButtonTokens\.rowHeight,\s*padding: CatchButtonTokens\.rowPaddingX,\s*textStyle: _rowLabel,\s*paddingY: CatchSpacing\.s1,/);
    expect(button).toMatch(/_rowLabel\(BuildContext context\) =>\s*CatchTextVariant\.labelAction\.style/);
    expect([tokenSpacing("rowHeight"), tokenSpacing("rowPaddingX")]).toEqual(["s9", "micro14"]);
    const row = css.match(/\.button\[data-place="row"\] \{([^}]+)\}/)?.[1] ?? "";
    expect(row).toContain(`--catch-button-height: ${spacingPx("s9")}px;`);
    expect(row).toContain("--catch-button-pad: var(--catch-space-micro14);");
    expect(row).toContain("padding-block: var(--catch-space-s1);");
    expect(row).toContain("font-size: var(--catch-typography-role-label-action-size);");
    const palette = button.match(/factory _ButtonPalette\.row\(([\s\S]*?)\n      \);/)?.[1] ?? "";
    expect(palette).toContain("CatchGround.ground || CatchGround.nested => t.tile");
    expect(palette).toContain("CatchGround.nightTile => t.nested");
    expect(css).toMatch(/\[data-place="row"\]\[data-variant="secondary"\] \{\s*--catch-button-bg: var\(--catch-theme-tile\);\s*--catch-button-fg: var\(--catch-theme-ink\);\s*--catch-button-border: transparent;/);
    expect(css).toMatch(/\[data-variant="secondary"\]:not\(\[data-on="ground"\], \[data-on="nested"\]\) \{\s*--catch-button-bg: var\(--catch-theme-nested\);/);
  });

  it("uses Flutter's feedback overlays, press scale and disabled opacity", () => {
    expect(css).toContain(`--catch-button-overlay: ${tokenNumber("hoverFilledAlpha")};`);
    expect(css).toContain(`--catch-button-overlay: ${tokenNumber("hoverOutlineAlpha")};`);
    expect(css).toContain(`opacity: ${tokenNumber("pressedAlpha")};`);
    expect(css).toContain(`transform: scale(${tokenNumber("pressedScale")});`);
    expect(css).toContain(`opacity: ${tokenNumber("disabledOpacity")};`);
    expect(tokens).toContain("focusRingOffset = CatchSpacing.micro2");
    expect(css).toContain("outline-offset: var(--catch-space-micro2);");
  });

  it("draws the outline in Flutter's control border role on light and dark", () => {
    const control = border.match(/static Color _controlColor\(CatchTokens tokens\) \{([\s\S]*?)\n  \}/)?.[1] ?? "";
    expect(control).toContain("if (isDark) return tokens.ink3;");
    expect(control).toContain("return Color.lerp(tokens.ink3, tokens.ink, 0.10)!;");
    const light = "--catch-button-line: color-mix(in srgb, var(--catch-theme-ink3) 90%, var(--catch-theme-ink));";
    expect(css).toContain(light);
    expect(css).toContain(':where([data-catch-theme="dark"]) .button { --catch-button-line: var(--catch-theme-ink3); }');
    expect(css).toMatch(/:where\(\[data-catch-theme="dark"\] \[data-catch-theme="light"\]\) \.button \{\s*--catch-button-line: color-mix\(in srgb, var\(--catch-theme-ink3\) 90%, var\(--catch-theme-ink\)\);/);
  });
});
