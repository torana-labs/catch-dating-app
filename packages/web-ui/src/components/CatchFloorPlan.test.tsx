import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchFloorPlan} from "./CatchFloorPlan";

afterEach(cleanup);

const props = {
  assignedLabel: "Your table",
  assignedUnitId: "t2",
  confirmedLabel: "Confirmed",
  positions: [
    {id: "t1", left: 0.1, top: 0.1, width: 0.2, height: 0.2},
    {id: "t2", left: 0.5, top: 0.5, width: 0.25, height: 0.2},
    {id: "missing", left: 0, top: 0, width: 0.1, height: 0.1},
  ],
  selfLabel: "You",
  subtitle: "Tables by the window",
  title: "Room plan",
  units: [
    {id: "t1", label: "Table 1", shape: "round" as const},
    {id: "t2", label: "Table 2", shape: "rect" as const},
  ],
};

describe("CatchFloorPlan", () => {
  it("places each known unit at its share of the plan and marks the guest's unit", () => {
    render(<CatchFloorPlan {...props} />);
    expect(screen.getByRole("region", {name: "Room plan"})).toBeTruthy();
    const table = screen.getByText("Table 2").closest("[data-shape]") as HTMLElement;
    expect(table.dataset.shape).toBe("rect");
    expect(table.style.insetInlineStart).toBe("50%");
    expect(table.hasAttribute("data-assigned")).toBe(true);
    expect(screen.getByLabelText("Your table").textContent).toBe("You");
    expect(document.querySelectorAll("[data-shape]")).toHaveLength(2);
  });

  it("fills the confirmed unit and reads it as confirmed", () => {
    render(<CatchFloorPlan {...props} confirmedUnitId="t2" />);
    expect(screen.getByText("Table 2").closest("[data-shape]")?.hasAttribute("data-confirmed")).toBe(true);
    expect(screen.getByLabelText("Confirmed", {selector: "strong"}).textContent).toBe("You");
  });

  it("never reads an assigned unit as confirmed and stays read-only", () => {
    render(<CatchFloorPlan {...props} />);
    expect(document.querySelector("[data-assigned]")).toBeTruthy();
    expect(document.querySelector("[data-confirmed]")).toBeNull();
    expect(screen.queryByRole("button")).toBeNull();
  });
});
