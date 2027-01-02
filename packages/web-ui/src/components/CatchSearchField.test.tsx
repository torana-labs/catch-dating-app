import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchSearchField, type CatchSearchFieldCopy} from "./CatchSearchField";

const copy: CatchSearchFieldCopy = {
  searchLabel: "Search organizers",
  clearTooltip: (placeholder) => `Clear ${placeholder}`,
};
afterEach(cleanup);

describe("CatchSearchField query ownership", () => {
  it("uses caller-resolved copy and reports typing without submitting the form", () => {
    const changed = vi.fn();
    render(<CatchSearchField copy={copy} onChanged={changed} />);
    const input = screen.getByRole("searchbox", {name: copy.searchLabel}) as HTMLInputElement;
    expect(input.placeholder).toBe(copy.searchLabel);
    fireEvent.change(input, {target: {value: "Yamuna"}});
    expect(input.value).toBe("Yamuna");
    expect(changed).toHaveBeenCalledWith("Yamuna");
  });
  it("clears using the resolved override, retains focus, and never closes fixed fields", () => {
    const changed = vi.fn();
    render(<CatchSearchField copy={copy} value="Delhi" placeholder="Hosts" onChanged={changed} />);
    fireEvent.click(screen.getByRole("button", {name: "Clear Hosts"}));
    const input = screen.getByRole("searchbox") as HTMLInputElement;
    expect(input.value).toBe("");
    expect(document.activeElement).toBe(input);
    expect(changed).toHaveBeenCalledWith("");
    expect(screen.queryByRole("button")).toBeNull();
  });
  it("accepts subsequent external query changes", () => {
    const {rerender} = render(<CatchSearchField copy={copy} value="Delhi" />);
    rerender(<CatchSearchField copy={copy} value="Mumbai" />);
    expect((screen.getByRole("searchbox") as HTMLInputElement).value).toBe("Mumbai");
    rerender(<CatchSearchField copy={copy} value="" />);
    expect((screen.getByRole("searchbox") as HTMLInputElement).value).toBe("");
  });
  it("reports Enter, blurs after submission, and ignores composing Enter", () => {
    const submitted = vi.fn();
    render(<CatchSearchField copy={copy} value="Pune" onSubmitted={submitted} />);
    const input = screen.getByRole("searchbox") as HTMLInputElement;
    input.focus();
    fireEvent.keyDown(input, {key: "Enter", isComposing: true});
    expect(submitted).not.toHaveBeenCalled();
    fireEvent.keyDown(input, {key: "Enter"});
    expect(submitted).toHaveBeenCalledWith("Pune");
    expect(document.activeElement).not.toBe(input);
  });
  it("takes the focus when asked", () => {
    render(<CatchSearchField copy={copy} autofocus />);
    expect(document.activeElement).toBe(screen.getByRole("searchbox"));
  });
});
