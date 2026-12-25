import assert from "node:assert/strict";
import test from "node:test";

import {decideIssue, keepIssue} from "./one_issue.mjs";

test("one issue is opened, kept current and closed", () => {
  const openIssue = {number: 7, body: "- one\n"};
  assert.deepEqual(decideIssue({body: null, openIssue: null}), {action: "none"});
  assert.deepEqual(decideIssue({body: "- one", openIssue: null}), {action: "open", body: "- one"});
  assert.deepEqual(decideIssue({body: "- one", openIssue}), {action: "none"});
  assert.deepEqual(decideIssue({body: "- two", openIssue}), {action: "update", body: "- two", number: 7});
  assert.deepEqual(decideIssue({body: null, openIssue}), {action: "close", number: 7});
});

test("a pull request or another issue with the same author is left alone", () => {
  const calls = [];
  const gh = (args, input) => {
    calls.push([args, input]);
    return JSON.stringify([{number: 1, title: "Something else", body: ""},
      {number: 2, title: "Findings", body: "", pull_request: {}}]);
  };
  assert.equal(keepIssue({title: "Findings", body: "- one", gh}), "open");
  assert.equal(calls.length, 2);
  assert.ok(calls[1][0].includes("POST"));
  assert.equal(calls[1][1], "- one");
});
