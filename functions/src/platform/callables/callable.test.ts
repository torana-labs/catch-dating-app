import assert from "node:assert/strict";
import test from "node:test";
import type {ValidateFunction} from "ajv";
import type {CallableRequest} from "firebase-functions/v2/https";
import {FakeFirestore} from "../testing/fakeFirestore";
import {
  callable,
  type CallableSpec,
  declaredCallables,
  type HandlerSpec,
  noPayload,
  runCallable,
} from "./callable";
import {
  adminOwner,
  adminRoles,
  confirmedPeople,
  customPolicy,
  linkHolder,
  organizerManager,
  organizerManagers,
  orLinkHolder,
  publicCallable,
  salesTeam,
  signedIn,
  signedInWithin,
} from "./policies";

type Payload = {organizerId: string};

const validate = Object.assign(
  (data: unknown): data is Payload => typeof data === "object" &&
    data !== null && typeof (data as Payload).organizerId === "string",
  {errors: [{instancePath: "/organizerId", message: "must be string"}]},
) as unknown as ValidateFunction<Payload>;

const request = (auth: {uid: string; token?: Record<string, unknown>} | null,
  data: unknown = {organizerId: "org-1"}) =>
  ({auth: auth ? {uid: auth.uid, token: auth.token ?? {}} : undefined, data,
    rawRequest: {headers: {}}}) as unknown as CallableRequest<unknown>;

function spec<A>(policy: CallableSpec<Payload, A, unknown>["policy"],
  seen: unknown[] = []): CallableSpec<Payload, A, string> {
  return {name: "testCallable", policy, input: validate,
    handle: async ({actor, data}) => {
      seen.push({actor, data});
      return "done";
    }};
}

const code = (expected: string) => (error: unknown) =>
  (error as {code?: string}).code === expected;

test("signedIn refuses the signed-out before reading the payload", async () => {
  await assert.rejects(runCallable(spec(signedIn), request(null, 42)),
    code("unauthenticated"));
  await assert.rejects(runCallable(spec(signedIn), request({uid: "u1"}, 42)),
    code("invalid-argument"));
  const seen: unknown[] = [];
  assert.equal(await runCallable(spec(signedIn, seen), request({uid: "u1"})),
    "done");
  assert.deepEqual(seen, [{actor: {uid: "u1"}, data: {organizerId: "org-1"}}]);
});

test("adminRoles admits only the listed role claims", async () => {
  const policy = adminRoles(["adminOwner"]);
  await assert.rejects(runCallable(spec(policy), request({uid: "u1"})),
    code("permission-denied"));
  await assert.rejects(runCallable(spec(policy),
    request({uid: "u1", token: {support: true}})), code("permission-denied"));
  const seen: unknown[] = [];
  await runCallable(spec(policy, seen),
    request({uid: "u1", token: {adminOwner: true}}));
  assert.deepEqual((seen[0] as {actor: {uid: string}}).actor.uid, "u1");
  assert.throws(() => adminRoles([]), /at least one role/u);
});

test("organizerManager reads the organiser the payload names", async () => {
  const fake = new FakeFirestore({"organizers/org-1": {ownerUserId: "owner",
    hostUserIds: ["owner", "manager"], name: "Lantern Lane"}});
  const policy = organizerManager<Payload>((data) => data.organizerId, "events",
    () => fake as unknown as FirebaseFirestore.Firestore);
  const seen: unknown[] = [];
  await runCallable(spec(policy, seen), request({uid: "manager"}));
  const actor = (seen[0] as {actor: {uid: string; organizerId: string}})
    .actor;
  assert.equal(actor.uid, "manager");
  assert.equal(actor.organizerId, "org-1");
  await assert.rejects(runCallable(spec(policy), request({uid: "visitor"})),
    code("permission-denied"));
  // What the action needs may depend on what it was asked to do.
  const ownersOnly = organizerManager<Payload>((data) => data.organizerId,
    () => "owner", () => fake as unknown as FirebaseFirestore.Firestore);
  await assert.rejects(runCallable(spec(ownersOnly),
    request({uid: "manager"})), code("permission-denied"));
  assert.equal(await runCallable(spec(ownersOnly), request({uid: "owner"})),
    "done");
  await assert.rejects(runCallable(spec(policy),
    request({uid: "manager"}, {organizerId: "missing"})), code("not-found"));
  await assert.rejects(runCallable(spec(policy), request(null)),
    code("unauthenticated"));
});

