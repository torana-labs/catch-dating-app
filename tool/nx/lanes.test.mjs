import assert from "node:assert/strict";
import fs from "node:fs";
import test from "node:test";
import {comparedLanes, laneForTask, macLanes, queueOnlyLanes, selectNxLanes} from "./lanes.mjs";
import {compare} from "./shadow_plan.mjs";

const select = (input) => {
  const {lanes, unmappedTasks} = selectNxLanes(input);
  return {lanes: [...lanes].sort(), unmappedTasks};
};

test("Nx is asked for the affected tasks without their dependencies", () => {
  // A website-only change must not run Admin because the website build needs @catch/web-ui:build.
  assert.match(fs.readFileSync(new URL("./lanes.mjs", import.meta.url), "utf8"),
    /"nx", "affected", "-t", \.\.\.targets, [^\n]*"--excludeTaskDependencies"/u);
});

test("each Nx task selects its lane, and a task with no lane is reported", () => {
  assert.deepEqual(select({nxTasks: ["@catch/catch-admin:test", "lane-docs:lane", "mystery:build", "catch_kernel:test"],
    tagsByProject: {catch_kernel: ["lang:dart"]}, mode: "merge_group", changedFiles: ["lib/main.dart"]}),
  {lanes: ["admin", "capture_freshness", "docs", "flutter"], unmappedTasks: ["mystery:build"]});
  assert.equal(laneForTask("lane-build-ios:lane"), "flutter_build_ios");
  assert.equal(laneForTask("mystery:build"), null);
});

test("app render inputs select capture freshness in the merge queue only", () => {
  for (const mode of ["pr", "main"]) {
    assert.deepEqual(select({nxTasks: [], mode, changedFiles: ["lib/main.dart"]}).lanes, [], mode);
  }
  assert.deepEqual(select({nxTasks: [], mode: "merge_group", changedFiles: ["lib/main.dart"]}).lanes, ["capture_freshness"]);
  assert.deepEqual(select({nxTasks: [], mode: "merge_group", changedFiles: ["packages/catch_pages/lib/README.md"]}).lanes, []);
});

test("pull requests leave every lane to the queue, and no mode selects a lane that needs a Mac", () => {
  assert.deepEqual(macLanes, ["flutter_build_ios"]);
  for (const mode of ["pr", "merge_group", "main", "nightly"]) {
    for (const changedFiles of [["functions/src/index.ts"], ["apps/consumer/ios/Podfile"], [], ["tool/nx/lanes.mjs"]]) {
      const {lanes} = select({nxTasks: ["lane-build-ios:lane"], mode, changedFiles});
      assert.ok(!lanes.includes("flutter_build_ios"), `${mode} ${changedFiles}`);
    }
  }
  assert.deepEqual([...queueOnlyLanes].sort(), [...comparedLanes].sort());
  // A selector edit selects every Linux lane in the queue and none on the pull request.
  assert.deepEqual(select({nxTasks: [], mode: "pr", changedFiles: ["tool/nx/lanes.mjs"]}).lanes, []);
  assert.deepEqual(select({nxTasks: [], mode: "merge_group", changedFiles: ["tool/nx/lanes.mjs"]}).lanes,
    comparedLanes.filter((lane) => !macLanes.includes(lane)).sort());
  const slow = ["lane-build-android:lane", "lane-build-ios:lane", "lane-build-web:lane", "lane-web-smoke:lane", "lane-visual:lane"];
  assert.deepEqual(select({nxTasks: slow, mode: "pr", changedFiles: ["functions/src/index.ts"]}).lanes, []);
  assert.deepEqual(select({nxTasks: slow, mode: "main", changedFiles: ["functions/src/index.ts"]}).lanes,
    ["flutter_build_android", "flutter_build_web", "flutter_web_smoke", "visual_integration"]);
});

test("the planner comparison reports exactly the lanes selectNxLanes chose", () => {
  const input = {nxTasks: ["@catch/catch-admin:test", "lane-build-ios:lane", "mystery:build"], mode: "merge_group",
    changedFiles: ["lib/main.dart", "admin/src/App.tsx"]};
  const chosen = select(input);
  const result = compare({...input, plannerLanes: ["admin", "flutter"]});
  assert.deepEqual(result.nxLanes, chosen.lanes);
  assert.deepEqual(result.unmappedTasks, chosen.unmappedTasks);
});
