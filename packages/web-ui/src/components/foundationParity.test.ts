// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// The Flutter implementation is the reference (blueprint D11). These tests
// read its sources so a web role cannot drift from the Flutter role it names.
const read = (relative: string) =>
  fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");

const gapsDart = read("../../../catch_tokens/lib/src/semantic/catch_gaps.dart");
const generatedTokensDart = read("../../../catch_tokens/lib/generated/catch_design_tokens.g.dart");
const generatedTokensCss = read("../../../web-config/generated/catch-tokens.css");

const kebab = (name: string) => name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`);

describe("CatchGaps parity", () => {
  // CatchGaps names each role after the generated gap token it reads; the web
  // reads the same generated values as --catch-gap-*.
  const roles = [...gapsDart.matchAll(/static const double (\w+) =\s*GeneratedCatchGapTokens\.(\w+);/g)]
    .map((match) => {
      expect(match[2], `CatchGaps.${match[1]} reads another token`).toBe(match[1]);
      return match[1];
    })
    .sort();
  const generatedClass = generatedTokensDart.match(
    /abstract final class GeneratedCatchGapTokens \{([^}]*)\}/,
  )?.[1] ?? "";
  const generatedValues = Object.fromEntries(
    [...generatedClass.matchAll(/static const double (\w+) = ([\d.]+);/g)]
      .map((match) => [match[1], Number(match[2])]),
  );

  it("generates every Flutter gap role for the web with the Flutter value", () => {
    expect(roles.length).toBeGreaterThan(0);
    expect(Object.keys(generatedValues).sort()).toEqual(roles);
    for (const role of roles) {
      expect(generatedTokensCss, role)
        .toContain(`--catch-gap-${kebab(role)}: ${generatedValues[role]}px;`);
    }
  });
});
