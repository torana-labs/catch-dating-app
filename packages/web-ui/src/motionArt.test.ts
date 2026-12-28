import {readFileSync} from "node:fs";
import {resolve} from "node:path";
import {render, waitFor} from "@testing-library/react";
import {createElement} from "react";
import {describe, expect, it, vi} from "vitest";
import {LottieAnimationControl} from "./motion";

// The shared reveal art in the real player, which draws nothing when a
// keyframe has no easing. The apps' player assumes linear and hides that.

const art = (name: string) => JSON.parse(readFileSync(
  resolve(process.cwd(), `../../assets/motion/event_success/${name}.json`), "utf8"
)) as object;

describe("the shared reveal art", () => {
  it.each(["pulse", "sunrise", "theatrical"])("draws %s from start to end", async (name) => {
    // The player probes a canvas as it loads; jsdom has none.
    vi.spyOn(HTMLCanvasElement.prototype, "getContext")
      .mockReturnValue({fillRect: () => undefined} as never);
    const placed = (host: ParentNode) => [...host.querySelectorAll("svg > g > g")]
      .filter((layer) => (layer as SVGElement).style.display !== "none")
      .map((layer) => layer.getAttribute("transform"));
    const document = art(name);
    // The sunrise fades in from nothing, so nothing shows at zero.
    for (const progress of [0.05, 0.1, 0.2, 0.35, 0.5, 0.6, 0.8, 0.95, 1]) {
      const {container, unmount} = render(
        createElement(LottieAnimationControl, {progress, source: async () => document})
      );
      await waitFor(() => expect(placed(container).length).toBeGreaterThan(0));
      expect(container.querySelectorAll("path[d]").length).toBeGreaterThan(0);
      // Unplaced art sits at the corner, outside the square.
      expect(placed(container)).not.toContain("matrix(1,0,0,1,0,0)");
      unmount();
    }
  });
});
