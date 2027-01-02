import {cleanup, render, screen} from "@testing-library/react";
import type {ReactNode} from "react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchBadge} from "./CatchBadge";
import {CatchRoot} from "./CatchRoot";
import {CatchSurface} from "./CatchSurface";

afterEach(cleanup);

const badgeOf = (label: string) => screen.getByText(label).closest("[data-on]") as HTMLElement;

describe("CatchBadge", () => {
  it("says a plain fact unless it is given a meaning", () => {
    render(
      <>
        <CatchBadge label="Free" />
        <CatchBadge label="Sold out" tone="danger" />
      </>,
    );

    expect(badgeOf("Free").dataset.tone).toBe("neutral");
    expect(badgeOf("Free").getAttribute("role")).toBeNull();
    expect(badgeOf("Sold out").dataset.tone).toBe("danger");
  });

  it("has one text role", () => {
    render(<CatchBadge label="Sold out" tone="danger" />);

    expect(screen.getByText("Sold out").dataset.variant).toBe("label-kicker");
  });

  it("knows what it sits on, so a neutral badge never disappears", () => {
    const on = (block: ReactNode) => {
      render(<CatchRoot size="expanded">{block}</CatchRoot>);
      const {on: ground} = badgeOf("Free").dataset;
      cleanup();
      return ground;
    };
    const badge = <CatchBadge label="Free" />;

    expect(on(badge)).toBe("ground");
    expect(on(<CatchSurface block="tile">{badge}</CatchSurface>)).toBe("tile");
    expect(on(<CatchSurface block="spotlight" color="run">{badge}</CatchSurface>)).toBe("colour");
  });

  it("hides its decorative icon from assistive tech", () => {
    render(<CatchBadge icon={<svg data-testid="check" />} label="Collected" tone="success" />);

    expect(screen.getByTestId("check").parentElement?.getAttribute("aria-hidden")).toBe("true");
  });
});
