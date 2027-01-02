// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

const read = (p: string) => fs.readFileSync(fileURLToPath(new URL(p, import.meta.url)), "utf8");
const generated = read("../../../web-config/generated/catch-tokens.css");
type RGB = number[];
function token(name: string): RGB {
  const value = generated.match(new RegExp(`--catch-${name}: #([a-f0-9]{6});`, "i"))?.[1];
  if (!value) throw new Error(`Missing opaque token ${name}`);
  return [0, 2, 4].map((i) => parseInt(value.slice(i, i + 2), 16) / 255);
}
const onColour = Number(generated.match(/--catch-opacity-on-colour: ([\d.]+);/)![1]);
const mix = (front: RGB, back: RGB, alpha: number): RGB => front.map((c, i) => c * alpha + back[i] * (1 - alpha));
function contrast(a: RGB, b: RGB) {
  const luminance = (rgb: RGB) => rgb.map((v) => v <= 0.04045 ? v / 12.92 : ((v + 0.055) / 1.055) ** 2.4)
    .reduce((sum, v, i) => sum + v * [0.2126, 0.7152, 0.0722][i], 0);
  const [lo, hi] = [luminance(a), luminance(b)].sort((x, y) => x - y);
  return (hi + 0.05) / (lo + 0.05);
}
// The system's status pairs (D22): a pale tint under its deep ink.
const tinted: Record<string, [ink: string, fill: string]> = {
  success: ["deep-mint", "tint-mint"],
  warning: ["deep-yellow", "tint-yellow"],
  danger: ["deep-coral", "tint-coral"],
  info: ["deep-indigo", "tint-indigo"],
  social: ["deep-pink", "tint-pink"],
};

describe("CatchBadge AA small text", () => {
  it("keeps the self-tinted fills the tints replaced as a negative control", () => {
    const paper = token("palette-paper");
    for (const role of ["deep-mint", "deep-yellow", "deep-coral"]) {
      const ink = token(`color-light-${role}`);
      expect(contrast(ink, mix(ink, paper, 0.12)), `self-tinted ${role}`).toBeLessThan(4.5);
    }
    expect(contrast(token("color-light-ink3"), token("color-light-tile")), "ink3 on a tile").toBeLessThan(4.5);
    expect(contrast([0, 0, 0], [1, 1, 1])).toBeCloseTo(21, 8);
  });

  it("measures every tone in both themes", () => {
    for (const theme of ["light", "dark"]) {
      for (const [tone, [ink, fill]] of Object.entries(tinted)) {
        expect(contrast(token(`color-${theme}-${ink}`), token(`color-${theme}-${fill}`)), `${theme} ${tone}`).toBeGreaterThanOrEqual(4.5);
      }
    }
  });

  it("measures the neutral badge on everything it sits on", () => {
    for (const theme of ["light", "dark"]) {
      const ink = token(`color-${theme}-ink2`);
      expect(contrast(ink, token(`color-${theme}-tile`)), `${theme} on the page`).toBeGreaterThanOrEqual(4.5);
      expect(contrast(ink, token(`color-${theme}-nested`)), `${theme} in a grey box`).toBeGreaterThanOrEqual(4.5);
    }
    for (const format of ["run", "dinner", "games", "courts", "nights-out"]) {
      const wash = mix(token("palette-white"), token(`format-${format}-accent`), onColour);
      expect(contrast(token("color-light-on-format"), wash), format).toBeGreaterThanOrEqual(4.5);
    }
  });
});
