import {cleanup, render, screen} from "@testing-library/react";
import {afterEach, describe, expect, it} from "vitest";
import {CatchPhotoTile} from "./CatchPhotoTile";

afterEach(cleanup);

describe("CatchPhotoTile", () => {
  it("captions a photo with its title and caption", () => {
    render(<CatchPhotoTile caption="212 runners" imageAlt="Runners at the rave" imageUrl="/a.jpg" title="Run & Rave, October" />);
    const figure = screen.getByRole("figure");
    expect(figure.querySelector("figcaption")!.textContent).toBe("Run & Rave, October 212 runners");
    expect(figure.dataset.photo).toBe("true");
    expect(figure.dataset.ground).toBeUndefined();
    expect(screen.getByRole("img", {name: "Runners at the rave"})).toBeTruthy();
  });

  it("sits on its ground without a photo", () => {
    render(<CatchPhotoTile caption="rain or shine" ground="yellow" title="64 runs since 2024" />);
    const figure = screen.getByRole("figure");
    expect(figure.dataset.ground).toBe("yellow");
    expect(figure.textContent).toBe("64 runs since 2024 rain or shine");
    expect(screen.queryByRole("img")).toBeNull();
  });

  it("shows a photo without words on its own, with no caption or scrim over it", () => {
    render(<CatchPhotoTile imageAlt="Photo 2 from Lantern Lane Runners" imageUrl="/a.jpg" />);
    const figure = screen.getByRole("figure");
    expect(figure.querySelector("figcaption")).toBeNull();
    expect(figure.querySelector("[data-scrim]")).toBeNull();
    expect(screen.getByRole("img", {name: "Photo 2 from Lantern Lane Runners"})).toBeTruthy();
  });
});
