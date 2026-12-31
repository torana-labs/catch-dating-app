import {beforeEach, expect, it, vi} from "vitest";
const invoke = vi.hoisted(() => vi.fn());
vi.mock("./runtime", () => ({invokeWebsiteCallable: invoke, getFirebaseRuntime: vi.fn()}));
import {manageEventOfferCheckout, managePublicEventCheckout} from "./events";

const paymentId = `pp_${"a".repeat(32)}`;
const refusal = (message: string, code = "functions/invalid-argument") => Object.assign(new Error(message), {code});
const payloads = () => invoke.mock.calls.map(([, payload]) => payload);
beforeEach(() => {
  invoke.mockReset();
  invoke.mockResolvedValue("answer");
});

it("asks for the organizer and place with the reads that answer with them", async () => {
  await managePublicEventCheckout({action: "find", eventId: "event-1"});
  await managePublicEventCheckout({action: "quote", eventId: "event-1"});
  await managePublicEventCheckout({action: "status", paymentId, callback: {paymentId: "pay_one", signature: "a".repeat(64)}});
  await manageEventOfferCheckout({action: "find", grantId: "a".repeat(64)});
  await manageEventOfferCheckout({action: "status", paymentId, callback: null});
  expect(payloads().map((payload) => "includeEventDetails" in payload)).toEqual([true, false, false, true, false]);
});

it("reads again without them from a server that predates the field", async () => {
  invoke.mockRejectedValueOnce(refusal("eventId: must NOT have x; includeEventDetails: must NOT have additional properties"));
  await expect(managePublicEventCheckout({action: "find", eventId: "event-1"})).resolves.toBe("answer");
  expect(payloads()[1]).toEqual({action: "find", eventId: "event-1"});
});

it("repeats nothing for any other refusal", async () => {
  invoke.mockRejectedValue(refusal("Verify your phone.", "functions/unauthenticated"));
  await expect(managePublicEventCheckout({action: "find", eventId: "event-1"})).rejects.toThrow("Verify your phone.");
  expect(invoke).toHaveBeenCalledOnce();
});
