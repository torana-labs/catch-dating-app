import {Timestamp} from "firebase-admin/firestore";
import assert from "node:assert/strict";
import test from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {adminDecideOrganizerClaimHandler,
  requestOrganizerClaimHandler} from "./organizerClaims";
import {prepareClaimSalesTransition} from "../sales/claimTransition";
import {copyRecord, seededRecord, seededRecords} from
  "../../platform/testing/storedRecord";

type Data = Record<string, unknown>;
class Ref {
  constructor(readonly path: string) {}
  collection(name: string) {
    return {doc: (id: string) => new Ref(`${this.path}/${name}/${id}`)};
  }
}

function fixture(visibility: "hidden" | "discoverable" | undefined) {
  const publicPage = {publishStatus: "draft", indexStatus: "noindex",
    canonicalPath: "/organizers/example-host/", robots: "noindex, follow"};
  const docs = seededRecords(new Map<string, Data>([
    ["organizers/example-host", {name: "Example Host",
      ...(visibility ? {appVisibility: visibility} : {}), publicPage,
      ownership: {state: "programmatic", ownerUserId: null, primaryHostUserId: null,
        hostUserIds: [], claimedAt: null, claimedByUid: null},
      claim: {state: "claimPending", lastClaimRequestId: "claim-one"}}],
    ["organizerClaimRequests/claim-one", {requestId: "claim-one",
      organizerId: "example-host", requesterUid: "host-one",
      status: "pending"}],
    ["users/host-one", {name: "Example Owner", phoneNumber: "+919800000003",
      profileComplete: false}],
  ]));
  let id = 0;
  // Equality queries over one top-level collection, as the claim reads them.
  const query = (path: string, field: string, value: unknown) => ({
    query: {path, field, value},
    limit: () => query(path, field, value),
  });
  const db = {
    collection: (path: string) => ({doc: (key = `auto-${++id}`) =>
      new Ref(`${path}/${key}`),
    where: (field: string, _op: string, value: unknown) =>
      query(path, field, value)}),
    runTransaction: async <T>(run: (tx: unknown) => Promise<T>) => {
      const pending: Array<() => void> = [];
      const set = (ref: Ref, value: Data, options?: {merge?: boolean}) => {
        pending.push(() => docs.set(ref.path, copyRecord(options?.merge ?
          {...docs.get(ref.path), ...value} : value)));
      };
      const result = await run({
        get: async (ref: Ref | ReturnType<typeof query>) => {
          assert.equal(pending.length, 0,
            "Firestore reads must precede writes");
          if ("query" in ref) {
            const {path, field, value} = ref.query;
            const matches = [...docs.entries()].filter(([key, row]) =>
              key.startsWith(`${path}/`) && key.split("/").length === 2 &&
              row[field] === value);
            return {empty: matches.length === 0, docs: matches.map(
              ([key, row]) => ({id: key.split("/")[1], ref: new Ref(key),
                data: () => copyRecord(row)}))};
          }
          return {exists: docs.has(ref.path), data: () =>
            copyRecord(docs.get(ref.path))};
        },
        set,
        create: (ref: Ref, value: Data) => {
          assert.equal(docs.has(ref.path), false);
          set(ref, value);
        },
        update: (ref: Ref, value: Data) => set(ref, value, {merge: true}),
      });
      pending.forEach((write) => write());
      return result;
    },
  };
  const deps = {prepareSalesStep: prepareClaimSalesTransition,
    firestore: () => db as unknown as FirebaseFirestore.Firestore,
    serverTimestamp: () => Timestamp.fromMillis(1) as unknown as
      FirebaseFirestore.FieldValue};
  const request = {auth: {uid: "reviewer", token: {admin: true}},
    data: {requestId: "claim-one", decision: "approve"},
    rawRequest: {headers: {}}} as unknown as CallableRequest<unknown>;
  return {docs, deps, request, publicPage};
}

