// The class names a screen record gives for what draws or owns a screen today,
// and which of them no longer exist. Design-file names (claudeComponents,
// designRefs) are not Dart classes, and a closed gap tells what was true then.
import {spawnSync} from "node:child_process";
import {readFileSync} from "node:fs";
import path from "node:path";
import {repoRoot} from "../../lib/repo_paths.mjs";

const NOT_CLASSES = new Set(["claudeComponents", "designRefs", "captures"]);
// "HostTodayBody", "_ChatContent"; not a file name, a path, an all-caps word or
// a redesign board ("RbAppPlans").
const CLASS_NAME = /(?<![\w/.-])(?!Rb[A-Z])_?[A-Z][a-z0-9]+(?:[A-Z][a-z0-9]*)+\b(?!\.dart)/gu;
// The programme import screen is unfinished work that owns its own record.
const UNFINISHED = new Set(["screen.programs.import"]);

/** Every capitalized name in the tracked source, generated files included. */
export function sourceNames() {
  const listed = spawnSync("git", ["ls-files", "-z", "--", "*.dart", "*.ts", "*.tsx"],
    {cwd: repoRoot, encoding: "utf8", maxBuffer: 64 * 1024 * 1024});
  if (listed.status !== 0) throw new Error(`git ls-files failed: ${listed.stderr}`);
  const names = new Set();
  for (const file of listed.stdout.split("\0").filter(Boolean)) {
    let text;
    try {
      text = readFileSync(path.join(repoRoot, file), "utf8");
    } catch (error) {
      if (error.code === "ENOENT") continue; // deleted, not committed yet
      throw error;
    }
    for (const name of text.match(/\b_?[A-Z]\w+/gu) ?? []) names.add(name);
  }
  return names;
}

/** [{id, field, name}] for each class a record names that `names` lacks. */
export function goneClassNames(screens, names) {
  const gone = [];
  for (const screen of screens) {
    if (UNFINISHED.has(screen.id)) continue;
    visit(screen, "", (field, text) => {
      for (const name of new Set(text.match(CLASS_NAME) ?? [])) {
        if (!names.has(name)) gone.push({id: screen.id, field, name});
      }
    });
  }
  return gone;
}

function visit(value, field, onText) {
  if (typeof value === "string") onText(field, value);
  else if (value && typeof value === "object" && value.status !== "closed") {
    for (const [key, child] of Object.entries(value)) {
      if (!NOT_CLASSES.has(key)) visit(child, field ? `${field}.${key}` : key, onText);
    }
  }
}