test("publicCallable needs a reason and admits the signed-out", async () => {
  assert.throws(() => publicCallable("open"), /reason/u);
  const seen: unknown[] = [];
  await runCallable(spec(publicCallable("guests submit before sign-up"),
    seen), request(null));
  assert.deepEqual((seen[0] as {actor: unknown}).actor, {uid: null});
});

test("customPolicy states sign-in and decides with the payload", async () => {
  const policy = customPolicy<Payload, {uid: string | null; ok: true}>(
    "matching guest secret", {
      requiresSignIn: true,
      authorize: (_request, data, uid) => {
        if (data.organizerId !== "org-1") throw new Error("denied");
        return {uid, ok: true};
      },
    });
  await assert.rejects(runCallable(spec(policy), request(null)),
    code("unauthenticated"));
  await assert.rejects(runCallable(spec(policy),
    request({uid: "u1"}, {organizerId: "org-2"})), /denied/u);
  const seen: unknown[] = [];
  await runCallable(spec(policy, seen), request({uid: "u1"}));
  assert.deepEqual((seen[0] as {actor: unknown}).actor, {uid: "u1", ok: true});
  assert.equal(policy.name, "custom(matching guest secret)");
});

const handled = (policy: HandlerSpec<unknown>["policy"], seen: unknown[]):
  HandlerSpec<string> => ({name: "testHandler", policy, input: noPayload,
  handler: async ({auth, data}) => {
    seen.push({uid: auth?.uid ?? null, data});
    return "done";
  }});

test("a handler spec asks for sign-in, then hands over the raw request",
  async () => {
    const seen: unknown[] = [];
    await assert.rejects(runCallable(handled(organizerManagers, seen),
      request(null, 42)), code("unauthenticated"));
    assert.deepEqual(seen, [], "the handler never ran");
    // The handler applies its own validator, so nothing is checked twice.
    assert.equal(await runCallable(handled(organizerManagers, seen),
      request({uid: "u1"}, 42)), "done");
    assert.deepEqual(seen, [{uid: "u1", data: 42}]);
  });

test("a handler spec keeps link pages open and staff pages shut", async () => {
  const seen: unknown[] = [];
  await runCallable(handled(linkHolder("household link"), seen), request(null));
  assert.equal(seen.length, 1);
  await runCallable(handled(orLinkHolder(organizerManagers, "porter link"),
    seen), request(null));
  assert.equal(seen.length, 2);
  await assert.rejects(runCallable(handled(salesTeam, seen),
    request({uid: "u1"})), code("permission-denied"));
  await runCallable(handled(salesTeam, seen),
    request({uid: "u1", token: {salesStaff: true}}));
  // The Owner's current role is read by the handler, not taken from the token.
  await runCallable(handled(adminOwner, seen), request({uid: "u1"}));
  assert.equal(seen.length, 4);
});

test("policies say in words who they admit", () => {
  assert.equal(salesTeam.name, "salesTeam");
  assert.equal(confirmedPeople("the couple").name, "confirmed(the couple)");
  assert.equal(signedInWithin("own numbers").name, "signedIn(own numbers)");
  assert.equal(linkHolder("driver link").name, "linkHolder(driver link)");
  assert.equal(orLinkHolder(organizerManagers, "porter link").name,
    "organizerManagers or linkHolder(porter link)");
});

test("every callable built is listed with its policy", () => {
  callable({name: "listedTestCallable", policy: organizerManagers,
    input: noPayload, handler: async () => "done"});
  assert.equal(declaredCallables().get("listedTestCallable")?.policy.name,
    "organizerManagers");
});
