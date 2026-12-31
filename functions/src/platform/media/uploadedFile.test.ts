import assert from "node:assert/strict";
import test from "node:test";
import {uploadedFileMetadata} from "./uploadedFile";

const failing = (code: number) => ({getMetadata: async () => {
  throw Object.assign(new Error("Storage said no"), {code});
}});

test("only a missing file is missing; Storage not answering says so",
  async () => {
    assert.deepEqual(await uploadedFileMetadata(
      {getMetadata: async () => [{size: "3"}]}), {size: "3"});
    assert.equal(await uploadedFileMetadata(failing(404)), null);
    for (const code of [403, 500, 503]) {
      await assert.rejects(uploadedFileMetadata(failing(code)),
        {code: "unavailable"});
    }
  });
