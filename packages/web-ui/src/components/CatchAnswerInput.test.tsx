import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchAnswerInput, labelWidth} from "./CatchAnswerInput";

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

  it("adds a label's letters up by their own widths", () => {
    expect(labelWidth("Maybe")).toBeCloseTo(5.5);
    // Real letters are 9.6 and 5.7 of a "0" wide: a little room is left, never a third.
    expect(labelWidth("Can't make it")).toBeCloseTo(11.06);
    expect(labelWidth("Coming")).toBeCloseTo(6.2);
  });
});
