"use strict";

const assert = require("node:assert/strict");
const test = require("node:test");
const {OutsideWorldError, aboutToAnswer, answerFor, askStandIn, followCall, forgetProxy, keepAnswers, loseAnswer, noteOutside, refusedHost, standIns} = require("./outsideCalls.cjs");

const pause = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

test("a call is told what it reached for itself", async () => {
  const {answer, outside} = await followCall(async () => {
    await pause(1);
    noteOutside("storage.example.com");
    return "done";
  });
  assert.deepEqual({answer, outside}, {answer: "done", outside: ["storage.example.com"]});
});

test("a retry left behind by one call is not blamed on the next", async () => {
  const first = await followCall(async () => {
    noteOutside("storage.example.com");
    setTimeout(() => noteOutside("storage.example.com"), 5);
  });
  const second = await followCall(() => pause(20));
  assert.deepEqual([first.outside, second.outside], [["storage.example.com"], []]);
});

test("two calls at once each keep their own", async () => {
  const [first, second] = await Promise.all([
    followCall(async () => {
      await pause(5);
      noteOutside("one.example.com");
    }),
    followCall(() => pause(10)),
  ]);
  assert.deepEqual([first.outside, second.outside], [["one.example.com"], []]);
});

test("the machine's proxy is forgotten, so no client can leave through it", () => {
  const env = {HTTPS_PROXY: "http://127.0.0.1:3128", https_proxy: "http://127.0.0.1:3128", ALL_PROXY: "x", npm_config_https_proxy: "x", NODE_USE_ENV_PROXY: "1", PATH: "/bin"};
  forgetProxy(env);
  assert.deepEqual(env, {PATH: "/bin"});
});

test("an error that carries the refusal names its host", () => {
  assert.equal(refusedHost(new Error(`Upload failed: ${new OutsideWorldError("storage.example.com").message}`)), "storage.example.com");
  assert.equal(refusedHost(new Error("Only the host team can do this.")), null);
});

test("one answer is lost, the one asked for, and later ones arrive", async () => {
  const lost = loseAnswer(1);
  try {
    const {outside} = await followCall(async () => {
      aboutToAnswer("one.example.com");
      assert.throws(() => aboutToAnswer("two.example.com"), OutsideWorldError);
      aboutToAnswer("three.example.com");
    });
    assert.deepEqual([lost.host, outside], ["two.example.com", ["two.example.com"]]);
  } finally {
    keepAnswers();
  }
});

test("a service whose answer is lost has still done what it was asked", async () => {
  let done = 0;
  answerFor("one.example.com", () => ({done: done += 1}));
  loseAnswer(0);
  try {
    await followCall(async () => {
      await assert.rejects(askStandIn("one.example.com", "https://one.example.com/"), OutsideWorldError);
      assert.deepEqual(await (await askStandIn("one.example.com", "https://one.example.com/")).json(), {done: 2});
    });
  } finally {
    keepAnswers();
    standIns.clear();
  }
});
