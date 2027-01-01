// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// The Website v2 layouts (CAT-248) draw only with generated tokens. These
// tests read the stylesheets so a literal or a misspelt token cannot ship.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
const tokens = read("../../../web-config/generated/catch-tokens.css");
const sheets = Object.fromEntries(
  ["CatchSurface", "CatchStack"]
    .map((name) => [name, read(`./${name}.module.css`).replace(/\/\*[\s\S]*?\*\//g, "")]),
);
const declared = (css: string) => new Set([...css.matchAll(/(--catch-[\w-]+)\s*:/g)].map((match) => match[1]));
const tokenNames = declared(tokens);
// Private layout variables a stylesheet declares for itself or that CatchSurface
// passes down to the layouts inside it.
const layoutVariables = new Set([...Object.values(sheets).flatMap((css) => [...declared(css)]),
  // Set inline or by the page around them.
  "--catch-section-gap", "--catch-stack-share"]);

/**
 * A part steps either on the page (`catch-page width < 840px`, the expanded
 * window size), on the site frame (`catch-site width < 600px`, the medium
 * window size: the phone rule, which a band cannot read from its own
 * container) or on its own width: a container it declares in the same
 * sheet (`container: <name> / inline-size`), queried with `width >= Npx`,
 * where N follows from the part's minimum item width.
 */
const ownContainers = (css: string) => new Set([...css.matchAll(/container:\s*([\w-]+)\s*\/\s*inline-size/g)].map((match) => match[1]));
const ownStep = (css: string, name: string, condition: string) => ownContainers(css).has(name) && /^width >= \d+px$/.test(condition);

describe("Website v2 layout tokens", () => {
  for (const [name, css] of Object.entries(sheets)) {
    it(`${name} reads only generated tokens and layout variables`, () => {
      const used = [...new Set([...css.matchAll(/var\((--catch-[\w-]+)/g)].map((match) => match[1]))];
      expect(used.filter((variable) => !tokenNames.has(variable) && !layoutVariables.has(variable))).toEqual([]);
      expect(css).not.toMatch(/#[0-9a-f]{3,8}\b|rgba?\(|hsla?\(/i);
    });
  }

  it("switches at the expanded window size, which a container query cannot read", () => {
    const expanded = tokens.match(/--catch-window-size-expanded-min-width:\s*(\d+)px/)?.[1];
    const medium = tokens.match(/--catch-window-size-medium-min-width:\s*(\d+)px/)?.[1];
    expect(expanded).toBe("840");
    expect(medium).toBe("600");
    for (const css of Object.values(sheets)) {
      expect(css).not.toMatch(/@media\s*\([^)]*width/);
      for (const query of css.matchAll(/@container\s+([\w-]+)\s*\(([^)]*)\)/g)) {
        if (ownStep(css, query[1], query[2].trim())) continue;
        const condition = query[2].trim();
        if (query[1] === "catch-site") {
          // Only the rules that stand in for the size class before CatchRoot has measured itself know its other steps.
          const block = css.slice(query.index, css.indexOf("\n}", query.index));
          const standsIn = /data-size="auto"|data-collapse-below/.test(block);
          expect(standsIn ? [`width < ${medium}px`, `width >= ${medium}px`, `width < ${expanded}px`, `width >= ${expanded}px`] : [`width < ${medium}px`])
            .toContain(condition);
        }
        else {
          expect(query[1]).toBe("catch-page");
          expect(condition).toBe(`width < ${expanded}px`);
        }
      }
    }
    expect(sheets.CatchSurface).toContain("container: catch-page / inline-size");
  });

  it("steps page parts on the site frame, never the window", () => {
    // The base sheet makes the page the `catch-site` frame; a story's frame
    // declares the same name, so a 390px page in a wide preview is a phone page.
    expect(read("../../../web-config/styles/catch-web.css")).toMatch(/body\s*\{[^}]*container:\s*catch-site\s*\/\s*inline-size/);
    // These read the window itself: the dialog and the consent banner are
    // fixed to the window, the nav menu's phone rule pairs with its
    // matchMedia read, and the pane layout's inspector widens with the admin
    // window.
    const windowParts = new Set(["CatchConsentBanner", "CatchDialog", "CatchNavMenu", "CatchPaneLayout"]);
    const directory = fileURLToPath(new URL(".", import.meta.url));
    const widthMedia = fs.readdirSync(directory)
      .filter((file) => file.endsWith(".module.css"))
      .filter((file) => /@media\s*\([^)]*width/.test(read(`./${file}`)))
      .map((file) => file.replace(".module.css", ""));
    expect(widthMedia.filter((name) => !windowParts.has(name))).toEqual([]);
  });
});
