import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchPageBody} from "./CatchPageBody";
import {CatchPageMain} from "./CatchPageMain";
import {CatchLegacyText} from "./CatchLegacyText";

afterEach(cleanup);

describe("CatchLegacyText", () => {
  it("renders a paragraph in its role by default", () => {
    render(<CatchLegacyText variant="bodyM">Doors open at eight.</CatchLegacyText>);

    const text = screen.getByText("Doors open at eight.");
    expect(text.tagName).toBe("P");
    expect(text.dataset.variant).toBe("bodyM");
    expect(text.hasAttribute("data-color")).toBe(false);
    expect(text.hasAttribute("style")).toBe(false);
  });

  it("renders the semantic element the caller chooses", () => {
    render(<CatchLegacyText as="h2" variant="titleL">Tonight</CatchLegacyText>);

    expect(screen.getByRole("heading", {level: 2, name: "Tonight"}).dataset.variant).toBe("titleL");
  });

  it("records color, alignment and line clamp overrides", () => {
    render(
      <CatchLegacyText color="danger" maxLines={2} textAlign="center" variant="supporting">
        Payment failed
      </CatchLegacyText>,
    );

    const text = screen.getByText("Payment failed");
    expect(text.dataset.color).toBe("danger");
    expect(text.dataset.align).toBe("center");
    expect(text.hasAttribute("data-max-lines")).toBe(true);
    expect(text.style.getPropertyValue("--catch-text-max-lines")).toBe("2");
  });

  it("ignores a non-positive line clamp", () => {
    render(<CatchLegacyText maxLines={0} variant="bodyS">Unclamped</CatchLegacyText>);

    expect(screen.getByText("Unclamped").hasAttribute("data-max-lines")).toBe(false);
  });
});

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
