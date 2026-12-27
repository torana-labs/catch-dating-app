// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";
import {catchIconGlyphs} from "../icons/catchIconGlyphs";
import {catchIconStrokeWidth} from "../icons/catchIconRoles";

// Both frameworks draw the roles in design/tokens/catch.icons.json.
const read = (relative: string) =>
  fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");

const catalog = JSON.parse(read("../../../../design/tokens/catch.icons.json"));

describe("icon catalog parity", () => {
  it("draws every catalog role at the catalog's stroke width", () => {
    expect(Object.keys(catchIconGlyphs).sort()).toEqual(Object.keys(catalog.roles).sort());
    expect(catchIconStrokeWidth).toBe(catalog.family.strokeWidth);
  });
});
