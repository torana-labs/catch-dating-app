import {expect, it} from "vitest";
import {salesErrorMessage, salesRecordChanged} from "./salesLabels";

it("explains a change someone else made first, even from the bare word", () => {
  for (const words of ["aborted", "Revision mismatch.", "Record changed since review."]) {
    expect(salesRecordChanged(new Error(words))).toBe(true);
    expect(salesErrorMessage(new Error(words), "Not used.")).toMatch(/^Someone updated this record/u);
  }
});

it("keeps the server's sentence and never shows a bare code", () => {
  expect(salesErrorMessage(new Error("The message is still being prepared."))).toBe("The message is still being prepared.");
  expect(salesErrorMessage(new Error("internal"))).toBe("The change was not confirmed. Your edits are still here. Try again.");
  expect(salesErrorMessage(new Error("internal"), "Nothing was added. Try again.")).toBe("Nothing was added. Try again.");
});
