import assert from "node:assert/strict";
import {test} from "node:test";
import {deleteOldExportFiles, EXPORT_FOLDERS} from "./exportFileSweep";

const NOW = new Date("2026-12-23T10:00:00.000Z");

test("export files a day old go, from every folder and page", async () => {
  const deleted: string[] = [];
  const file = (name: string, timeCreated?: string) => ({
    metadata: {timeCreated},
    delete: async () => {
      deleted.push(name);
    },
  });
  const pages: Record<string, ReturnType<typeof file>[]> = {
    "agent-exports/": [file("agent-old", "2026-12-22T10:00:00.000Z"),
      file("agent-new", "2026-12-22T10:00:01.000Z")],
    "agent-exports/2": [file("agent-older", "2026-11-01T00:00:00.000Z"),
      file("agent-unknown")],
    "organizer-form-exports/": [
      file("form-old", "2026-12-20T00:00:00.000Z")],
  };
  const asked: string[] = [];
  const count = await deleteOldExportFiles({now: () => NOW,
    files: async (prefix, pageToken) => {
      asked.push(prefix);
      return {files: pages[`${prefix}${pageToken ?? ""}`],
        next: prefix === "agent-exports/" && !pageToken ? "2" : undefined};
    }});
  assert.deepEqual(deleted, ["agent-old", "agent-older", "form-old"]);
  assert.equal(count, 3);
  assert.deepEqual([...new Set(asked)], EXPORT_FOLDERS);
});
