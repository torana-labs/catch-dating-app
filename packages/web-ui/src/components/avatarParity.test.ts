// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";
import {catchAvatarColorPalette, catchAvatarSizes} from "./CatchAvatar";
import {grounds} from "./palette";

// The Flutter CatchAvatar is the reference (blueprint D11). These tests read
// its sources so the web avatar keeps its scales, effects and grounds.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
const layout = read("../../../catch_tokens/lib/src/semantic/catch_layout.dart");
const ground = read("../../../catch_tokens/lib/src/semantic/catch_band_ground.dart");
const avatar = read("../../../catch_ui/lib/src/components/catch_avatar.dart");
const generated = read("../../../catch_tokens/lib/generated/catch_design_tokens.g.dart");
const css = read("./CatchAvatar.module.css");
const ts = read("./CatchAvatar.tsx");

const number = (source: string, name: string) => String(Number(source.match(new RegExp(`${name} = ([\\d.]+);`))?.[1]));

describe("CatchAvatar parity", () => {
  it("sizes initials by Flutter's scales", () => {
    expect(css).toContain(`calc(var(--catch-avatar-inner) * ${number(layout, "personAvatarInitialsScale")})`);
    expect(ts).toContain(`personInitialsScale = ${number(layout, "personAvatarInitialsScale")}`);
  });

  it("offers the same grounds and monogram recipe as Flutter", () => {
    const dartGrounds = [...ground.matchAll(/^ {2}(\w+)\(\n/gm)].map((match) => match[1]);
    expect(dartGrounds).toEqual([...grounds]);
    expect(avatar).toContain("const CatchAvatar.monogram(");
    expect(ts).toContain('recipe: "monogram"');
  });
});

const kebab = (name: string) => name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`);
const enumBody = (name: string) => avatar.match(new RegExp(`enum ${name} \\{([\\s\\S]*?)\\n\\}`))![1];

describe("CatchAvatar system parity", () => {
  it("has Flutter's sizes, from the same size and spacing tokens", () => {
    const dart = [...enumBody("CatchAvatarSize").matchAll(/^ {2}(\w+)\(GeneratedCatchSizeTokens\.(\w+), (?:CatchSpacing\.(\w+)|(\d+))\)/gm)]
      .map(([, size, extent, space, typed]) => ({size, extent, space, typed}));
    expect(dart.map(({size}) => size)).toEqual(Object.keys(catchAvatarSizes));
    for (const {size, extent, space, typed} of dart) {
      const web = catchAvatarSizes[size as keyof typeof catchAvatarSizes];
      expect(web.extent).toBe(Number(number(generated, extent)));
      expect(web.initials).toBe(Number(typed ?? number(generated, space)));
      // In a list the initials are as large as the button at the row's end.
      const initials = typed ? "typography-role-label-action-size" : `space-${space}`;
      expect(css).toContain(
        `.avatar[data-size="${size}"] { --catch-avatar-size: var(--catch-size-${kebab(extent)}); --catch-avatar-initials: var(--catch-${initials}); }`,
      );
    }
  });

  it("has Flutter's colours, palette order and fills", () => {
    // Ink is a color only the apps pick; the web takes every color from the name.
    const dartColors = enumBody("CatchAvatarColor").split(";")[0].split(",").map((color) => color.trim()).filter(Boolean);
    expect([...dartColors].sort()).toEqual(["ink", ...catchAvatarColorPalette].sort());
    const palette = avatar.match(/const palette = \[([^\]]+)\]/)![1].split(",").map((color) => color.trim());
    expect(palette).toEqual([...catchAvatarColorPalette]);
    const fills: Record<string, string> = {indigo: "var(--catch-theme-indigo)"};
    const inks: Record<string, string> = {indigo: "var(--catch-palette-black)"};
    expect(avatar).toContain("CatchAvatarColor.indigo => (t.indigo, CatchTokens.editorialBlack)");
    for (const color of catchAvatarColorPalette) {
      if (!(color in fills)) {
        expect(avatar).toMatch(new RegExp(`CatchAvatarColor\\.${color} => \\(\\s*CatchFormat\\.${color}\\.accent,\\s*CatchFormat\\.${color}\\.ink,?\\s*\\)`));
      }
      const fill = fills[color] ?? `var(--catch-format-${kebab(color)}-accent)`;
      const ink = inks[color] ?? `var(--catch-format-${kebab(color)}-ink)`;
      expect(css).toContain(`.system[data-color="${color}"] { background: ${fill}; color: ${ink}; }`);
    }
  });
});
