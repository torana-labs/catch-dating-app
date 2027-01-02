import {cleanup, fireEvent, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it, vi} from "vitest";
import {CatchChip} from "./CatchChip";
import {CatchSurface} from "./CatchSurface";
afterEach(cleanup);
describe("CatchChip constructor semantics", () => {
  it("keeps tags passive and keeps their visible label", () => {
    render(<CatchChip recipe="tag" label="Tonight" />);
    expect(screen.getByText("Tonight")).toBeDefined();
    expect(screen.queryByRole("button")).toBeNull();
  });
  it("reports the inverse selectable value without taking ownership of selection", () => {
    const changed = vi.fn();
    const {rerender} = render(<CatchChip recipe="selectable" label="Nearby" selected={false} onChanged={changed} />);
    fireEvent.click(screen.getByRole("button", {name: "Nearby"}));
    expect(changed).toHaveBeenCalledWith(true);
    expect(screen.getByRole("button").getAttribute("aria-pressed")).toBe("false");
    rerender(<CatchChip recipe="selectable" label="Nearby" selected onChanged={changed} />);
    fireEvent.click(screen.getByRole("button"));
    expect(changed).toHaveBeenLastCalledWith(false);
  });
  for (const [mode, role] of [["single", "radio"], ["multiple", "checkbox"]] as const) {
    it(`keeps ${mode} choices checked rather than independent pressed buttons`, () => {
      const pressed = vi.fn();
      render(<CatchChip recipe="choice" label="Dinner" mode={mode} selected onPressed={pressed} />);
      const control = screen.getByRole(role, {name: "Dinner"});
      expect(control.getAttribute("aria-checked")).toBe("true");
      expect(control.hasAttribute("aria-pressed")).toBe(false);
      fireEvent.click(control); expect(pressed).toHaveBeenCalledOnce();
    });
  }
  it("disables a choice with a null action while retaining checked semantics", () => {
    render(<CatchChip recipe="choice" label="Dinner" mode="multiple" selected onPressed={null} />);
    const control = screen.getByRole("checkbox") as HTMLButtonElement;
    expect(control.disabled).toBe(true); expect(control.getAttribute("aria-checked")).toBe("true");
  });
});

describe("CatchChip as the system Chip", () => {
  it("toggles a filter and checks a choice", () => {
    const press = vi.fn();
    render(<><CatchChip label="Nearby" onPressed={press} /><CatchChip kind="choice" label="Under 20" onPressed={press} selected /></>);
    const filter = screen.getByRole("button", {name: "Nearby"});
    expect(filter.getAttribute("aria-pressed")).toBe("false");
    fireEvent.click(filter);
    expect(press).toHaveBeenCalledOnce();
    expect(screen.getByRole("radio", {name: "Under 20"}).getAttribute("aria-checked")).toBe("true");
  });

  it("fills with the dot's format only when chosen with colourWhenSelected", () => {
    render(<><CatchChip colourWhenSelected dot="games" kind="choice" label="Games" onPressed={() => undefined} selected /><CatchChip dot="run" label="Run" onPressed={() => undefined} /></>);
    expect(screen.getByRole("radio", {name: "Games"}).dataset.format).toBe("games");
    expect(screen.getByRole("button", {name: "Run"}).hasAttribute("data-format")).toBe(false);
  });

  it("renders tags and reads its ground", () => {
    render(<CatchSurface><CatchChip kind="tag" label="Tonight" /></CatchSurface>);
    expect(screen.getByText("Tonight").closest("span[data-kind]")?.getAttribute("data-on")).toBe("tile");
    expect(screen.queryByRole("button")).toBeNull();
  });
});
