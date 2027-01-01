import fs from "node:fs";
import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchAnswerInput} from "./CatchAnswerInput";

afterEach(cleanup);
const options = [{value: "yes", label: "Yes", semanticLabel: "Asha is coming"}, {value: "no", label: "No"}] as const;

describe("CatchAnswerInput", () => {
  it("asks in the words it is given, and hears only an answer that is not given yet", () => {
    const answered = vi.fn();
    render(<><p id="who">Asha</p><CatchAnswerInput labelledBy="who" onChanged={answered} options={options} value="yes" /></>);
    expect(screen.getByRole("group", {name: "Asha"})).toBeTruthy();
    const yes = screen.getByRole("button", {name: "Asha is coming"});
    expect(yes.getAttribute("aria-pressed")).toBe("true");
    fireEvent.click(yes);
    expect(answered).not.toHaveBeenCalled();
    fireEvent.click(screen.getByRole("button", {name: "No"}));
    expect(answered).toHaveBeenCalledExactlyOnceWith("no");
  });

  it("locks every answer while none can change", () => {
    render(<><p id="who">Asha</p><CatchAnswerInput labelledBy="who" onChanged={null} options={options} value="no" /></>);
    expect(screen.getAllByRole("button").every((button) => (button as HTMLButtonElement).disabled)).toBe(true);
  });

  it("keeps the apps' height, gap, corners and fills", () => {
    const read = (path: string) => fs.readFileSync(path, "utf8");
    const dart = read("../catch_ui/lib/src/components/catch_answer_input.dart");
    const css = read("src/components/CatchAnswerInput.module.css");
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
