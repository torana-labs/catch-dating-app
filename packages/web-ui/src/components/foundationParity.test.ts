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
const textStylesDart = read("../../../catch_ui/lib/src/foundations/catch_text_styles.dart");
const fontsDart = read("../../../catch_ui/lib/src/foundations/catch_fonts.dart");
const textVariantTs = read("./CatchLegacyText.tsx");
const textStoriesTs = read("./foundations.stories.tsx");
const textCss = read("./CatchLegacyText.module.css");

const kebab = (name: string) => name.replace(/[A-Z]/g, (letter) => `-${letter.toLowerCase()}`);

// Top-level CSS only: comments and at-rule blocks such as @container removed.
function topLevel(css: string) {
  return css.replace(/\/\*[\s\S]*?\*\//g, "").replace(/@[^{}]+\{(?:[^{}]*\{[^{}]*\})*[^{}]*\}/g, "");
}

function cssRule(css: string, selector: string) {
  const rules = [...topLevel(css).matchAll(/([^{}]+)\{([^{}]*)\}/g)]
    .filter((rule) => rule[1].split(",").map((value) => value.trim()).includes(selector));
  expect(rules.length, `missing or duplicate flat CSS rule ${selector}`).toBe(1);
  return `{${rules[0][2]}}`;
}

function declaration(rule: string, property: string) {
  const match = rule.match(new RegExp(`(?:^|[\\s{;])${property}:\\s*([^;]+);`));
  return match?.[1].replace(/\s+/g, " ").trim();
}

function selectorValues(css: string, attribute: string) {
  return [...topLevel(css).matchAll(new RegExp(`\\[data-${attribute}="([A-Za-z]+)"\\]`, "g"))]
    .map((match) => match[1]);
}

it("finds exact members of grouped parity selectors", () => {
  const css = ".target-extra { color: red; } /* roles */ .first, .target, .last { color: blue; }";
  for (const selector of [".first", ".target", ".last"]) {
    expect(declaration(cssRule(css, selector), "color")).toBe("blue");
  }
  expect(declaration(cssRule(css, ".target-extra"), "color")).toBe("red");
  expect(() => cssRule(css, ".missing")).toThrow();
  expect(() => cssRule(`${css} .target { color: green; }`, ".target")).toThrow();
});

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

describe("CatchTextStyles parity", () => {
  // Flutter's legacy text and its variant enum are deleted (P7); the web variants
  // still bind to the Flutter CatchTextStyles roles below.
  const union = textVariantTs.match(/export type CatchLegacyTextVariant =([^;]*);/)?.[1] ?? "";
  const values = [...union.matchAll(/"(\w+)"/g)].map((match) => match[1]);

  // Flutter names two of them for what they are used on; the web keeps its names
  // until its legacy text is deleted too.
  const flutterNames: Record<string, string> = {bodyLead: "bodyInput", sectionTitle: "cardTitle"};

  function roleBody(role: string) {
    const name = flutterNames[role] ?? role;
    const start = textStylesDart.indexOf(`static TextStyle ${name}(`);
    expect(start, `missing CatchTextStyles.${name}`).toBeGreaterThanOrEqual(0);
    const next = textStylesDart.indexOf("static ", start + 1);
    return textStylesDart.slice(start, next === -1 ? undefined : next);
  }

  function flutterRole(role: string): {profile: string; color: string; weight?: string} {
    const body = roleBody(role);
    const color = body.match(/CatchTokens\.of\(context\)\.(\w+)/)?.[1];
    const weight = body.match(/fontWeight: FontWeight\.w(\d+)/)?.[1];
    if (body.includes("_functionStrong14(")) {
      return {profile: "secondary", color: color ?? "ink", weight: "700"};
    }
    const profile = body.match(/CatchPlatformTokens\.typography\.(\w+)/)?.[1];
    if (profile) {
      expect(color, `${role} default color`).toBeDefined();
      return {profile, color: color!, weight};
    }
    const delegate = body.match(/=>\s*(\w+)\(\s*context/)?.[1];
    expect(delegate, `${role} resolves to no profile`).toBeDefined();
    const base = flutterRole(delegate!);
    return {profile: base.profile, color: color ?? base.color, weight: weight ?? base.weight};
  }

  // Each display name reads a typography.brand.display* token; these tests pin
  // it to the system type role it stands for (D22).
  const displaySteps: Record<string, string> = {xs: "displaySm", s: "displaySection", m: "displayTitle", xl: "displayXl"};
  const tokenValue = (name: string) => generatedTokensCss.match(new RegExp(`${name}: ([^;]+);`))?.[1];
  const displayWeight = textStylesDart.match(/_displayWeight = FontWeight\((\d+)\);/)?.[1];

  it("sets the display steps in Archivo at the Flutter width and weight", () => {
    expect(displayWeight).toBe("760");
    const rule = cssRule(textCss, '.text[data-variant^="display"]');
    const width = fontsDart.match(/static const double archivoWidth = (\d+);/)?.[1];
    expect(width).toBeDefined();
    expect(declaration(rule, "font-family")).toBe("var(--catch-font-voice), sans-serif");
    expect(declaration(rule, "font-stretch")).toBe(`${width}%`);
    expect(declaration(rule, "font-variation-settings")).toBe(`"wdth" ${width}`);
  });

  // D19 (blueprint): below 640px wide, displayXl renders two steps down.
  it("steps displayXl down two steps below 640px, as D19 specifies", () => {
    const block = textCss.replace(/\/\*[\s\S]*?\*\//g, "")
      .match(/@container catch-page \(width < 640px\) \{((?:[^{}]*\{[^{}]*\})*)[^{}]*\}/)?.[1];
    expect(block, "missing @container catch-page (width < 640px)").toBeDefined();
    const steps = {displayXl: "m"};
    const rules = [...block!.matchAll(/\.text\[data-variant="(\w+)"\]\s*\{([^{}]*)\}/g)];
    expect(rules.map((rule) => rule[1]).sort()).toEqual(Object.keys(steps).sort());
    for (const [, variant, body] of rules) {
      const token = `--catch-typography-brand-display-${steps[variant as keyof typeof steps]}`;
      const rule = `{${body}}`;
      for (const property of ["size", "line-height", "tracking"]) {
        expect(declaration(rule, `--catch-text-${property}`), `${variant} ${property}`)
          .toBe(`var(${token}-${property})`);
      }
    }
  });

  // The registry records the system roles since P2.1; coreLibraryParity pins those.
  it("styles exactly the TypeScript variants in CSS", () => {
    expect(values.length).toBeGreaterThan(0);
    expect(selectorValues(textCss, "variant").sort()).toEqual([...values].sort());
  });

  it("covers every variant in the preview", () => {
    const reactList = textStoriesTs.match(/const textVariants: readonly CatchLegacyTextVariant\[\] = \[([\s\S]*?)\];/)?.[1] ?? "";
    const reactPreview = [...reactList.matchAll(/"(\w+)"/g)].map((match) => match[1]);
    expect(reactPreview.sort()).toEqual([...values].sort());
  });

  it("binds each CatchLegacyText variant to its Flutter role's profile, weight and color", () => {
    const variants = selectorValues(textCss, "variant");
    expect(variants.length).toBeGreaterThan(0);
    for (const variant of variants) {
      const rule = cssRule(textCss, `.text[data-variant="${variant}"]`);
      if (variant.startsWith("display")) {
        const stepName = variant.slice("display".length).toLowerCase();
        const step = displaySteps[stepName];
        expect(step, `missing type role for ${variant}`).toBeDefined();
        const token = `--catch-typography-brand-display-${stepName}`;
        for (const property of ["size", "line-height", "weight", "tracking"]) {
          expect(declaration(rule, `--catch-text-${property}`), variant)
            .toBe(`var(${token}-${property})`);
          const expected = tokenValue(`--catch-typography-role-${kebab(step)}-${property}`);
          expect(expected, `${variant} ${step} ${property}`).toBeDefined();
          expect(tokenValue(`${token}-${property}`), `${variant} ${property}`).toBe(expected);
        }
        expect(tokenValue(`${token}-weight`), variant).toBe(displayWeight);
        expect(declaration(rule, "--catch-text-role-color"), variant)
          .toBe("var(--catch-theme-ink)");
        continue;
      }
      const flutter = flutterRole(variant);
      const profile = `--catch-typography-web-${kebab(flutter.profile)}`;
      expect(declaration(rule, "--catch-text-size"), variant).toBe(`var(${profile}-size)`);
      expect(declaration(rule, "--catch-text-line-height"), variant)
        .toBe(`var(${profile}-line-height)`);
      expect(declaration(rule, "--catch-text-tracking"), variant)
        .toBe(`var(${profile}-tracking)`);
      expect(declaration(rule, "--catch-text-weight"), variant)
        .toBe(flutter.weight ?? `var(${profile}-weight)`);
      expect(declaration(rule, "--catch-text-role-color"), variant)
        .toBe(`var(--catch-theme-${kebab(flutter.color)})`);
    }
  });
});
