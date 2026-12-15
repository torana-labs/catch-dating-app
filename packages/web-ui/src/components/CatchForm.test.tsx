import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchForm, CatchFormLockContext} from "./CatchForm";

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
});
