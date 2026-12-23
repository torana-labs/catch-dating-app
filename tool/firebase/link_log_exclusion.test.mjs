import assert from "node:assert/strict";
import {test} from "node:test";
import {EXCLUSION_FILTER, EXCLUSION_NAME, parseArgs, planChange, run,
  sinkBucket} from "./link_log_exclusion.mjs";

const other = {name: "noisy-health-checks", filter: "severity<INFO"};
const live = () => ({name: "example-sink", filter: "NOT log_id(\"x\")",
  destination: "logging.googleapis.com/projects/demo/locations/global/buckets/example",
  exclusions: [{...other, createTime: "2026-01-01T00:00:00Z"}],
  updateTime: "2026-01-01T00:00:00Z"});

/** A pretend Cloud Logging that keeps one sink. */
function world({sink = live(), tamper = false, entries = 0} = {}) {
  const calls = [];
  const lines = [];
  const files = new Map();
  const gcloud = (command) => {
    calls.push(command);
    if (command[1] === "read") return "abc\n".repeat(entries);
    if (command[2] === "describe") return JSON.stringify(sink);
    assert.equal(files.size, 1, "settings are saved before the change");
    const change = command.find((part) => /^--(add|remove)-/u.test(part));
    if (change.startsWith("--remove")) {
      sink.exclusions = sink.exclusions.filter((entry) => entry.name !== EXCLUSION_NAME);
    } else {
      const [, name, description, filter] = /name=([^,]+),description=([^,]+),filter=(.+)$/u.exec(change);
      sink.exclusions.unshift({name, description, filter, createTime: "2026-12-24T00:00:00Z"});
    }
    sink.updateTime = "2026-12-24T00:00:00Z";
    if (tamper) sink.filter = "";
    return "";
  };
  const go = (...flags) => run(parseArgs(["--env", "dev", "--sink", "example-sink", ...flags]),
    {gcloud, projectId: "demo", log: (line) => lines.push(line),
      writeNew: (file, text) => files.set(file, text)});
  return {sink, calls, lines, files, go, updates: () => calls.filter((call) => call[2] === "update")};
}

test("without --apply it shows the change, the command and the undo, and changes nothing", () => {
  const w = world();
  assert.deepEqual(w.go(), {changed: false});
  assert.equal(w.updates().length, 0);
  assert.equal(w.files.size, 0);
  const text = w.lines.join("\n");
  assert.match(text, /noisy-health-checks/u);
  assert.match(text, /Command: gcloud logging sinks update example-sink/u);
  assert.match(text, /Undo: .*--action remove/u);
  assert.match(text, /Nothing changed/u);
});

test("applying saves the settings first, changes one exclusion and can be undone", () => {
  const w = world();
  assert.deepEqual(w.go("--apply", "--save", "before.json"), {changed: true});
  assert.deepEqual(JSON.parse(w.files.get("before.json")), live());
  assert.deepEqual(w.sink.exclusions.map((entry) => entry.name).sort(), [other.name, EXCLUSION_NAME].sort());
  assert.deepEqual(w.go("--apply", "--save", "again.json"), {changed: false});
  w.files.clear();
  assert.deepEqual(w.go("--action", "remove", "--apply", "--save", "undo.json"), {changed: true});
  assert.deepEqual(w.sink.exclusions, live().exclusions);
});

test("it stops when anything else about the sink changed", () => {
  const w = world({tamper: true});
  assert.throws(() => w.go("--apply", "--save", "before.json"), /isn't what was expected.*To undo/u);
});

test("a different exclusion under the same name is never replaced", () => {
  for (const change of [{filter: "severity<INFO"}, {filter: EXCLUSION_FILTER, disabled: true}]) {
    assert.throws(() => planChange({exclusions: [{name: EXCLUSION_NAME, ...change}]}, "add"), /already has a different/u);
  }
});

test("only the redirect's request entries match, never what it logs itself", () => {
  assert.match(EXCLUSION_FILTER, /service_name=\("openlink" OR "openoutreachlink"\)/u);
  assert.match(EXCLUSION_FILTER, /AND log_id\("run\.googleapis\.com\/requests"\)$/u);
  // gcloud splits the option on commas.
  assert.doesNotMatch(EXCLUSION_FILTER, /,/u);
});

test("counting reads the sink's own bucket and prints a number, never an entry", () => {
  const w = world({entries: 3});
  assert.deepEqual(w.go("--action", "count", "--minutes", "30"), {changed: false, count: 3});
  const [read] = w.calls.filter((call) => call[1] === "read");
  for (const part of ["--bucket=example", "--location=global", "--freshness=30m", "--format=value(insertId)"]) {
    assert.ok(read.includes(part), part);
  }
  assert.deepEqual(w.lines, ["3 redirect request entries from the last 30 minutes."]);
  assert.throws(() => sinkBucket("storage.googleapis.com/example"), /log bucket/u);
});

test("unsafe or incomplete commands are refused", () => {
  const base = ["--env", "prod", "--sink", "example-sink"];
  assert.throws(() => parseArgs([...base, "--apply", "--save", "x"]), /--allow-prod/u);
  assert.throws(() => parseArgs([...base, "--apply", "--allow-prod"]), /needs --save/u);
  assert.throws(() => parseArgs(["--env", "dev"]), /--sink/u);
  assert.throws(() => parseArgs(["--sink", "example-sink"]), /--env/u);
  assert.throws(() => parseArgs(["--env", "dev", "--sink", "a b"]), /--sink/u);
  assert.throws(() => parseArgs([...base, "--action", "clear"]), /--action/u);
  assert.throws(() => parseArgs([...base, "--action", "count", "--minutes", "0"]), /--minutes/u);
  assert.equal(parseArgs([...base, "--apply", "--allow-prod", "--save", "x"]).apply, true);
});