for (const visibility of ["hidden", "discoverable", undefined] as const) {
  test(`claim approval preserves ${visibility ?? "missing"} publication state`,
    async () => {
      const {docs, deps, request, publicPage} = fixture(visibility);
      const result = await adminDecideOrganizerClaimHandler(request, deps);
      assert.equal(result.status, "approved");
      const organizer = docs.get("organizers/example-host");
      assert.equal(organizer?.ownerUserId, "host-one");
      assert.equal((organizer?.ownership as Data).state, "claimed");
      assert.equal(organizer?.appVisibility, visibility);
      assert.deepEqual(organizer?.publicPage, publicPage);
      assert.equal([...docs.keys()].filter((path) =>
        path.startsWith("organizerTeamMemberships/")).length, 1);
      assert.equal([...docs.keys()].some((path) =>
        path.startsWith("publicRouteReservations/")), false);
    });
}

test("claim approval still requires an authorized reviewer", async () => {
  const {docs, deps, request} = fixture("hidden");
  request.auth = {uid: "host-one", token: {}} as CallableRequest["auth"];
  const before = copyRecord([...docs]);
  await assert.rejects(adminDecideOrganizerClaimHandler(request, deps),
    {code: "permission-denied"});
  assert.deepEqual([...docs], before);
});

test("claim retries and approval project one private follow-up", async () => {
  const {docs, deps, request} = fixture("hidden");
  const organizer = docs.get("organizers/example-host")!;
  organizer.claim = {state: "unclaimed", claimHref: null,
      lastClaimRequestId: null};
  docs.set("organizerSalesAccounts/example-host", seededRecord("organizerSalesAccounts/example-host", {
    classification: "sales_private", organizerId: "example-host",
    assignedOwnerUid: "sales-employee", suppressionStatus: "suppressed",
    privateNote: "Never copied to the claim or public organizer",
  }));
  const claim = {auth: {uid: "host-one", token: {}}, data: {
    organizerId: "example-host", requesterName: "Example Owner",
    requesterRole: "owner",
  }} as unknown as CallableRequest<unknown>;
  const first = await requestOrganizerClaimHandler(claim, deps);
  assert.deepEqual(await requestOrganizerClaimHandler(claim, deps), first);
  const salesRows = (prefix: string) => [...docs.entries()]
    .filter(([key]) => key.startsWith(prefix)).map(([, value]) => value);
  assert.equal(salesRows("salesActivities/").length, 1);
  assert.equal(salesRows("salesTasks/").length, 1);
  assert.equal(docs.get("organizers/example-host")?.ownerUserId ?? null, null);
  request.data = {requestId: first.requestId, decision: "approve"};
  await adminDecideOrganizerClaimHandler(request, deps);
  assert.deepEqual(salesRows("salesActivities/").map((row) => row.type),
    ["claim_requested", "claim_approved"]);
  const [task] = salesRows("salesTasks/");
  assert.equal(salesRows("salesTasks/").length, 1);
  assert.equal(task.revision, 2);
  assert.equal(task.ownerUid, "sales-employee");
  assert.equal(task.kind, "service_commitment");
  assert.equal(docs.get("organizers/example-host")?.appVisibility,
    "hidden");
  assert.equal(JSON.stringify(docs.get("organizers/example-host"))
    .includes("privateNote"), false);
  const claimRecord = docs.get(`organizerClaimRequests/${first.requestId}`);
  assert.equal(JSON.stringify(claimRecord).includes("privateNote"), false);
  await assert.rejects(adminDecideOrganizerClaimHandler(request, deps),
    {code: "failed-precondition"});
  assert.equal(salesRows("salesActivities/").length, 2);
  assert.equal(salesRows("salesTasks/")[0].revision, 2);
});

