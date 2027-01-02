// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// The Flutter implementation is the reference (blueprint D11). These tests
// read its sources so the web stepper and code input cannot drift from them.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
const fieldTokens = read("../../../catch_tokens/lib/src/components/catch_field_tokens.dart");
const layoutTokens = read("../../../catch_tokens/lib/src/semantic/catch_layout.dart");
const spacingCss = read("../../../web-config/generated/catch-tokens.css");
const digitSurface = read("../../../catch_ui/lib/src/primitives/catch_code_digit_surface.dart");
const stepperCss = read("./CatchStepper.module.css");
const stepperTs = read("./CatchStepper.tsx");
const codeCss = read("./CatchCodeInput.module.css");

const spacing = (step: string) => Number(spacingCss.match(new RegExp(`--catch-space-${step}:\\s*([\\d.]+)px`))?.[1]);
const dartSpacing = (source: string, name: string) => source.match(new RegExp(`${name} = CatchSpacing\\.(\\w+);`))?.[1];
const dartNumber = (source: string, name: string) => Number(source.match(new RegExp(`${name} = ([\\d.]+);`))?.[1]);
const dartMs = (name: string) => Number(fieldTokens.match(new RegExp(`${name} = Duration\\(milliseconds: (\\d+)\\)`))?.[1]);

describe("CatchStepper parity", () => {
  it("draws Flutter's target, circle, gap and value width", () => {
    expect(dartSpacing(fieldTokens, "stepperHitExtent")).toBe("s11");
    // The 44px hit target is the platform's minimum interactive extent.
    expect(spacingCss).toContain(`--catch-interaction-ios-minimum-extent: ${spacing("s11")}px;`);
    expect(stepperCss).toContain("width: var(--catch-interaction-ios-minimum-extent)");
    expect(dartSpacing(fieldTokens, "stepperVisualExtent")).toBe("s8");
    expect(stepperCss).toContain(`width: ${spacing("s8")}px`);
    // The target hangs evenly around the circle on the web, so the lane is the
    // drawn gap less the target's inset on one side.
    const gap = spacing(dartSpacing(fieldTokens, "stepperGap")!) - (spacing("s11") - spacing("s8")) / 2;
    expect(gap).toBe(spacing("micro10"));
    expect(stepperCss).toContain("gap: var(--catch-space-micro10)");
    expect(stepperCss).toContain(`min-width: ${dartNumber(fieldTokens, "stepperValueMinWidth")}px`);
    expect(stepperCss).toContain(`width: ${dartNumber(fieldTokens, "stepperGlyphExtent")}px`);
    expect(stepperCss).toContain(`scale(${dartNumber(fieldTokens, "stepperPressedScale")})`);
    expect(stepperCss).toContain(`opacity: ${dartNumber(fieldTokens, "boundedStepperOpacity")}`);
  });

  it("repeats on Flutter's cadence", () => {
    expect(stepperTs).toContain(`repeatDelayMs = ${dartMs("repeatDelay")}`);
    expect(stepperTs).toContain(`repeatNormalMs = ${dartMs("repeatNormal")}`);
    expect(stepperTs).toContain(`repeatAcceleratedMs = ${dartMs("repeatAccelerated")}`);
    expect(stepperTs).toContain(`repeatAccelerationTicks = ${dartNumber(fieldTokens, "repeatAccelerationTicks")}`);
  });
});

describe("CatchCodeInput parity", () => {
  it("draws Flutter's cell height, gap, caret and digit size", () => {
    expect(dartSpacing(layoutTokens, "otpDigitHeight")).toBe("s16");
    expect(codeCss).toContain(`--catch-code-height: ${spacing("s16")}px`);
    expect(dartSpacing(layoutTokens, "otpDigitGap")).toBe("micro10");
    expect(codeCss).toContain(".cells {\n  display: flex;\n  gap: var(--catch-space-micro10);");
    expect(dartSpacing(layoutTokens, "otpCaretHeight")).toBe("s6");
    expect(codeCss).toContain(`height: ${spacing("s6")}px`);
    expect(codeCss).toContain(`width: ${dartNumber(layoutTokens, "otpCaretWidth")}px`);
    expect(digitSurface).toContain("CatchTextStyles.displaySm(context)");
    expect(codeCss).toContain("font-size: var(--catch-typography-role-display-sm-size)");
    expect(codeCss).toContain("font-weight: var(--catch-typography-role-display-sm-weight)");
  });
});
