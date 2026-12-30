// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";
import {activityArtworkPatterns, activityArtworkStrokeWidth, catchActivityKinds} from "./activityArtwork";

// The Flutter artwork is the reference (blueprint D11). These tests read its
// sources so the web artwork cannot drift from the painter it mirrors.
const read = (relative: string) =>
  fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");

const visualsDart = read("../../../../packages/catch_events/lib/parts/event_activity_visuals.dart");
const coverDart = read("../../../../packages/catch_ui/lib/src/components/catch_activity_cover.dart");
const artworkTs = read("./activityArtwork.ts");
const tokensCss = read("../../../web-config/generated/catch-tokens.css");

/** Numeric literals in a code block, ignoring comments and digits inside identifiers. */
function numericLiterals(code: string) {
  return [...code.replace(/\/\/.*$/gm, "").matchAll(/(?<![\w.])\d+(?:\.\d+)?(?![\w.])/g)].map((match) => Number(match[0])).sort((a, b) => a - b);
}

/** Splits a switch into its case blocks, keyed by the case label. */
function caseBlocks(code: string, label: RegExp) {
  const starts = [...code.matchAll(label)];
  return new Map(starts.map((match, index) => {
    const end = index + 1 < starts.length ? starts[index + 1].index : code.length;
    return [match[1], code.slice(match.index + match[0].length, end)] as const;
  }));
}

function cssToken(name: string) {
  return tokensCss.match(new RegExp(`${name}:\\s*([^;]+);`))?.[1].trim();
}

describe("activity artwork parity with the Flutter painter", () => {
  it("draws every Flutter activity kind with the pattern the app assigns it", () => {
    const dartMap = Object.fromEntries([...visualsDart.matchAll(
      /ActivityKind\.(\w+) => \(\s*label: [^,]+,\s*pattern: CatchActivityCoverVariant\.(\w+),/g,
    )].map((match) => [match[1], match[2]]));

    expect(catchActivityKinds).toEqual(Object.keys(dartMap));
    expect(activityArtworkPatterns).toEqual(dartMap);
  });

  it("uses the painter's geometry for each pattern", () => {
    const dartSwitch = coverDart.slice(coverDart.indexOf("switch (pattern)"), coverDart.indexOf("bool shouldRepaint"));
    const tsSwitch = artworkTs.slice(artworkTs.indexOf("switch (pattern)"), artworkTs.indexOf("return marks;"));
    const dartCases = caseBlocks(dartSwitch, /case CatchActivityCoverVariant\.(\w+):/g);
    const tsCases = caseBlocks(tsSwitch, /case "(\w+)":/g);

    expect([...tsCases.keys()].sort()).toEqual([...dartCases.keys()].sort());
    for (const [pattern, dartBlock] of dartCases) {
      expect(numericLiterals(tsCases.get(pattern)!), pattern).toEqual(numericLiterals(dartBlock));
    }
  });

  it("strokes and grades the ground as the painter does", () => {
    expect(coverDart).toMatch(new RegExp(`\\.\\.strokeWidth = ${String(activityArtworkStrokeWidth).replace(".", "\\.")}\\s`));
    expect(coverDart).toContain("stops: dense ? const [0, 0.6, 1] : null");
    expect(artworkTs).toContain('{offset: 0.6, color: "deep"}');
  });

  it("reads the same opacity tokens as the painter's defaults", () => {
    for (const [parameter, token] of [["patternOpacity", "activityArtworkPattern"], ["iconOpacity", "activityArtworkGlyph"]]) {
      expect(coverDart, parameter).toContain(`this.${parameter} = CatchOpacity.${token},`);
      expect(cssToken(`--catch-opacity-${token.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`)}`), token).toBeDefined();
    }
  });
});
