import {SecretManagerServiceClient} from "@google-cloud/secret-manager";
import type {BillingNoticeSettingsDocument} from
  "../generated/firestoreAdminTypes";
import {SecretVersionReferenceGuard} from "../services/secretVersionReference";
import type {TransactionalEmailProvider} from "./emailProvider";
import {ResendEmailProvider} from "./resendEmailProvider";

/** Our own email account (billingNoticeSettings/platform, email). */
export type EmailSettings = NonNullable<BillingNoticeSettingsDocument["email"]>;

const secrets = new SecretManagerServiceClient();
const references = new SecretVersionReferenceGuard();

/**
 * The provider behind our own email address, from the pinned credential the
 * settings name. Send with it only through an open channel
 * (platform/messaging/openChannel.ts).
 * @param {EmailSettings} settings The account and its credential version.
 * @return {Promise<TransactionalEmailProvider | null>} The provider, or null
 *   when the credential is not this account's.
 */
export async function platformEmailProvider(settings: Pick<EmailSettings,
  "provider" | "accountId" | "credentialVersion">):
  Promise<TransactionalEmailProvider | null> {
  await references.assert(settings.credentialVersion, /^[A-Za-z0-9_-]+$/u);
  const [result] = await secrets.accessSecretVersion({
    name: settings.credentialVersion});
  const data = result.payload?.data;
  if (!data || data.length > 8192) return null;
  const secret = JSON.parse(data.toString("utf8")) as Record<string, unknown>;
  if (secret.schema !== "catch.transactional-email-credential/v1" ||
      secret.provider !== settings.provider ||
      secret.accountId !== settings.accountId ||
      typeof secret.apiKey !== "string") return null;
  return new ResendEmailProvider(secret.apiKey);
}
