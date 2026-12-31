import assert from "node:assert/strict";
import test from "node:test";
import {goneClassNames} from "./screen_class_names.mjs";

const names = new Set(["TodayScreen", "_TodayRow"]);

test("a record that names a class that is gone is reported with its field", () => {
  const screens = [{
    id: "screen.today",
    states: [{source: "TodayScreen draws _OldRow"}, {source: "TodayScreen draws _TodayRow"}],
    composition: {currentLayout: "OldTodayBody"},
  }];
  assert.deepEqual(goneClassNames(screens, names), [
    {id: "screen.today", field: "states.0.source", name: "_OldRow"},
    {id: "screen.today", field: "composition.currentLayout", name: "OldTodayBody"},
  ]);
});

test("design-file names, closed gaps, paths and plain words are not classes", () => {
  const screens = [{
    id: "screen.today",
    name: "Host Today",
    topBar: {reason: "RbOldBoard draws a bell."},
    source: {file: "apps/host/lib/OldFolder/old.dart"},
    designRefs: [{notes: "RbOldBoard"}],
    composition: {sections: [{claudeComponents: ["OldBoard"]}]},
    openGaps: [{status: "closed", nextAction: "OldTodayBody was split."}],
  }];
  assert.deepEqual(goneClassNames(screens, names), []);
});
