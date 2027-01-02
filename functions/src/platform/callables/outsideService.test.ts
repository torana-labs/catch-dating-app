import assert from "node:assert/strict";
import test from "node:test";
import {HttpsError} from "firebase-functions/v2/https";
import {runCallable} from "./callable";
import {fromOutside, OutsideServiceError} from "./outsideService";

const failing = (error: unknown) => async () => {
  throw error;
};
const answer = (work: Promise<unknown>) =>
  work.then(() => null, ({code, message}: HttpsError) => ({code, message}));

test("a service that is down is named, and the cause stays ours", async () => {
  assert.deepEqual(await answer(fromOutside("Place search",
    failing(new TypeError("fetch failed: secret")))), {code: "unavailable",
    message: "Place search isn't answering right now. " +
      "Try again in a few minutes."});
});

test("a refusal the person can act on reaches them", async () => {
  const refusal = (error: unknown) => (error as {why?: string}).why ?? null;
  assert.deepEqual(await answer(fromOutside("Razorpay",
    failing({why: "The IFSC code is wrong."}), refusal)),
  {code: "failed-precondition", message: "The IFSC code is wrong."});
  const known = new HttpsError("not-found", "Already worded.");
  assert.deepEqual(await answer(fromOutside("Razorpay", failing(known))),
    {code: "not-found", message: "Already worded."});
  assert.equal(await fromOutside("Razorpay", async () => 3), 3);
});

test("a callable names the service that let it down", async () => {
  const told = (error: unknown) => answer(runCallable({name: "sample",
    policy: {name: "sample", authorizeRequest: async () => undefined},
    input: {readBy: "nobody"} as never, handler: failing(error)} as never,
  {} as never));
  assert.deepEqual(await told(new OutsideServiceError("Lost: secret",
    "The payment service")), {code: "unavailable", message:
    "The payment service isn't answering right now. " +
    "Try again in a few minutes."});
  assert.deepEqual(await told(new OutsideServiceError("Refused: secret",
    "The payment service", true)), {code: "failed-precondition", message:
    "The payment service turned this request down."});
  const ours = new TypeError("a fault of our own");
  await assert.rejects(runCallable({name: "sample",
    policy: {name: "sample", authorizeRequest: async () => undefined},
    input: {readBy: "nobody"} as never, handler: failing(ours)} as never,
  {} as never), (error) => error === ours);
});
