import assert from "node:assert/strict";
import {readdirSync, readFileSync} from "node:fs";
import {join, sep} from "node:path";
import test from "node:test";

/**
 * Reads that still say what a record is without asking whether it's there:
 * `snap.data() as EventDocument`. Use requireDoc, or docIfAny where it may be
 * missing. These counts only go down; lower them when you convert some.
 */
const left = {programs: 256, elsewhere: 85};

const uncheckedRead = /\.data\(\s*\)!?\)*\s+as\s/gu;
const src = join(__dirname, "../../../src");

test("no new record is read without a check that it is there", () => {
  const found = {programs: 0, elsewhere: 0};
  const where: string[] = [];
  for (const path of readdirSync(src, {recursive: true}) as string[]) {
    const file = path.split(sep).join("/");
    if (!file.endsWith(".ts") || file.endsWith(".test.ts") ||
      /(^|\/)(testing|generated)\//u.test(file) ||
      file === "platform/callables/validation.ts") continue;
    const count = [...readFileSync(join(src, path), "utf8")
      .matchAll(uncheckedRead)].length;
    if (count === 0) continue;
    found[file.startsWith("domain/programmes/") ?
      "programs" : "elsewhere"] += count;
    where.push(`${count} ${file}`);
  }
  assert.deepEqual(found, left, "Read records with requireDoc or docIfAny " +
    `(platform/callables/validation.ts):\n${where.join("\n")}`);
});
