import * as admin from "firebase-admin";
import {FormPaymentRuntimeConfig, isNotConfigured} from
  "./formPaymentRuntimeConfig";
import {FormPaymentCredentials} from "./formPaymentCredentials";
import {OrganizerRazorpayConnectionService} from
  "./organizerRazorpayConnection";

// The Razorpay partner app every connected organizer's payments run on:
// form fees, host memberships and event checkouts all use it. What a form
// payment does with it is formPaymentRuntime.ts, which forms owns.

let config: FormPaymentRuntimeConfig | undefined;

function runtimeConfig(): FormPaymentRuntimeConfig {
  const projectId = admin.app().options.projectId ??
    process.env.GCLOUD_PROJECT ?? process.env.GOOGLE_CLOUD_PROJECT ?? "";
  config ??= new FormPaymentRuntimeConfig(projectId);
  return config;
}

export async function formPaymentsConfigured(): Promise<boolean> {
  try {
    return await runtimeConfig().configured();
  } catch (error) {
    // Outside a project there is no setup to read.
    if (isNotConfigured(error)) return false;
    throw error;
  }
}

/**
 * Loads the newest partner config, or the exact version a record pinned.
 * The result's configurationVersion is the exact version to record.
 */
export async function formPaymentPlatform(configurationVersion?: string) {
  const runtime = await runtimeConfig().load(configurationVersion);
  const db = admin.firestore();
  const credentials = new FormPaymentCredentials({...runtime, db});
  const connections = new OrganizerRazorpayConnectionService({...runtime, db});
  return {...runtime, configurationVersion: runtime.version,
    db, credentials, connections};
}

/**
 * The partner app's webhook secret and mode from the newest partner config.
 * @return {Promise<object>} Secret (null on a v1 config) and mode.
 */
export async function formPaymentPartnerWebhookConfig():
  Promise<{webhookSecret: string | null; mode: "test" | "live"}> {
  const runtime = await runtimeConfig().load();
  return {webhookSecret: runtime.partnerWebhookSecret, mode: runtime.mode};
}
