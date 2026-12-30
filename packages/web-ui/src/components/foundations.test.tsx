import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchPageBody} from "./CatchPageBody";
import {CatchPageMain} from "./CatchPageMain";

afterEach(cleanup);

describe("CatchPageBody", () => {
  it("applies the page gutter and default insets", () => {
    render(<CatchPageBody data-testid="body">Page</CatchPageBody>);

    const body = screen.getByTestId("body");
    expect(body.hasAttribute("data-gutter")).toBe(true);
    expect(body.hasAttribute("data-constrained")).toBe(false);
    expect(body.hasAttribute("data-pt")).toBe(false);
    expect(body.hasAttribute("data-pb")).toBe(false);
  });

  it("records gutter, width and inset overrides", () => {
    render(
      <CatchPageBody as="main" constrainToContentWidth gutter={false} pb="s8" pt="s3">
        Page
      </CatchPageBody>,
    );

    const body = screen.getByRole("main");
    expect(body.hasAttribute("data-gutter")).toBe(false);
    expect(body.hasAttribute("data-constrained")).toBe(true);
    expect(body.dataset).toMatchObject({pb: "s8", pt: "s3"});
  });
});

describe("CatchPageMain", () => {
  it("is the page's main region and leaves gutters and insets to its parts", () => {
    render(<CatchPageMain aria-label="Tonight" id="top">Page</CatchPageMain>);

    const main = screen.getByRole("main", {name: "Tonight"});
    expect(main.id).toBe("top");
    expect(main.hasAttribute("data-gutter")).toBe(false);
    expect(main.dataset).toMatchObject({pb: "s0", pt: "s0"});
  });
});
