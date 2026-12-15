import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchRouteTrace} from "./CatchRouteTrace";

afterEach(cleanup);

const path = [{latitude: 19.0, longitude: 72.8}, {latitude: 19.01, longitude: 72.81}, {latitude: 19.02, longitude: 72.8}];

describe("CatchRouteTrace", () => {
  it("fits the route and the marker inside the drawing's margin", () => {
    const {container} = render(<CatchRouteTrace ariaLabel="Route" help="Updates as you move" marker={path[1]} path={path} />);
    expect(screen.getByRole("img", {name: "Route"})).toBeTruthy();
    const xs = (container.querySelector("polyline")?.getAttribute("points") ?? "").split(" ").map((pair) => Number(pair.split(",")[0]));
    expect(Math.min(...xs)).toBe(10);
    expect(Math.max(...xs)).toBe(90);
    expect(container.querySelector("circle")?.getAttribute("cx")).toBe("90");
    expect(screen.getByText("Updates as you move")).toBeTruthy();
  });

  it("draws nothing without points", () => {
    const {container} = render(<CatchRouteTrace ariaLabel="Route" help="" marker={null} path={[]} />);
    expect(container.firstChild).toBeNull();
  });
});
