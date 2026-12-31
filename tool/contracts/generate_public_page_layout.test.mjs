import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import test from "node:test";
import {repoRoot} from "../lib/market_catalog.mjs";
import {
  layoutErrors,
  outputs,
  readLayout,
  readStrings,
  renderDartModule,
  renderWebsiteModule,
  schemaErrors,
} from "./generate_public_page_layout.mjs";

const copy = () => structuredClone(readLayout());

test("the checked-in layout is valid and both copies are current", () => {
  assert.deepEqual(schemaErrors(readLayout()), []);
  assert.deepEqual(layoutErrors(readLayout(), readStrings()), []);
  for (const output of outputs(readLayout())) {
    assert.equal(fs.readFileSync(path.join(repoRoot, output.path), "utf8"),
      output.content, output.path);
  }
});

test("a section only one surface has stays out of the other's copy", () => {
  const website = renderWebsiteModule(readLayout());
  const dart = renderDartModule(readLayout());
  assert.ok(!website.includes("yourBooking"));
  assert.ok(dart.includes("EventPageSection.yourBooking"));
  assert.ok(!dart.includes("report"));
  assert.ok(website.includes('"report"'));
});

test("refuses an unknown, repeated or unplaced section", () => {
  const layout = copy();
  layout.pages.event.layouts.open.body.push("nowhere", "heading");
  layout.pages.organizer.layouts.page.main =
    layout.pages.organizer.layouts.page.main.filter((id) => id !== "photos");
  const errors = layoutErrors(layout, readStrings()).join("\n");
  assert.match(errors, /no section named nowhere/u);
  assert.match(errors, /heading is listed twice/u);
  assert.match(errors, /photos is in no layout/u);
});

test("a fact repeated beside the booking keeps a home of its own", () => {
  const layout = copy();
  assert.deepEqual(layout.pages.event.alsoInBooking, ["when", "cancellation"]);
  layout.pages.event.alsoInBooking.push("price", "nothing");
  const errors = layoutErrors(layout, readStrings()).join("\n");
  assert.match(errors, /price is repeated in booking/u);
  assert.match(errors, /nothing is repeated in booking/u);
  assert.doesNotMatch(errors, /when is repeated/u);
});

test("refuses a fact without a home and a heading the app says differently", () => {
  const layout = copy();
  layout.pages.event.facts.when = "elsewhere";
  layout.pages.event.sections.gettingThere.heading = "How to get there";
  const errors = layoutErrors(layout, readStrings()).join("\n");
  assert.match(errors, /when is said in elsewhere/u);
  assert.match(errors, /eventPageWhereTitle is "Getting there"/u);
});
