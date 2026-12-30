import {SecretManagerServiceClient} from "@google-cloud/secret-manager";
import {OutsideServiceError} from
  "../../../platform/callables/outsideService";
import {SecretVersionReferenceGuard} from "../../../platform/services/secretVersionReference";

/** Whose Khalti key a stored credential is, pinned on its connection. */
export interface KhaltiCredentialBinding {
  organizerId: string;
  connectionId: string;
  mode: "test" | "live";
}

export interface KhaltiStoredCredential extends KhaltiCredentialBinding {
  secretKey: string;
}

export interface KhaltiSecretStore {
  add(parent: string, value: string): Promise<string>;
  read(version: string): Promise<string>;
  disable(version: string): Promise<void>;
}

/**
 * An organizer's Khalti secret key lives only in Secret Manager, one version
 * per connection; Firestore keeps the version name. A version is read only
 * when it is in this project's Khalti secret and names the same organizer,
 * connection and mode as the connection asking for it.
 */
export class KhaltiCredentialVault {
  private readonly parent: string;

  constructor(projectId: string, private readonly secretId: string,
    private readonly store: KhaltiSecretStore = new GoogleSecretStore(),
    private readonly references = new SecretVersionReferenceGuard(
      () => projectId)) {
    if (!/^[a-z][a-z0-9-]{4,61}[a-z0-9]$/u.test(projectId) ||
        !/^[A-Za-z0-9_-]{1,255}$/u.test(secretId)) {
      throw new Error("Invalid Khalti credential vault configuration.");
    }
    this.parent = `projects/${projectId}/secrets/${secretId}`;
  }

  async save(credential: KhaltiStoredCredential): Promise<string> {
    validateCredential(credential, credential);
    const version = await this.store.add(this.parent, JSON.stringify({
      schema: "catch.organizer-khalti/v1", ...credential,
    }));
    await this.assertVersion(version);
    return version;
  }

  async access(version: string, binding: KhaltiCredentialBinding):
    Promise<KhaltiStoredCredential> {
    try {
      await this.assertVersion(version);
      const raw = await this.store.read(version);
      if (Buffer.byteLength(raw, "utf8") > 4 * 1024) unavailable();
      const envelope: unknown = JSON.parse(raw);
      if (!record(envelope) ||
          envelope.schema !== "catch.organizer-khalti/v1") unavailable();
      const credential = {...envelope};
      delete credential.schema;
      validateCredential(credential, binding);
      return credential;
    } catch {
      unavailable();
    }
  }

  async disable(version: string): Promise<void> {
    await this.assertVersion(version);
    await this.store.disable(version);
  }

  private async assertVersion(version: string): Promise<void> {
    try {
      await this.references.assert(version, this.secretId);
    } catch {
      unavailable();
    }
  }
}

class GoogleSecretStore implements KhaltiSecretStore {
  constructor(private readonly client = new SecretManagerServiceClient()) {}

  async add(parent: string, value: string): Promise<string> {
    const [version] = await this.client.addSecretVersion({parent,
      payload: {data: Buffer.from(value, "utf8")}});
    if (!version.name) unavailable();
    return version.name;
  }

  async read(version: string): Promise<string> {
    const [result] = await this.client.accessSecretVersion({name: version});
    const bytes = result.payload?.data;
    if (!bytes) unavailable();
    return Buffer.from(bytes).toString("utf8");
  }

  async disable(version: string): Promise<void> {
    await this.client.disableSecretVersion({name: version});
  }
}

function validateCredential(value: unknown, binding: KhaltiCredentialBinding):
  asserts value is KhaltiStoredCredential {
  if (!record(value) || Object.keys(value).sort().join(",") !==
      "connectionId,mode,organizerId,secretKey" ||
      value.organizerId !== binding.organizerId ||
      value.connectionId !== binding.connectionId ||
      value.mode !== binding.mode ||
      !id(value.organizerId) || !id(value.connectionId) ||
      (value.mode !== "test" && value.mode !== "live") ||
      typeof value.secretKey !== "string" ||
      !/^[A-Za-z0-9_-]{8,200}$/u.test(value.secretKey)) unavailable();
}

function id(value: unknown): value is string {
  return typeof value === "string" && /^[A-Za-z0-9_-]{1,128}$/u.test(value);
}

function record(value: unknown): value is Record<string, unknown> {
  return !!value && typeof value === "object" && !Array.isArray(value);
}

function unavailable(): never {
  throw new OutsideServiceError("Khalti credential unavailable.",
    "The organizer's payment connection");
}
