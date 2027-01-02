import assert from "node:assert/strict";
import test from "node:test";
import {KhaltiCredentialVault, type KhaltiSecretStore,
  type KhaltiStoredCredential} from "./khaltiCredentialVault";

const credential: KhaltiStoredCredential = {organizerId: "organizer",
  connectionId: "connection", mode: "test",
  secretKey: "test_secret_key_0123456789abcdef"};
const parent = "projects/catch-test/secrets/ORGANIZER_KHALTI_KEYS";

class MemorySecrets implements KhaltiSecretStore {
  values = new Map<string, string>();
  reads = 0;
  async add(resource: string, value: string): Promise<string> {
    assert.equal(resource, parent);
    const version = `${resource}/versions/${this.values.size + 1}`;
    this.values.set(version, value);
    return version;
  }
  async read(version: string): Promise<string> {
    this.reads++;
    const value = this.values.get(version);
    if (!value) throw new Error("secret access provider detail");
    return value;
  }
  async disable(version: string): Promise<void> {
    this.values.delete(version);
  }
}

test("a Khalti key is kept in Secret Manager, bound to its connection",
  async () => {
    const store = new MemorySecrets();
    const vault = new KhaltiCredentialVault("catch-test",
      "ORGANIZER_KHALTI_KEYS", store);
    const version = await vault.save(credential);
    assert.equal(version, `${parent}/versions/1`);
    assert.deepEqual(await vault.access(version, credential), credential);
    for (const patch of [{organizerId: "another"}, {connectionId: "another"},
      {mode: "live" as const}]) {
      await assert.rejects(vault.access(version, {...credential, ...patch}),
        /^OutsideServiceError: Khalti credential unavailable\.$/u);
    }
    await vault.disable(version);
    await assert.rejects(vault.access(version, credential));
  });

test("only this project's Khalti secret versions are ever read", async () => {
  const store = new MemorySecrets();
  const vault = new KhaltiCredentialVault("catch-test",
    "ORGANIZER_KHALTI_KEYS", store);
  for (const version of [`${parent}/versions/latest`,
    `${parent}/versions/0`,
    "projects/foreign/secrets/ORGANIZER_KHALTI_KEYS/versions/1",
    "projects/catch-test/secrets/FORM_RAZORPAY_TOKENS/versions/1"]) {
    await assert.rejects(vault.access(version, credential));
  }
  assert.equal(store.reads, 0);
  await assert.rejects(vault.save({...credential, secretKey: "has space"}));
});
