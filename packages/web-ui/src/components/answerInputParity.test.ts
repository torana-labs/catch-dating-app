// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";
const read = (path: string) => fs.readFileSync(fileURLToPath(new URL(path, import.meta.url)), "utf8");
describe("CatchAnswerInput Dart parity", () => {
  it("keeps the apps' height, gap, corners and fills", () => {
    const dart = read("../../../catch_ui/lib/src/components/catch_answer_input.dart");
    const css = read("./CatchAnswerInput.module.css");
    expect(dart).toContain("? CatchButtonTokens.rowHeight");
    expect(css).toContain("min-height: 36px;");
    expect(dart).toContain("const gap = CatchSpacing.s2;");
    expect(css).toContain("  gap: var(--catch-space-s2);");
    expect(dart).toContain("const edges = CatchSpacing.s4;");
    expect(css).toContain("var(--catch-answer-label) + 2 * var(--catch-space-s2)");
    expect(dart).toContain("label + CatchButtonTokens.rowPaddingX * 2");
    expect(css).toContain("--catch-answer-sides: calc(2 * var(--catch-space-micro14));");
    expect(css).toContain("var(--catch-answer-label) + var(--catch-answer-sides)");
    expect(css).toContain("border-radius: var(--catch-radius-button);");
  });
});
