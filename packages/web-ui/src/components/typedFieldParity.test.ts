// @vitest-environment node
import fs from "node:fs";
import {fileURLToPath} from "node:url";
import {describe, expect, it} from "vitest";

// The apps' typed fields are the reference (blueprint D11): the web's pieces take the same things by the same names.
const read = (relative: string) => fs.readFileSync(fileURLToPath(new URL(relative, import.meta.url)), "utf8");
const shared = read("./catchTypedField.ts");

/** What the apps' piece takes and the web's leaves out, with why. */
const appsOnly = [
  "field", // The apps' form scope knows a field's limits; a web page says them itself.
  "optional", // A web page marks what must be filled in, with `required`.
  "opensOn", "weekday", "note", // The browser's own picker decides how it opens and what its box says.
];

describe("typed fields parity with the apps", () => {
  it.each(["number", "money", "date", "time"])("the %s field takes what the app's takes", (kind) => {
    const name = `Catch${kind[0].toUpperCase()}${kind.slice(1)}Field`;
    const dart = read(`../../../catch_ui/lib/src/components/catch_${kind}_field.dart`);
    const constructor = dart.slice(dart.indexOf(`const ${name}({`));
    const taken = [...constructor.slice(0, constructor.indexOf("})")).matchAll(/this\.(\w+)/gu)].map(([, prop]) => prop);
    expect(taken.length).toBeGreaterThan(5);
    const web = shared + read(`./${name}.tsx`);
    expect(taken.filter((prop) => !appsOnly.includes(prop) && !new RegExp(`^  ${prop}\\??: `, "mu").test(web))).toEqual([]);
  });
});
