import {expect, it} from "vitest";
import {tryItCopy} from "../../../content/tryIt";
import {tryItHelpNotice} from "../../../shared/api/tryItCommands";

// Admin gives staff a draft's number because of this notice, so the words and the version it stands for change together.
it("says on both versions of the phone step that we may message the number to help finish", () => {
  expect(tryItHelpNotice).toBe("try-it-help-v1");
  for (const lead of [tryItCopy.account.lead, tryItCopy.account.signedInLead]) {
    expect(lead).toMatch(/may message this number to help you finish\.$/u);
  }
});
