import assert from "node:assert/strict";
import {readdirSync, readFileSync} from "node:fs";
import path from "node:path";
import test from "node:test";

// What an event does comes from its settings, so a new kind of event needs new
// settings and no new code. These two name the type only to word a title or to
// fill in a template a host can change.
const WORDING_ONLY = ["eventRuntime.ts", "nightPlan.ts"];

test("nothing that runs a live event looks at what type of event it is", () => {
  const root = path.resolve(__dirname, "../../../..");
  const live = path.join(root, "src/domain/live");
  const files = [
    ...["eventContests.ts", "eventContestMarks.ts", "eventEntries.ts",
      "eventScreens.ts"]
      .map((name) => path.join(live, name)),
    ...readdirSync(path.join(live, "eventSuccess"))
      .filter((name) => name.endsWith(".ts") && !name.endsWith(".test.ts") &&
        !WORDING_ONLY.includes(name))
      .map((name) => path.join(live, "eventSuccess", name)),
  ];
  assert.ok(files.length > 20);
  assert.deepEqual(files.filter((file) =>
    /activityKind|playbookId\s*[!=]==/u.test(readFileSync(file, "utf8")))
    .map((file) => path.basename(file)), [],
  "Read the event's settings instead of its type.");
});
