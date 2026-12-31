import {execFileSync} from "node:child_process";
import path from "node:path";
import {expect, it} from "vitest";
import {askOutmoreFormats} from "./askOutmorePanel";

/**
 * askOutmore answers from a copy of this site's text that the Functions
 * hold. Changing a page's words changes that copy: run
 * `node tool/marketing/generate_ask_outmore_passages.mjs` and commit it.
 */
it("askOutmore answers from the text the pages show now", () => {
  const root = path.resolve(__dirname, "../../..");
  const run = () => execFileSync(process.execPath,
    ["--experimental-strip-types", "tool/marketing/generate_ask_outmore_passages.mjs", "--check"], {cwd: root, stdio: "pipe"}).toString();
  expect(run()).toContain("matches the website's text");
}, 30_000);

it("offers every kind of host the For hosts menu lists", () => {
  expect(askOutmoreFormats.map(({id}) => id)).toEqual(expect.arrayContaining(["run-clubs", "quiz-nights", "venues", "weddings", "programmes"]));
  expect(askOutmoreFormats.map(({id}) => id)).not.toContain("demo");
});
