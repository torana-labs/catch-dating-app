import {describe, expect, it} from "vitest";
import {loadStoryFonts} from "./storyFonts";

describe("loadStoryFonts", () => {
  it("waits for every declared font", async () => {
    const loaded: string[] = [];
    let finish = () => {};
    const slow = new Promise<void>((resolve) => {finish = resolve;});
    const font = (name: string, wait?: Promise<void>) => ({
      load: async () => {await wait; loaded.push(name); return {} as FontFace;},
    });
    const done = loadStoryFonts([font("body"), font("headings", slow)]);
    await Promise.resolve();
    expect(loaded).toEqual(["body"]);
    finish();
    await done;
    expect(loaded).toEqual(["body", "headings"]);
  });

  it("fails the story when a font cannot load", async () => {
    await expect(loadStoryFonts([{load: () => Promise.reject(new Error("no such font"))}]))
      .rejects.toThrow("no such font");
  });
});
