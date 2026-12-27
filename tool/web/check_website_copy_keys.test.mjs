import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import {unreadCopyKeys} from "./check_website_copy_keys.mjs";

/** The names of the keys the check calls unread in a small website made of these files. */
function unread(files) {
  const root = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), "website-copy-keys-")));
  const all = {
    "website/tsconfig.json": JSON.stringify({
      compilerOptions: {strict: true, target: "es2022", module: "esnext", moduleResolution: "bundler", types: []},
      include: ["src"],
    }),
    ...files,
  };
  try {
    for (const [file, source] of Object.entries(all)) {
      fs.mkdirSync(path.dirname(path.join(root, file)), {recursive: true});
      fs.writeFileSync(path.join(root, file), source);
    }
    return unreadCopyKeys(root).unread.map(({key}) => key);
  } finally {
    fs.rmSync(root, {recursive: true, force: true});
  }
}

const content = "website/src/content/plan.ts";
const page = "website/src/page.ts";

test("a key no page reads is reported, even where another object's key of the same name is read", () => {
  assert.deepEqual(unread({
    [content]: "export const planCopy = {title: 'Plan', body: 'Words', nested: {title: 'Old', note: 'Note'}} as const;\n",
    [page]: "import {planCopy as copy} from './content/plan';\nexport const shown = [copy.title, copy.body, copy.nested.note];\n",
  }), ["planCopy.nested.title"]);
});

test("a read in a test or a story does not count, and one on a Next page does", () => {
  assert.deepEqual(unread({
    [content]: "export const planCopy = {tested: 'a', told: 'b', paged: 'c'} as const;\n",
    "website/src/page.test.ts": "import {planCopy} from './content/plan';\nplanCopy.tested;\n",
    "website/src/stories/Plan.stories.tsx": "import {planCopy} from '../content/plan';\nplanCopy.told;\n",
    "website/app/error.tsx": "import {planCopy} from '../src/content/plan';\nexport default planCopy.paged;\n",
  }), ["planCopy.tested", "planCopy.told"]);
});

test("an object handed on is followed into what its receiver reads", () => {
  assert.deepEqual(unread({
    [content]: "export const planCopy = {card: {title: 'Plan', extra: 'Unused'}, rows: [{name: 'One', old: 'Unused'}]};\n",
    [page]: "import {planCopy} from './content/plan';\ninterface Card {title: string; extra: string}\n" +
      "const draw = (card: Card) => card.title;\nexport const shown = [draw(planCopy.card), planCopy.rows.map(({name}) => name)];\n",
  }), ["planCopy.card.extra", "planCopy.rows.old"]);
});

test("every key counts as read where the receiver can list them all", () => {
  assert.deepEqual(unread({
    [content]: "export const planCopy = {chips: {run: 'Run', walk: 'Walk'}, kinds: {food: 'Food'}, all: {any: 'Any'}} as const;\n",
    [page]: "import {planCopy} from './content/plan';\n" +
      "function chips<T extends string>(options: Readonly<Record<T, string>>) { return (Object.keys(options) as T[]).map((key) => options[key]); }\n" +
      "const pick = (kind: string) => (planCopy.kinds as Record<string, string>)[kind];\n" +
      "export const shown = [chips(planCopy.chips), pick('food'), Object.values(planCopy.all)];\n",
  }), []);
});

test("a shared part's props count as read, since the part reads them", () => {
  assert.deepEqual(unread({
    [content]: "export const planCopy = {steps: [{title: 'One', body: 'Do it'}]} as const;\n",
    "packages/web-ui/src/index.ts": "export interface Step {title: string; body: string}\nexport function Steps(steps: readonly Step[]) { return steps; }\n",
    [page]: "import {Steps} from '../../packages/web-ui/src/index';\nimport {planCopy} from './content/plan';\nexport const shown = Steps(planCopy.steps);\n",
  }), []);
});
