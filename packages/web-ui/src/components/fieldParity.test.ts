// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// The line under a field and its motion equal what Flutter's fields read
// (blueprint D11). The rest of the website's field is its own: Flutter draws
// its fields as boxes now.
const read = (relative: string) =>
  fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");

const fieldTokensDart = read("../../../catch_tokens/lib/src/components/catch_field_tokens.dart");
const fieldCss = read("./CatchField.module.css");

function dartConstant(source: string, name: string) {
  const match = source.match(new RegExp(`static const (?:double|Duration|Curve) ${name} =\\s*([^;]+);`));
  expect(match, `missing Dart constant ${name}`).not.toBeNull();
  return match![1].trim();
}

function cssValue(property: string, css = fieldCss) {
  const match = css.match(new RegExp(`${property}:\\s*([^;]+);`));
  expect(match, `missing CSS ${property}`).not.toBeNull();
  return match![1].replace(/\s+/g, " ").trim();
}

const spacingStep = (dartValue: string) => dartValue.replace(/^CatchSpacing\./, "");

describe("CatchField parity", () => {
  it("spaces its support line as CatchFieldTokens does", () => {
    const supportTop = spacingStep(dartConstant(fieldTokensDart, "supportingTopGap"));
    expect(fieldCss).toContain(`margin-top: var(--catch-space-${supportTop});`);
    const counterGap = spacingStep(dartConstant(fieldTokensDart, "supportingCounterGap"));
    expect(fieldCss).toContain(`gap: var(--catch-space-${counterGap});`);
  });

  it("animates with CatchFieldTokens motion", () => {
    const fast = dartConstant(fieldTokensDart, "fast").match(/milliseconds: (\d+)/)?.[1];
    expect(cssValue("--catch-field-motion-fast")).toBe(`${fast}ms`);
    const curve = dartConstant(fieldTokensDart, "curve").match(/Cubic\(([^)]+)\)/)?.[1];
    expect(cssValue("--catch-field-motion-curve")).toBe(
      `cubic-bezier(${curve!.split(",").map((value) => value.trim()).join(", ")})`,
    );
  });
});
