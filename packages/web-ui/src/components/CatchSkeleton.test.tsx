import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, expect, it} from "vitest";
import {CatchSkeleton} from "./CatchSkeleton";

afterEach(cleanup);

it("names a loading list once and hides its grey rows from assistive technology", () => {
  render(<CatchSkeleton count={2} label="Loading tasks" shape="rows" />);
  const list = screen.getByRole("progressbar", {name: "Loading tasks"});
  expect(list.children).toHaveLength(2);
  for (const row of list.children) expect(row.getAttribute("aria-hidden")).toBe("true");
});
