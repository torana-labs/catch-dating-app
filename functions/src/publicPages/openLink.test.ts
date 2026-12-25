/* eslint-disable max-len */
import {strict as assert} from "node:assert";
import {test} from "node:test";
import {LINK_UNAVAILABLE_PATH, LOOKUP_FAILED_MESSAGE, RECORD_FAILED_MESSAGE, RECORD_SKIPPED_MESSAGE,
  followLink, type OpenLinkDeps} from "./openLink";
import {failureCode} from "../platform/links/linkFailure";

const token = "Ab3dEf6hIj9k";
const request = {method: "GET", userAgent: "Mozilla/5.0", purpose: null};

function follow(change: Partial<OpenLinkDeps> = {}) {
  const logged: string[][] = [];
  const recorded: string[] = [];
  const deps: OpenLinkDeps = {
    find: async () => ({linkId: "link-1", path: "/f/form-1/"}),
    record: async (linkId) => recorded.push(linkId),
    mayRecord: () => true,
    logFailure: (message, code) => logged.push([message, code]),
    logSkip: (message) => logged.push([message]),
    lookupLimitMs: 20, recordLimitMs: 20, ...change};
  return followLink(`/go/${token}`, request, deps)
    .then((path) => ({path, logged, recorded}));
}

test("a followed link is recorded and leads to its page", async () => {
  assert.deepEqual(await follow(), {path: "/f/form-1/", logged: [], recorded: ["link-1"]});
});

test("an open past the rate limit still leads to its page, and leaves a line saying it was missed", async () => {
  assert.deepEqual(await follow({mayRecord: () => false}),
    {path: "/f/form-1/", logged: [[RECORD_SKIPPED_MESSAGE]], recorded: []});
});

test("a link from before, which has no history to add to, only redirects", async () => {
  assert.deepEqual(await follow({find: async () => ({path: "/host/"})}), {path: "/host/", logged: [], recorded: []});
});

test("a failed or slow recording never stops the person", async () => {
  const failed = await follow({record: async () => {
    throw Object.assign(new Error(`/go/${token}`), {code: 14});
  }});
  assert.deepEqual([failed.path, failed.logged], ["/f/form-1/", [[RECORD_FAILED_MESSAGE, "unavailable"]]]);
  const slow = await follow({record: () => new Promise(() => undefined)});
  assert.deepEqual([slow.path, slow.logged], ["/f/form-1/", [[RECORD_FAILED_MESSAGE, "deadline-exceeded"]]]);
});

test("a link we can't find, or can't look up in time, leads to the unavailable page", async () => {
  assert.deepEqual(await follow({find: async () => null}), {path: LINK_UNAVAILABLE_PATH, logged: [], recorded: []});
  const slow = await follow({find: () => new Promise(() => undefined)});
  assert.deepEqual(slow, {path: LINK_UNAVAILABLE_PATH, logged: [[LOOKUP_FAILED_MESSAGE, "deadline-exceeded"]], recorded: []});
});

test("a failure is logged as a code from a short list, never its own text", () => {
  assert.deepEqual([{code: "UNAVAILABLE"}, {code: 14}, {code: 10}, {code: 4}, {code: 99}, {code: `x/${token}`},
    new Error(token), `/go/${token}`, null].map(failureCode),
  ["unavailable", "unavailable", "aborted", "deadline-exceeded", "unknown", "unknown", "unknown", "unknown", "unknown"]);
});
