// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// One badge in the apps and on the web: the same size, text, tones and fills.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
const dart = read("../../../catch_ui/lib/src/components/catch_badge.dart");
const css = read("./CatchBadge.module.css");
const tsx = read("./CatchBadge.tsx");

const kebab = (name: string) => name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`);
const rule = (selector: string) => {
  const start = css.indexOf(`${selector} {`);
  expect(start, selector).toBeGreaterThanOrEqual(0);
  return css.slice(start, css.indexOf("}", start));
};

describe("CatchBadge parity", () => {
  it("has the same tones", () => {
    const tones = dart.match(/enum CatchBadgeTone \{([^}]+)\}/)![1].split(",").map((tone) => tone.trim());
    const web = tsx.match(/type CatchBadgeTone = ([^;]+);/)![1].split("|").map((tone) => tone.trim().replaceAll("\"", ""));
    expect(web).toEqual(tones);
  });

  it("is as tall, as wide around its label and as round", () => {
    expect(dart).toContain("minHeight: GeneratedCatchSizeTokens.badgeSm,");
    expect(dart).toMatch(/horizontal: CatchSpacing\.micro10,\s+vertical: CatchSpacing\.micro2,/);
    expect(dart).toContain("gap = CatchSpacing.s1;");
    const badge = rule(".badge[data-tone]");
    expect(badge).toContain("min-height: var(--catch-size-badge-sm);");
    expect(badge).toContain("padding: var(--catch-space-micro2) var(--catch-space-micro10);");
    expect(badge).toContain("gap: var(--catch-space-s1);");
    expect(badge).toContain("border-radius: var(--catch-radius-pill);");
    expect(tsx).toContain('variant="label-kicker"');
  });

  it("draws each tone in the same pair, with no outline", () => {
    const pairs = [...dart.matchAll(/CatchBadgeTone\.(\w+) => _BadgePalette\(t\.(tint\w+), t\.(deep\w+)\)/g)];
    expect(pairs.map(([, tone]) => tone)).toEqual(["success", "warning", "danger", "info", "social"]);
    for (const [, tone, fill, ink] of pairs) {
      const drawn = rule(`.badge[data-tone="${tone}"]`);
      expect(drawn).toContain(`background: var(--catch-theme-${kebab(fill)});`);
      expect(drawn).toContain(`color: var(--catch-theme-${kebab(ink)});`);
    }
    expect(css).not.toMatch(/box-shadow:|outline:/);
  });

  it("takes the neutral fill from what it sits on", () => {
    expect(rule(".badge[data-tone]")).toContain("background: var(--catch-neutral-fill, var(--catch-theme-tile));");
    expect(rule('.badge[data-tone="neutral"]:is([data-on="tile"], [data-on="night-tile"])')).toContain("background: var(--catch-theme-nested);");
    expect(rule('.badge[data-tone="neutral"][data-on="colour"]')).toContain("var(--catch-opacity-on-colour)");
  });
});
