import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchBarIndicator} from "./CatchBarIndicator";

afterEach(cleanup);

describe("CatchBarIndicator rows", () => {
  it("draws each row as its share of the total and reads every count", () => {
    const {container} = render(<CatchBarIndicator label="Reviews by stars" recipe="rows" rows={[{label: "5 stars", value: 3}, {label: "4 stars", value: 1}]} />);
    expect(screen.getByRole("img", {name: "Reviews by stars: 5 stars 3; 4 stars 1"})).toBeTruthy();
    expect([...container.querySelectorAll<HTMLElement>("[style]")].map((bar) => bar.style.width)).toEqual(["75%", "25%"]);
  });

  it("draws empty bars when nothing is counted yet", () => {
    const {container} = render(<CatchBarIndicator label="Reviews by stars" recipe="rows" rows={[{label: "5 stars", value: 0}]} />);
    expect(container.querySelector<HTMLElement>("[style]")!.style.width).toBe("0%");
  });
});
