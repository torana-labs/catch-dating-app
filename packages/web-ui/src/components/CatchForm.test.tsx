import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {createPortal} from "react-dom";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchForm, CatchFormLockContext} from "./CatchForm";
import {expectNestedFormInThisTest} from "../testing/nestedForms";

afterEach(cleanup);

const field = () => screen.getByRole("textbox", {name: "Name"}) as HTMLInputElement;
const Fields = () => <label>Name<input name="name" /></label>;

describe("CatchForm", () => {
  it("renders its controls directly when it has no request of its own", () => {
    const {container} = render(<CatchForm aria-label="Join"><Fields /></CatchForm>);
    expect(container.querySelector("fieldset")).toBeNull();
    expect(field().matches(":disabled")).toBe(false);
    expect(screen.getByRole("form", {name: "Join"}).getAttribute("data-clarity-mask")).toBe("true");
  });

  it("disables its controls and reports busy while pending", () => {
    render(<CatchForm aria-label="Join" pending><Fields /></CatchForm>);
    expect(field().matches(":disabled")).toBe(true);
    expect(screen.getByRole("form", {name: "Join"}).getAttribute("aria-busy")).toBe("true");
  });

  it("keeps the same structure when a pending form settles", () => {
    render(<CatchForm aria-label="Join" pending={false}><Fields /></CatchForm>);
    expect(field().matches(":disabled")).toBe(false);
    expect(screen.getByRole("form", {name: "Join"}).getAttribute("aria-busy")).toBeNull();
  });

  it("disables every form under a locked provider", () => {
    render(<CatchFormLockContext.Provider value><CatchForm aria-label="Join"><Fields /></CatchForm></CatchFormLockContext.Provider>);
    expect(field().matches(":disabled")).toBe(true);
  });

  it("says so when it is drawn inside another form, where the browser would submit it itself", () => {
    const error = vi.spyOn(console, "error").mockImplementation(() => undefined);
    expectNestedFormInThisTest();
    render(<form aria-label="Page"><CatchForm aria-label="Code"><Fields /></CatchForm></form>);
    expect(error).toHaveBeenCalledWith(expect.stringContaining("inside another <form>"));
  });

  it("keeps a form drawn outside its parent form from submitting the parent too", () => {
    const error = vi.spyOn(console, "error").mockImplementation(() => undefined);
    const outer = vi.fn((event: {preventDefault: () => void}) => event.preventDefault());
    const inner = vi.fn((event: {preventDefault: () => void}) => event.preventDefault());
    render(
      <CatchForm aria-label="Page" onSubmit={outer}>
        {createPortal(<CatchForm aria-label="Code" onSubmit={inner}><button type="submit">Send</button></CatchForm>, document.body)}
      </CatchForm>,
    );
    fireEvent.click(screen.getByRole("button", {name: "Send"}));
    expect(inner).toHaveBeenCalledTimes(1);
    expect(outer).not.toHaveBeenCalled();
    expect(error).not.toHaveBeenCalled();
  });
});
