// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// The event page's parts (CAT-252) draw only with generated tokens, on the
// shared grounds.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8")
  .replace(/\/\*[\s\S]*?\*\//g, "");
const tokens = read("../../../web-config/generated/catch-tokens.css");
const declared = (css: string) => new Set([...css.matchAll(/(--catch-[\w-]+)\s*:/g)].map((match) => match[1]));
const known = new Set([...declared(tokens), ...declared(read("./grounds.module.css"))]);
const sheets = {CatchGroundCard: read("./CatchGroundCard.module.css")};

describe("Event page part tokens", () => {
  for (const [name, css] of Object.entries(sheets)) {
    it(`${name} reads only generated tokens on a shared ground, with no literal colour`, () => {
      const used = [...new Set([...css.matchAll(/var\((--catch-[\w-]+)/g)].map((match) => match[1]))];
      expect(used.filter((variable) => !known.has(variable))).toEqual([]);
      expect(css).not.toMatch(/#[0-9a-f]{3,8}\b|rgba?\(|hsla?\(/i);
      expect(css).toContain('composes: ground from "./grounds.module.css"');
      for (const query of css.matchAll(/@container\s+([\w-]+)\s*\(([^)]*)\)/g)) {
        expect(`${query[1]} ${query[2].trim()}`).toBe("catch-page width < 840px");
      }
    });
  }
});
