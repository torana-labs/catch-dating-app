#!/usr/bin/env node
// Runs every tool check here, for the changes GitHub sends to its full matrix
// ("Tool checks (bucket-N)"). Checks without Flutter run in three groups at
// once; those with Flutter follow one at a time, because Flutter locks its own
// folder. Each group's output goes to build/ci/local-tools/, and the end names
// every check that failed.
//
//   node tool/ci/local_tool_matrix.mjs          # about 20 minutes on a laptop
//   node tool/ci/local_tool_matrix.mjs --list   # the groups, run nothing
import {spawn, spawnSync} from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import {pathToFileURL} from "node:url";
import {usePinnedToolchain} from "../env/pinned_toolchain.mjs";
import {repoRoot} from "../lib/repo_paths.mjs";
import {loadToolsManifest} from "../lib/tools_manifest.mjs";
import {assignBuckets, fullMatrixTools, readTimings} from "./tool_buckets.mjs";

const PARALLEL = 3;
const LOGS = "build/ci/local-tools";

/** Every tool of the full matrix once: the groups that run together, then the one that runs alone. */
export function planLocalMatrix({tools, timings, parallel = PARALLEL}) {
  const flutter = (tool) => (tool.ciRequirements?.setup ?? []).includes("flutter");
  const together = assignBuckets({tools: tools.filter((tool) => !flutter(tool)), timings, count: parallel})
    .map(({toolIds}) => toolIds).filter((ids) => ids.length > 0);
  return {together, alone: tools.filter(flutter).map(({id}) => id)};
}

/** The checks a group's output says failed. */
export function failedTools(output) {
  return [...new Set([...output.matchAll(/^FAILED: (\S+)/gmu)].map(([, id]) => id))];
}

function runGroup(name, ids) {
  const log = path.join(LOGS, `${name}.log`);
  return new Promise((resolve) => {
    const file = fs.openSync(path.join(repoRoot, log), "w");
    const child = spawn(process.execPath, ["tool/run.mjs", "check", ...ids, "--defer-visual-report"],
      {cwd: repoRoot, stdio: ["ignore", file, file]});
    child.on("error", () => resolve({name, log, status: 1, failed: []}));
    child.on("close", (status) => {
      fs.closeSync(file);
      const failed = failedTools(fs.readFileSync(path.join(repoRoot, log), "utf8"));
      console.log(`${name}: ${ids.length} checks, ${status === 0 ? "all passed" : `${failed.length} failed`} (${log})`);
      resolve({name, log, status: status ?? 1, failed});
    });
  });
}

async function main(args) {
  const {together, alone} = planLocalMatrix({tools: fullMatrixTools(loadToolsManifest()), timings: readTimings()});
  if (args.includes("--list")) {
    together.forEach((ids, index) => console.log(`together ${index + 1}: ${ids.length} checks`));
    console.log(`alone, with Flutter: ${alone.length} checks`);
    return 0;
  }
  const problem = usePinnedToolchain();
  if (problem) {
    console.error(problem);
    return 1;
  }
  fs.mkdirSync(path.join(repoRoot, LOGS), {recursive: true});
  const results = await Promise.all(together.map((ids, index) => runGroup(`group-${index + 1}`, ids)));
  // Its own package, outside the workspace, so the setup of the app packages leaves it out; CI resolves it here too.
  if (alone.length > 0 && !fs.existsSync(path.join(repoRoot, "tool/widget_dedupe/.dart_tool/package_config.json"))) {
    spawnSync("dart", ["pub", "get", "-C", "tool/widget_dedupe"], {cwd: repoRoot, stdio: "inherit"});
  }
  if (alone.length > 0) results.push(await runGroup("flutter", alone));
  const bad = results.filter(({status}) => status !== 0);
  for (const {log, failed} of bad) {
    console.log(failed.length > 0 ? failed.map((id) => `FAILED: ${id} (${log})`).join("\n") : `Stopped early: read ${log}`);
  }
  return bad.length === 0 ? 0 : 1;
}

if (process.argv[1] && import.meta.url === pathToFileURL(fs.realpathSync(process.argv[1])).href) {
  process.exitCode = await main(process.argv.slice(2));
}
