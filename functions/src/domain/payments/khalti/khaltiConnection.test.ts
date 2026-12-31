import assert from "node:assert/strict";
import test from "node:test";
import type {CallableRequest} from "firebase-functions/v2/https";
import {FakeFirestore} from "../../../platform/testing/fakeFirestore";
import {type KhaltiConnectionDeps, manageOrganizerKhaltiConnectionHandler}
  from "./khaltiConnection";
import type {KhaltiStoredCredential} from "./khaltiCredentialVault";

const organizerId = "organizer_np";
const goodKey = "live_secret_key_good0123456789";

function harness(seed: Record<string, Record<string, unknown>> = {}) {
  const db = new FakeFirestore(seed);
  const secrets = new Map<string, KhaltiStoredCredential>();
  const disabled: string[] = [];
  const checked: string[] = [];
  let ids = 0;
  let khaltiDown = false;
  const deps: KhaltiConnectionDeps = {
    db: () => db as unknown as FirebaseFirestore.Firestore,
    vault: () => ({
      save: async (credential) => {
        const version = "projects/p/secrets/ORGANIZER_KHALTI_KEYS/versions/" +
          (secrets.size + 1);
        secrets.set(version, credential);
        return version;
      },
      access: async (version) => {
        const value = secrets.get(version);
        if (!value || disabled.includes(version)) throw new Error("gone");
        return value;
      },
      disable: async (version) => {
        disabled.push(version);
      },
    }),
    client: () => ({acceptsKey: async (key: string) => {
      if (khaltiDown) throw new Error("timeout");
      checked.push(key);
      return key === goodKey;
    }}),
    mode: () => "live",
    rateLimit: async () => undefined,
    newConnectionId: () => `kpc_${String(++ids).padStart(32, "0")}`,
  };
  const call = (data: Record<string, unknown>) =>
    manageOrganizerKhaltiConnectionHandler({auth: {uid: "manager_1"},
      data: {organizerId, connectionId: null, secretKey: null, ...data},
    } as unknown as CallableRequest<unknown>, deps, {name: "test",
      authorizeRequest: (request) => ({uid: request.auth!.uid})});
  /** The same call, let in by the organizer's own permissions. */
  const callAs = (uid: string, data: Record<string, unknown>) =>
    manageOrganizerKhaltiConnectionHandler({auth: {uid, token: {}},
      data: {organizerId, connectionId: null, secretKey: null, ...data},
    } as unknown as CallableRequest<unknown>, deps);
  return {db, secrets, disabled, checked, call, callAs,
    setKhaltiDown: (down: boolean) => {
      khaltiDown = down;
    }};
}

const first = `kpc_${"1".padStart(32, "0")}`;
const second = `kpc_${"2".padStart(32, "0")}`;

test("a key Khalti accepts becomes a ready connection; the key stays out " +
  "of Firestore", async () => {
  const h = harness();
  const result = await h.call({action: "connect", secretKey: goodKey});
  assert.deepEqual(result.connections, [{connectionId: first,
    status: "ready", mode: "live", lastErrorCode: null}]);
  const stored = h.db.get(`organizerPaymentConnections/${first}`)!;
  assert.equal(stored.provider, "khalti");
  assert.equal(stored.secretVersionResource,
    "projects/p/secrets/ORGANIZER_KHALTI_KEYS/versions/1");
  assert.ok(!JSON.stringify(stored).includes(goodKey));
  assert.deepEqual([...h.secrets.values()][0], {organizerId,
    connectionId: first, mode: "live", secretKey: goodKey});
});

test("a host connects Khalti only with the owner's say, and never " +
  "disconnects it", async () => {
  const h = harness({[`organizers/${organizerId}`]: {
    name: "Lantern Lane", ownerUserId: "owner_1",
    hostUserIds: ["owner_1", "money_1", "sales_1"],
    hostPermissions: {money_1: ["money"], sales_1: ["sales", "events"]},
  }});
  const connect = {action: "connect", secretKey: goodKey};
  await assert.rejects(h.callAs("sales_1", connect),
    {code: "permission-denied"});
  assert.equal((await h.callAs("money_1", connect)).connections.length, 1);
  const disconnect = {action: "disconnect", connectionId: first};
  await assert.rejects(h.callAs("money_1", disconnect),
    {code: "permission-denied"});
  assert.equal((await h.callAs("owner_1", disconnect)).connections[0].status,
    "disconnected");
});

test("a key Khalti refuses is never stored", async () => {
  const h = harness();
  await assert.rejects(h.call({action: "connect",
    secretKey: "live_secret_key_wrong000000"}), {code: "invalid-argument"});
  assert.equal(h.secrets.size, 0);
  h.setKhaltiDown(true);
  await assert.rejects(h.call({action: "connect", secretKey: goodKey}),
    {code: "unavailable"});
  assert.equal(h.secrets.size, 0);
});

test("connecting again retires the connection, not its key", async () => {
  const h = harness();
  await h.call({action: "connect", secretKey: goodKey});
  const result = await h.call({action: "connect", secretKey: goodKey});
  assert.deepEqual(result.connections.map((c) => c.status).sort(),
    ["disconnected", "ready"]);
  assert.equal(h.db.get(`organizerPaymentConnections/${first}`)!.status,
    "disconnected");
  assert.equal(h.db.get(`organizerPaymentConnections/${second}`)!.status,
    "ready");
  // The retired key stays readable for payments already made on it.
  assert.deepEqual(h.disabled, []);
});

test("a check flags a key Khalti stopped accepting; disconnect is final",
  async () => {
    const h = harness();
    await h.call({action: "connect", secretKey: goodKey});
    // The organizer rotated their key in Khalti.
    h.secrets.set("projects/p/secrets/ORGANIZER_KHALTI_KEYS/versions/1",
      {organizerId, connectionId: first, mode: "live",
        secretKey: "live_secret_key_rotated00000"});
    const checked = await h.call({action: "check", connectionId: first});
    assert.deepEqual(checked.connections[0], {connectionId: first,
      status: "needsAttention", mode: "live", lastErrorCode: "keyRejected"});
    const gone = await h.call({action: "disconnect", connectionId: first});
    assert.equal(gone.connections[0].status, "disconnected");
    assert.equal(h.disabled.length, 0);
  });

test("other organizers' and Razorpay connections are out of reach",
  async () => {
    const h = harness({
      [`organizerPaymentConnections/${first}`]: {organizerId: "someone_else",
        provider: "khalti",
        connection: "apiKeys", mode: "live", status: "ready",
        secretVersionResource: null},
      "organizerPaymentConnections/rpc_x": {organizerId, provider: "razorpay",
        connection: "oauth",
        mode: "live", status: "ready"},
    });
    await assert.rejects(h.call({action: "disconnect", connectionId: first}),
      {code: "not-found"});
    assert.deepEqual((await h.call({action: "list"})).connections, []);
  });
