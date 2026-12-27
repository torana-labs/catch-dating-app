import assert from "node:assert/strict";
import {readdirSync, readFileSync} from "node:fs";
import path from "node:path";
import test from "node:test";

// The rules that keep a pitch apart from a public listing (sales console
// design, J). They are checked on the source, because each one is about
// what the code may never reach for, not about one input.

const src = path.resolve(__dirname, "..", "..", "..", "..", "src");
const read = (relative: string) => readFileSync(path.join(src, relative), "utf8");
const demoSources = readdirSync(path.join(src, "domain/sales/salesDemo"))
  .filter((name) => name.endsWith(".ts") && !name.endsWith(".test.ts"))
  .map((name) => ({name, text: read(path.join("domain/sales/salesDemo", name))}));

test("a demo never writes an organizer's public page", () => {
  for (const {name, text} of demoSources) {
    assert.doesNotMatch(text, /publicPage/u, `${name} must not touch publicPage`);
  }
});

test("a demo never creates real events or bookings; samples live in the blueprint", () => {
  for (const {name, text} of demoSources) {
    assert.doesNotMatch(text, /collection\(\s*["'](events|eventBookings|eventParticipations)["']/u,
      `${name} must not reach the events collections`);
  }
});

test("publishing a listing never needs a demo blueprint", () => {
  for (const file of ["domain/supply/listingApproval.ts", "surfaces/admin/organizerListingApproval.ts"]) {
    assert.doesNotMatch(read(file), /salesDemo/u, `${file} must not depend on Sales demos`);
  }
});
