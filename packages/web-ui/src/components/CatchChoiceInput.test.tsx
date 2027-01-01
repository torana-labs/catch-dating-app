import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {useState} from "react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchChoiceInput} from "./CatchChoiceInput";
const values = ["A", "B", "C"];
const label = (value: string) => value;
afterEach(cleanup);
describe("CatchChoiceInput", () => {
  it("replaces a single selection without mutating caller state", () => {
    const selected = new Set(["A"]); const changed = vi.fn();
    render(<CatchChoiceInput values={values} selected={selected} mode="single" itemLabelBuilder={label} onChanged={changed} />);
    fireEvent.click(screen.getByRole("radio", {name: "B"}));
    expect(changed).toHaveBeenCalledWith(new Set(["B"])); expect(selected).toEqual(new Set(["A"]));
    expect(screen.getByRole("radio", {name: "A"}).getAttribute("aria-checked")).toBe("true");
  });
  for (const mode of ["single", "multiple"] as const) {
    it(`retains the final ${mode} selection`, () => {
      const changed = vi.fn();
      render(<CatchChoiceInput values={values} selected={new Set(["A"])} mode={mode} itemLabelBuilder={label} onChanged={changed} />);
      fireEvent.click(screen.getByRole(mode === "single" ? "radio" : "checkbox", {name: "A"}));
      if (mode === "single") expect(changed).toHaveBeenLastCalledWith(new Set(["A"]));
      else expect(changed).not.toHaveBeenCalled();
    });
  }
  it("adds and removes multiple values, filtering values removed by the caller", () => {
    const changed = vi.fn();
    render(<CatchChoiceInput values={values} selected={new Set(["A", "C", "old"])} mode="multiple" itemLabelBuilder={label} onChanged={changed} />);
    fireEvent.click(screen.getByRole("checkbox", {name: "B"})); expect(changed).toHaveBeenLastCalledWith(new Set(values));
    fireEvent.click(screen.getByRole("checkbox", {name: "C"})); expect(changed).toHaveBeenLastCalledWith(new Set(["A"]));
  });
  it("keeps checked and described controls disabled when onChanged is null", () => {
    render(<><CatchChoiceInput values={values} selected={new Set(["B"])} mode="multiple" itemLabelBuilder={label} onChanged={null} />
      <CatchChoiceInput recipe="described" values={values} selected={new Set(["B"])} itemLabelBuilder={label}
        itemSubtitleBuilder={(value) => `Description ${value}`} onChanged={null} /></>);
    for (const target of [...screen.getAllByRole("radio"), ...screen.getAllByRole("checkbox")]) expect((target as HTMLButtonElement).disabled).toBe(true);
    expect(screen.getByRole("radio", {name: "B"}).getAttribute("aria-checked")).toBe("true");
  });
  it("handles keyboard selection and live value replacement", () => {
    function Example() {
      const [selected, setSelected] = useState<ReadonlySet<string>>(new Set(["A"]));
      return <CatchChoiceInput values={values} selected={selected} mode="single" itemLabelBuilder={label} onChanged={setSelected} />;
    }
    render(<Example />); const first = screen.getByRole("radio", {name: "A"}); first.focus();
    fireEvent.keyDown(first, {key: "ArrowRight"});
    expect(screen.getByRole("radio", {name: "B"}).getAttribute("aria-checked")).toBe("true");
    expect(document.activeElement).toBe(screen.getByRole("radio", {name: "B"}));
    fireEvent.keyDown(document.activeElement!, {key: "End"}); expect(screen.getByRole("radio", {name: "C"}).getAttribute("aria-checked")).toBe("true");
  });
  it("keeps segmented scalar selection, disabled reasons and custom spoken labels", () => {
    const changed = vi.fn();
    render(<CatchChoiceInput recipe="segmented" options={[{value: "a", label: "Alpha"},
      {value: "b", label: "Beta", enabled: false, disabledReason: "Unavailable"},
      {value: "c", label: "C", semanticLabel: "Gamma"}]} selected="a" onChanged={changed} />);
    fireEvent.click(screen.getByRole("button", {name: "Gamma"})); expect(changed).toHaveBeenCalledWith("c");
    const disabled = screen.getByRole("button", {name: "Beta"}) as HTMLButtonElement;
    expect(disabled.disabled).toBe(true); expect(disabled.title).toBe("Unavailable");
    fireEvent.click(disabled); expect(changed).toHaveBeenCalledOnce();
    expect(screen.getByRole("button", {name: "Alpha"}).getAttribute("aria-pressed")).toBe("true");
  });
  it("supports nullable initial selection and a real null option", () => {
    const {rerender} = render(<CatchChoiceInput recipe="segmented" options={[{value: "a", label: "A"}]} selected={null} />);
    expect(screen.getByRole("button").getAttribute("aria-pressed")).toBe("false");
    rerender(<CatchChoiceInput<string | null> recipe="segmented" options={[{value: null, label: "Any"}]} selected={null} />);
    expect(screen.getByRole("button").getAttribute("aria-pressed")).toBe("true");
  });
  it("names a form group by its label", () => {
    const changed = vi.fn();
    render(<CatchChoiceInput recipe="form" values={values} selected={new Set(["removed option"])} mode="single"
      label="Activity" itemLabelBuilder={label} onChanged={changed} />);
    const group = screen.getByRole("radiogroup", {name: "Activity"});
    expect(group.hasAttribute("aria-invalid")).toBe(false);
    fireEvent.click(screen.getByRole("radio", {name: "A"}));
    expect(changed).toHaveBeenCalledWith(new Set(["A"]));
  });

  it("lets the keyboard reach an overflowing segmented rail only when no option can take focus", () => {
    const options = [{value: "a", label: "Alpha"}, {value: "b", label: "Beta"}];
    const overflow = (scroll: number) => {
      vi.spyOn(HTMLElement.prototype, "scrollWidth", "get").mockReturnValue(scroll);
      vi.spyOn(HTMLElement.prototype, "clientWidth", "get").mockReturnValue(100);
    };
    const railOf = (container: HTMLElement) => container.querySelector("button")!.parentElement!;

    overflow(240);
    const disabled = render(<CatchChoiceInput recipe="segmented" options={options} selected="a" onChanged={null} />);
    expect(railOf(disabled.container).getAttribute("tabindex")).toBe("0");
    disabled.unmount();

    const enabled = render(<CatchChoiceInput recipe="segmented" options={options} selected="a" onChanged={() => {}} />);
    expect(railOf(enabled.container).hasAttribute("tabindex")).toBe(false);
    enabled.unmount();

    overflow(100);
    const fits = render(<CatchChoiceInput recipe="segmented" options={options} selected="a" onChanged={null} />);
    expect(railOf(fits.container).hasAttribute("tabindex")).toBe(false);
  });
});
