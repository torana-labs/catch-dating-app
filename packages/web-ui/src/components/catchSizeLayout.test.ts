import {readdirSync, readFileSync} from "node:fs";
import {describe, expect, it} from "vitest";

const files = readdirSync(__dirname).filter((name) => name.endsWith(".module.css"))
  .map((name) => ({name, css: readFileSync(`${__dirname}/${name}`, "utf8").replace(/\/\*[\s\S]*?\*\//g, "")}));

/** Admin's shell (CatchViewport) sets its own size class before it draws; these sheets are its alone. */
const shellOnly = ["CatchViewport.module.css", "CatchWorkspaceHeader.module.css"];

describe("the size class before the root has measured itself", () => {
  it("has a window-width rule beside every compact rule, so no page jumps when its code runs", () => {
    const compact = files.filter(({name, css}) => !shellOnly.includes(name) && css.includes('[data-size="compact"])'));
    expect(compact.map(({name}) => name)).not.toEqual([]);
    for (const {name, css} of compact) {
      const selectors = (size: string) => [...css.matchAll(/:global\(\[data-size="(\w+)"\]\)([^{]*)\{/g)]
        .filter((match) => match[1] === size).map((match) => match[2].trim());
      expect(selectors("auto"), name).toEqual(selectors("compact"));
    }
  });
});
