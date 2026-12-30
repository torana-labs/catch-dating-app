// @vitest-environment node
import {describe, expect, it} from "vitest";
import {
  activityArtworkMarks,
  activityArtworkPatterns,
  catchActivityKinds,
} from "./activityArtwork";

describe("activityArtworkMarks", () => {
  it("frames a court with one rectangle and two centre lines", () => {
    expect(activityArtworkMarks("courtLines", 400, 280)).toEqual([
      {shape: "rect", x: 18, y: 18, width: 364, height: 244, rx: 0, paint: "stroke"},
      {shape: "line", x1: 200, y1: 18, x2: 200, y2: 262},
      {shape: "line", x1: 18, y1: 140, x2: 382, y2: 140},
    ]);
  });

  it("tiles at the painter's density, so a wider box gets more marks", () => {
    expect(activityArtworkMarks("routeDots", 400, 280)).toHaveLength(14);
    expect(activityArtworkMarks("routeDots", 800, 280)).toHaveLength(28);
  });

  it("draws something for every kind's pattern", () => {
    for (const kind of catchActivityKinds) {
      expect(activityArtworkMarks(activityArtworkPatterns[kind], 360, 240).length, kind).toBeGreaterThan(0);
    }
  });
});
