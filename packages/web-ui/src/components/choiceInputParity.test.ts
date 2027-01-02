// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";
const read = (path: string) => fs.readFileSync(fileURLToPath(new URL(path, import.meta.url)), "utf8");
const native = read("../../../catch_ui/lib/src/components/catch_choice_input.dart");
const tokens = read("../../../web-config/generated/catch-tokens.css");
const css = read("./CatchChoiceInput.module.css") + read("./CatchChoiceTile.module.css");
describe("Choice family source parity", () => {
  it("uses only real generated tokens or declared private variables", () => {
    const declared = new Set([...(`${tokens}\n${css}`).matchAll(/(--catch-[\w-]+)\s*:/g)].map((match) => match[1]));
    const missing = [...new Set([...css.matchAll(/var\((--catch-[\w-]+)/g)].map((match) => match[1]))].filter((name) => !declared.has(name));
    expect(missing).toEqual([]);
  });
  it("keeps the last choice as Flutter does", () => {
    expect(native).toContain("if (!allowEmptySelection && next.length == 1) return");
    expect(native).toContain("if (!wasSelected || !allowEmptySelection) next.add(value)");
    // Apps only: no web page lets a choice clear.
    expect(read("./CatchChoiceInput.tsx")).not.toContain("allowEmptySelection");
  });
  it("keeps the described answers as tiles, where the apps draw choice rows", () => {
    expect(read("../../../catch_ui/lib/src/components/catch_choice_row.dart")).toContain("class CatchChoiceRow");
    expect(read("./CatchChoiceTile.module.css")).toContain("padding: var(--catch-space-micro14)");
    expect(css).toContain("width: 24px; height: 24px");
  });
});