test("a claim from someone who only uses Catch Host can be approved",
  async () => {
    const {docs, deps, request} = fixture("hidden");
    docs.get("organizers/example-host")!.claim = {state: "unclaimed", claimHref: null,
      lastClaimRequestId: null};
    docs.delete("users/host-one");
    const claim = {auth: {uid: "host-one",
      token: {phone_number: "+919800000003"}}, data: {
      organizerId: "example-host", requesterName: "Example Owner",
      requesterRole: "owner",
    }} as unknown as CallableRequest<unknown>;
    const {requestId} = await requestOrganizerClaimHandler(claim, deps);
    const account = docs.get("users/host-one")!;
    assert.equal(account.name, "Example Owner");
    assert.equal(account.phoneNumber, "+919800000003");
    assert.equal(account.profileComplete, false);

    // A claim sent before this existed gets its account when it is resent.
    docs.delete("users/host-one");
    await requestOrganizerClaimHandler(claim, deps);
    assert.ok(docs.has("users/host-one"));

    request.data = {requestId, decision: "approve"};
    const decided = await adminDecideOrganizerClaimHandler(request, deps);
    assert.equal(decided.status, "approved");
    assert.equal(docs.get("organizers/example-host")?.ownerUserId, "host-one");
  });

test("a claim never changes an account, or makes one without a phone",
  async () => {
    const {docs, deps} = fixture("hidden");
    docs.get("organizers/example-host")!.claim = {state: "unclaimed", claimHref: null,
      lastClaimRequestId: null};
    const before = copyRecord(docs.get("users/host-one"));
    const claimAs = (uid: string, token: Data) => requestOrganizerClaimHandler({
      auth: {uid, token}, data: {organizerId: "example-host",
        requesterName: "Another Name", requesterRole: "owner"},
    } as unknown as CallableRequest<unknown>, deps);
    await claimAs("host-one", {phone_number: "+919800000009"});
    assert.deepEqual(docs.get("users/host-one"), before);

    docs.get("organizers/example-host")!.claim = {state: "unclaimed", claimHref: null,
      lastClaimRequestId: null};
    await claimAs("host-two", {});
    assert.equal(docs.has("users/host-two"), false);
  });

test("an approved claim completes the listing's invite to claim",
  async () => {
    const {docs, deps, request} = fixture("hidden");
    docs.set("organizerSalesAccounts/example-host", seededRecord("organizerSalesAccounts/example-host", {
      classification: "sales_private", organizerId: "example-host",
      assignedOwnerUid: "sales-employee"}));
    const invite = {classification: "sales_private",
      taskId: "approval-1_claim", organizerId: "example-host",
      kind: "follow_up", status: "open", revision: 1,
      title: "Invite Example Host to claim their page"};
    docs.set("salesTasks/approval-1_claim", seededRecord("salesTasks/approval-1_claim", invite));
    docs.set("salesTasks/approval-1_review", seededRecord("salesTasks/approval-1_review", {...invite,
      taskId: "approval-1_review", kind: "research"}));
    docs.set("salesTasks/other-host_claim", seededRecord("salesTasks/other-host_claim", {...invite,
      organizerId: "other-host"}));
    await adminDecideOrganizerClaimHandler(request, deps);
    const claimTask = docs.get("salesTasks/approval-1_claim")!;
    assert.equal(claimTask.status, "completed");
    assert.equal(claimTask.revision, 2);
    assert.equal(claimTask.updatedBy, "reviewer");
    assert.equal(docs.get("salesTasks/approval-1_review")?.status, "open");
    assert.equal(docs.get("salesTasks/other-host_claim")?.status, "open");
  });

test("claim rejection records outcome without ownership", async () => {
  const {docs, deps, request} = fixture("hidden");
  docs.set("organizerSalesAccounts/example-host", seededRecord("organizerSalesAccounts/example-host", {
    classification: "sales_private", organizerId: "example-host",
    assignedOwnerUid: null,
  }));
  request.data = {requestId: "claim-one", decision: "reject"};
  await adminDecideOrganizerClaimHandler(request, deps);
  const activities = [...docs].filter(([path]) =>
    path.startsWith("salesActivities/"));
  assert.equal(activities.length, 1);
  assert.equal(activities[0][1].type, "claim_rejected");
  assert.equal(docs.get("organizers/example-host")?.ownerUserId ?? null, null);
  assert.equal([...docs.keys()].some((path) =>
    path.startsWith("salesTasks/")), false);
});
