#!/usr/bin/env node

import fs from "node:fs";
import {createHash} from "node:crypto";
import path from "node:path";
import {fileURLToPath} from "node:url";

function assert(condition, message) {
  if (!condition) throw new Error(message);
}

// Every non-secret param declared in Functions source must appear here:
// firebase-tools ignores `default:` values in non-interactive mode, so an
// unmaterialized param fails the whole Delivery lane. The colocated coverage
// scanner fails closed when source declarations drift from this list.
export const materializedNonSecretParams = [
  "ALGOLIA_APPLICATION_ID",
  "RAZORPAY_PUBLIC_KEY_ID",
  "RAZORPAY_PLATFORM_PAYMENT_CONFIG_VERSION",
  "META_WHATSAPP_APP_ID",
  "META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID",
  "META_WHATSAPP_GRAPH_VERSION",
  "META_WHATSAPP_ENABLED",
  "CATCH_WHATSAPP_WEBHOOK_ENABLED",
  "CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED",
  "CATCH_WHATSAPP_REPLIES_ENABLED",
  "CATCH_WHATSAPP_HOST_APP_LINK_ENABLED",
  "CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED",
  "CATCH_WHATSAPP_HOST_LEAD_WELCOME_META_ENABLED",
  "CATCH_WHATSAPP_WALKTHROUGH_BOOKED_ENABLED",
  "CATCH_WHATSAPP_DRAFTS_LINK_ENABLED",
  "CATCH_WHATSAPP_DRAFTS_REMINDER_ENABLED",
  "CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION",
  "CATCH_WHATSAPP_REPLY_GRAPH_VERSION",
  "CATCH_WHATSAPP_WABA_ID",
  "CATCH_WHATSAPP_PHONE_NUMBER_ID",
  "CATCH_INSTAGRAM_CLAIMS_ENABLED",
  "CATCH_INSTAGRAM_ACCOUNT_ID",
  "CATCH_INSTAGRAM_HANDLE",
  "CATCH_INSTAGRAM_GRAPH_VERSION",
  "CATCH_INSTAGRAM_DISCOVERY_CREDENTIAL_VERSION",
  "SUPPLY_MESSAGE_NOMINATIONS_ENABLED",
  "CATCH_WHATSAPP_AUTOREPLY_CREDENTIAL_VERSION",
  "SERPAPI_KEY_VERSION",
  "EVENT_ASSISTANCE_RCS_ENABLED",
  "EVENT_ASSISTANCE_RCS_WEBHOOK_ENABLED",
  "EVENT_ASSISTANCE_SMS_REPORTS_ENABLED",
  "FORM_DOMAIN_CNAME_TARGET",
  "FLIGHT_WEBHOOK_BASE_URL",
  "FLIGHT_PROVIDER_CONFIG_VERSION",
  "FLIGHT_PROVIDER_POLICY",
  "EVENT_ASSISTANCE_GUEST_KEY_VERSION",
  "EVENT_ASSISTANCE_RCS_WEBHOOK_KEY_VERSION",
  "PROGRAM_ASSISTANT_ENABLED",
  "PROGRAM_ASSISTANT_FEDERATION_RULE_ID",
  "PROGRAM_TICKET_READING_ENABLED",
  "ANTHROPIC_ORGANIZATION_ID",
  "AD_CONVERSIONS_MODE",
  "AD_CONVERSIONS_META_TOKEN_VERSION",
  "AD_CONVERSIONS_META_TEST_EVENT_CODE",
  "AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT",
  "AD_AUDIENCES_MODE",
  "AD_SPEND_IMPORT_MODE",
  "META_LEADGEN_CREDENTIAL_VERSION",
  "META_LEADGEN_PAGE_IDS",
  "GUEST_RECEIPT_EMAIL_ENABLED",
  "GUEST_RECEIPT_WHATSAPP_ENABLED",
  "HOST_MEMBERSHIP_RENEWAL_REMINDER_EMAIL_ENABLED",
  "HOST_MEMBERSHIP_RENEWAL_REMINDER_WHATSAPP_ENABLED",
  "HOST_MEMBERSHIP_PREPAID_EXPIRY_ENABLED",
  "EVENT_RUN_UPDATES_ENABLED",
  "EVENT_RUN_UPDATE_EMAIL_ENABLED",
  "EVENT_NOTICE_EMAIL_ENABLED",
  "EVENT_NOTICE_WHATSAPP_ENABLED",
  "EVENT_REMINDER_WHATSAPP_ENABLED",
  "CITY_OPENING_WHATSAPP_ENABLED",
  "PAYMENT_REQUEST_EMAIL_ENABLED",
  "PAYMENT_REQUEST_WHATSAPP_ENABLED",
  "CUSTOM_DOMAINS_ENABLED",
  "CUSTOM_DOMAINS_CNAME_TARGET",
  "CUSTOM_DOMAINS_ZONE_ID",
  "CUSTOM_DOMAINS_TOKEN_VERSION",
];

function option(name) {
  const offset = process.argv.indexOf(name);
  assert(offset >= 0 && process.argv[offset + 1], `${name} is required`);
  return process.argv[offset + 1];
}

function normalizedBooleanParam(environment, name) {
  const value = environment[name]?.trim().toLowerCase() || "false";
  assert(value === "true" || value === "false",
    `${name} must be true or false`);
  return value;
}

function normalizedProviderParams(environment = process.env, projectId) {
  const algoliaApplicationId = environment.ALGOLIA_APPLICATION_ID?.trim() ?? "";
  const razorpayPublicKeyId = environment.RAZORPAY_PUBLIC_KEY_ID?.trim() ?? "";
  assert(/^[A-Za-z0-9]{10}$/.test(algoliaApplicationId),
    "ALGOLIA_APPLICATION_ID must be a 10-character application identifier");
  assert(/^rzp_(test|live)_[A-Za-z0-9]+$/.test(razorpayPublicKeyId),
    "RAZORPAY_PUBLIC_KEY_ID must be a Razorpay test or live public key id");
  const secretPrefix = `projects/${projectId}/secrets/`;
  const platformVersion = environment.RAZORPAY_PLATFORM_PAYMENT_CONFIG_VERSION
    ?.trim() || "";
  assert(!platformVersion || (platformVersion.startsWith(secretPrefix) &&
    /^[A-Za-z0-9_-]{1,255}\/versions\/[1-9][0-9]*$/.test(
      platformVersion.slice(secretPrefix.length))),
  "RAZORPAY_PLATFORM_PAYMENT_CONFIG_VERSION must pin a secret in this project");
  const enabled = normalizedBooleanParam(environment, "META_WHATSAPP_ENABLED");

  const appId = environment.META_WHATSAPP_APP_ID?.trim() ?? "";
  const configId = environment.META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID
    ?.trim() ?? "";
  const graphVersion = environment.META_WHATSAPP_GRAPH_VERSION?.trim() ||
    "v23.0";
  assert(/^v[1-9][0-9]*\.[0-9]+$/.test(graphVersion),
    "META_WHATSAPP_GRAPH_VERSION must look like v23.0");
  assert(!appId || /^[A-Za-z0-9_-]+$/.test(appId),
    "META_WHATSAPP_APP_ID contains unsupported characters");
  assert(!configId || /^[A-Za-z0-9_-]+$/.test(configId),
    "META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID contains unsupported characters");
  if (enabled === "true") {
    assert(appId && configId,
      "real Meta app and embedded-signup config ids are required when enabled");
  }

  const catchConsumersEnabled = normalizedBooleanParam(
    environment, "CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED");
  const catchRepliesEnabled = normalizedBooleanParam(
    environment, "CATCH_WHATSAPP_REPLIES_ENABLED");
  // The automatic host_app_link template to "Text me the link" leads. Off
  // by default; it sends with the Support reply sender, so it needs replies.
  const catchHostAppLinkEnabled = normalizedBooleanParam(
    environment, "CATCH_WHATSAPP_HOST_APP_LINK_ENABLED");
  // The automatic host_lead_welcome to new host leads, and separately to
  // Meta lead-form leads (whose form mentions WhatsApp only after it is
  // sent), and host_walkthrough_booked when a walkthrough is booked or
  // moved. All off by default; they send with the Support reply sender.
  const catchHostLeadWelcomeEnabled = normalizedBooleanParam(
    environment, "CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED");
  const catchHostLeadWelcomeMetaEnabled = normalizedBooleanParam(
    environment, "CATCH_WHATSAPP_HOST_LEAD_WELCOME_META_ENABLED");
  const catchWalkthroughBookedEnabled = normalizedBooleanParam(
    environment, "CATCH_WHATSAPP_WALKTHROUGH_BOOKED_ENABLED");
  // host_drafts_link when a host asks for the link to their try-it drafts,
  // and host_drafts_reminder before those drafts are deleted, which goes only
  // to hosts who were sent the link. Both off by default.
  const catchDraftsLinkEnabled = normalizedBooleanParam(
    environment, "CATCH_WHATSAPP_DRAFTS_LINK_ENABLED");
  const catchDraftsReminderEnabled = normalizedBooleanParam(
    environment, "CATCH_WHATSAPP_DRAFTS_REMINDER_ENABLED");
  // Staff replies need a pinned sender credential and its Graph version. The
  // runtime still checks STOP, the 24-hour window and one send per request.
  const catchReplySender = Object.fromEntries([
    "CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION",
    "CATCH_WHATSAPP_REPLY_GRAPH_VERSION",
  ].map((name) => [name, environment[name]?.trim() ?? ""]));
  const hasReplySender = Object.values(catchReplySender).some(Boolean);
  if (hasReplySender || catchRepliesEnabled === "true") {
    assert(Object.values(catchReplySender).every(Boolean),
      "Catch reply sender credential and Graph version must be complete " +
        "or entirely unconfigured");
    const credentialPrefix = secretPrefix +
      "CATCH_WHATSAPP_ACCESS_TOKEN/versions/";
    const credential = catchReplySender.CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION;
    assert(credential.startsWith(credentialPrefix) &&
      /^[1-9][0-9]*$/.test(credential.slice(credentialPrefix.length)),
    "CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION must pin a numeric " +
      "CATCH_WHATSAPP_ACCESS_TOKEN version in this project");
    assert(/^v[1-9][0-9]*\.[0-9]+$/.test(
      catchReplySender.CATCH_WHATSAPP_REPLY_GRAPH_VERSION),
    "CATCH_WHATSAPP_REPLY_GRAPH_VERSION must be an explicit Graph version");
  }
  const catchWabaId = environment.CATCH_WHATSAPP_WABA_ID?.trim() ?? "";
  const catchPhoneNumberId = environment.CATCH_WHATSAPP_PHONE_NUMBER_ID
    ?.trim() ?? "";
  assert(!catchWabaId || /^[0-9]{1,32}$/.test(catchWabaId),
    "CATCH_WHATSAPP_WABA_ID must be a numeric Meta account id");
  assert(!catchPhoneNumberId || /^[0-9]{1,32}$/.test(catchPhoneNumberId),
    "CATCH_WHATSAPP_PHONE_NUMBER_ID must be a numeric Meta phone number id");
  assert(Boolean(catchWabaId) === Boolean(catchPhoneNumberId),
    "Catch WABA and phone number ids must be configured together");
  // The receiver is credential-activated: configured account ids (with the
  // runtime's app secret and verify token) are the only ingress switch.
  const catchWebhookConfigured = Boolean(catchWabaId && catchPhoneNumberId);
  if (hasReplySender) {
    assert(catchWebhookConfigured,
      "Catch WABA and phone number ids are required for the reply sender");
  }
  if (catchConsumersEnabled === "true") {
    assert(catchWebhookConfigured,
      "CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED requires configured webhook account ids");
  }
  if (catchRepliesEnabled === "true") {
    assert(catchWebhookConfigured && catchConsumersEnabled === "true",
      "CATCH_WHATSAPP_REPLIES_ENABLED requires configured ingress and consumers");
  }
  for (const [name, value] of [
    ["CATCH_WHATSAPP_HOST_APP_LINK_ENABLED", catchHostAppLinkEnabled],
    ["CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED", catchHostLeadWelcomeEnabled],
    ["CATCH_WHATSAPP_WALKTHROUGH_BOOKED_ENABLED", catchWalkthroughBookedEnabled],
    ["CATCH_WHATSAPP_DRAFTS_LINK_ENABLED", catchDraftsLinkEnabled],
  ]) {
    if (value === "true") {
      assert(catchRepliesEnabled === "true", `${name} requires CATCH_WHATSAPP_REPLIES_ENABLED`);
    }
  }
  if (catchDraftsReminderEnabled === "true") {
    assert(catchDraftsLinkEnabled === "true",
      "CATCH_WHATSAPP_DRAFTS_REMINDER_ENABLED requires CATCH_WHATSAPP_DRAFTS_LINK_ENABLED");
  }
  if (catchHostLeadWelcomeMetaEnabled === "true") {
    assert(catchHostLeadWelcomeEnabled === "true",
      "CATCH_WHATSAPP_HOST_LEAD_WELCOME_META_ENABLED requires CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED");
  }

  const eventAssistance = {
    EVENT_ASSISTANCE_RCS_ENABLED: normalizedBooleanParam(
      environment, "EVENT_ASSISTANCE_RCS_ENABLED"),
    EVENT_ASSISTANCE_RCS_WEBHOOK_ENABLED: normalizedBooleanParam(
      environment, "EVENT_ASSISTANCE_RCS_WEBHOOK_ENABLED"),
    EVENT_ASSISTANCE_SMS_REPORTS_ENABLED: normalizedBooleanParam(
      environment, "EVENT_ASSISTANCE_SMS_REPORTS_ENABLED"),
  };
  const formDomainTarget = environment.FORM_DOMAIN_CNAME_TARGET?.trim() ?? "";
  assert(!formDomainTarget ||
    /^[a-z0-9](?:[a-z0-9.-]*[a-z0-9])$/.test(formDomainTarget),
  "FORM_DOMAIN_CNAME_TARGET must be a DNS hostname");

  const flightWebhookBaseUrl =
    environment.FLIGHT_WEBHOOK_BASE_URL?.trim() ?? "";
  assert(!flightWebhookBaseUrl || /^https:\/\/[^\s/?#]+/.test(
    flightWebhookBaseUrl),
  "FLIGHT_WEBHOOK_BASE_URL must be an https URL when configured");

  const flightConfigVersion = environment.FLIGHT_PROVIDER_CONFIG_VERSION?.trim() || "";
  assert(!flightConfigVersion || (flightConfigVersion.startsWith(secretPrefix) &&
    /^[A-Za-z0-9_-]{1,255}\/versions\/[1-9][0-9]*$/.test(
      flightConfigVersion.slice(secretPrefix.length))),
  "FLIGHT_PROVIDER_CONFIG_VERSION must pin a secret in this project");

  // Inactive preparation only: a later reviewed rollout must explicitly
  // admit policy materialization. Credentials alone never enable polling.
  assert(!environment.FLIGHT_PROVIDER_POLICY?.trim(),
    "FLIGHT_PROVIDER_POLICY must remain unconfigured in this milestone");

  // Instagram claim verification. The method stays hidden until the owner
  // sets the account and turns it on; the secrets stay in Secret Manager.
  const instagramClaimsEnabled = normalizedBooleanParam(
    environment, "CATCH_INSTAGRAM_CLAIMS_ENABLED");
  const instagramAccountId = environment.CATCH_INSTAGRAM_ACCOUNT_ID?.trim() ?? "";
  const instagramHandle = environment.CATCH_INSTAGRAM_HANDLE?.trim()
    .replace(/^@/, "").toLowerCase() ?? "";
  const instagramGraphVersion =
    environment.CATCH_INSTAGRAM_GRAPH_VERSION?.trim() || "v26.0";
  assert(!instagramAccountId || /^[0-9]{1,32}$/.test(instagramAccountId),
    "CATCH_INSTAGRAM_ACCOUNT_ID must be a numeric Instagram account id");
  assert(!instagramHandle || /^[a-z0-9._]{1,30}$/.test(instagramHandle),
    "CATCH_INSTAGRAM_HANDLE must be an Instagram username");
  assert(/^v[1-9][0-9]*\.[0-9]+$/.test(instagramGraphVersion),
    "CATCH_INSTAGRAM_GRAPH_VERSION must look like v26.0");
  assert(instagramClaimsEnabled === "false" ||
    (instagramAccountId && instagramHandle),
  "CATCH_INSTAGRAM_CLAIMS_ENABLED requires the Instagram account id and handle");
  // Supply Intake reads Instagram profiles through Business Discovery with a
  // pinned system-user token. Blank keeps it off.
  const discoveryCredential = environment.CATCH_INSTAGRAM_DISCOVERY_CREDENTIAL_VERSION?.trim() || "";
  const discoveryPrefix = `projects/${projectId}/secrets/CATCH_INSTAGRAM_DISCOVERY_TOKEN/versions/`;
  assert(!discoveryCredential || discoveryCredential.startsWith(discoveryPrefix) &&
    /^[1-9][0-9]*$/.test(discoveryCredential.slice(discoveryPrefix.length)),
  "CATCH_INSTAGRAM_DISCOVERY_CREDENTIAL_VERSION must pin CATCH_INSTAGRAM_DISCOVERY_TOKEN in this project");
  assert(!discoveryCredential || instagramAccountId,
    "CATCH_INSTAGRAM_DISCOVERY_CREDENTIAL_VERSION requires CATCH_INSTAGRAM_ACCOUNT_ID");

  // Message nominations read stored WhatsApp receipts, so they need the
  // receipt consumers on as well.
  const messageNominationsEnabled = normalizedBooleanParam(
    environment, "SUPPLY_MESSAGE_NOMINATIONS_ENABLED");
  assert(messageNominationsEnabled === "false" || catchConsumersEnabled === "true",
    "SUPPLY_MESSAGE_NOMINATIONS_ENABLED requires CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED");
  // Automatic replies to people messaging Catch use a pinned version of the
  // Catch sender token. Blank keeps replies off; routing still works.
  const autoReplyCredential = environment.CATCH_WHATSAPP_AUTOREPLY_CREDENTIAL_VERSION?.trim() || "";
  const autoReplyPrefix = `projects/${projectId}/secrets/CATCH_WHATSAPP_ACCESS_TOKEN/versions/`;
  assert(!autoReplyCredential || autoReplyCredential.startsWith(autoReplyPrefix) &&
    /^[1-9][0-9]*$/.test(autoReplyCredential.slice(autoReplyPrefix.length)),
  "CATCH_WHATSAPP_AUTOREPLY_CREDENTIAL_VERSION must pin CATCH_WHATSAPP_ACCESS_TOKEN in this project");
  // Supply Intake's handle search uses a pinned SerpApi key; blank keeps it off.
  const serpApiKey = environment.SERPAPI_KEY_VERSION?.trim() || "";
  const serpApiPrefix = `projects/${projectId}/secrets/SERPAPI_API_KEY/versions/`;
  assert(!serpApiKey || serpApiKey.startsWith(serpApiPrefix) &&
    /^[1-9][0-9]*$/.test(serpApiKey.slice(serpApiPrefix.length)),
  "SERPAPI_KEY_VERSION must pin SERPAPI_API_KEY in this project");

  const assistanceReferences = {};
  for (const [name, secret] of [["EVENT_ASSISTANCE_GUEST_KEY_VERSION", "EVENT_ASSISTANCE_GUEST_KEYS"],
    ["EVENT_ASSISTANCE_RCS_WEBHOOK_KEY_VERSION", "EVENT_ASSISTANCE_RCS_WEBHOOK_KEYS"]]) {
    const reference = environment[name]?.trim() || "";
    const prefix = `projects/${projectId}/secrets/${secret}/versions/`;
    assert(!reference || reference.startsWith(prefix) && /^[1-9][0-9]*$/.test(reference.slice(prefix.length)),
      `${name} must pin its expected secret in this project`);
    assistanceReferences[name] = reference || " ";
  }
  // The wedding assistant holds no key: it exchanges the runtime identity's
  // Google ID token through an Anthropic federation rule. Blank params keep
  // it off, and turning it on requires both.
  const programAssistantEnabled = normalizedBooleanParam(
    environment, "PROGRAM_ASSISTANT_ENABLED");
  const federationRuleId = environment.PROGRAM_ASSISTANT_FEDERATION_RULE_ID?.trim() || "";
  const anthropicOrganizationId = environment.ANTHROPIC_ORGANIZATION_ID?.trim() || "";
  assert(!federationRuleId || /^fdrl_[A-Za-z0-9]{1,128}$/.test(federationRuleId),
    "PROGRAM_ASSISTANT_FEDERATION_RULE_ID must be an Anthropic federation rule id (fdrl_...)");
  assert(!anthropicOrganizationId ||
    /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(anthropicOrganizationId),
  "ANTHROPIC_ORGANIZATION_ID must be an Anthropic organization UUID");
  assert(programAssistantEnabled === "false" || federationRuleId && anthropicOrganizationId,
    "PROGRAM_ASSISTANT_ENABLED requires PROGRAM_ASSISTANT_FEDERATION_RULE_ID and ANTHROPIC_ORGANIZATION_ID");
  // Reading a guest's ticket is a step of the assistant, with its own yes.
  const ticketReadingEnabled = normalizedBooleanParam(
    environment, "PROGRAM_TICKET_READING_ENABLED");
  assert(ticketReadingEnabled === "false" || programAssistantEnabled === "true",
    "PROGRAM_TICKET_READING_ENABLED requires PROGRAM_ASSISTANT_ENABLED");
  // Guest payment receipts go out through the messaging bridge, one switch
  // a lane; WhatsApp receipts use the platform number's replies.
  const guestReceiptEmailEnabled = normalizedBooleanParam(
    environment, "GUEST_RECEIPT_EMAIL_ENABLED");
  const guestReceiptWhatsappEnabled = normalizedBooleanParam(
    environment, "GUEST_RECEIPT_WHATSAPP_ENABLED");
  assert(guestReceiptWhatsappEnabled === "false" || catchRepliesEnabled === "true",
    "GUEST_RECEIPT_WHATSAPP_ENABLED requires CATCH_WHATSAPP_REPLIES_ENABLED");
  // Prepaid membership renewal reminders go out through the same bridge, and
  // the lapse of a member who did not renew has its own switch; all three
  // stay off until the owner turns them on.
  const renewalReminderEmailEnabled = normalizedBooleanParam(
    environment, "HOST_MEMBERSHIP_RENEWAL_REMINDER_EMAIL_ENABLED");
  const renewalReminderWhatsappEnabled = normalizedBooleanParam(
    environment, "HOST_MEMBERSHIP_RENEWAL_REMINDER_WHATSAPP_ENABLED");
  assert(renewalReminderWhatsappEnabled === "false" ||
    catchRepliesEnabled === "true",
  "HOST_MEMBERSHIP_RENEWAL_REMINDER_WHATSAPP_ENABLED requires " +
    "CATCH_WHATSAPP_REPLIES_ENABLED");
  const prepaidExpiryEnabled = normalizedBooleanParam(
    environment, "HOST_MEMBERSHIP_PREPAID_EXPIRY_ENABLED");
  // News of a running event for its guests: in the app, and by email for
  // guests the app can't reach, which needs the first switch too.
  const eventRunUpdatesEnabled = normalizedBooleanParam(
    environment, "EVENT_RUN_UPDATES_ENABLED");
  const eventRunUpdateEmailEnabled = normalizedBooleanParam(
    environment, "EVENT_RUN_UPDATE_EMAIL_ENABLED");
  // That a guest's place is booked, and that their event changed, was
  // cancelled or starts soon, and that we are open in a city someone asked
  // about, through the same bridge.
  const eventNoticeEmailEnabled = normalizedBooleanParam(
    environment, "EVENT_NOTICE_EMAIL_ENABLED");
  const noticesByWhatsapp = Object.fromEntries(["EVENT_NOTICE_WHATSAPP_ENABLED",
    "EVENT_REMINDER_WHATSAPP_ENABLED", "CITY_OPENING_WHATSAPP_ENABLED"].map((name) => {
    const enabled = normalizedBooleanParam(environment, name);
    assert(enabled === "false" || catchRepliesEnabled === "true",
      `${name} requires CATCH_WHATSAPP_REPLIES_ENABLED`);
    return [name, enabled];
  }));
  // Requests to pay an event offer off-checkout, through the same bridge.
  const paymentRequestEmailEnabled = normalizedBooleanParam(
    environment, "PAYMENT_REQUEST_EMAIL_ENABLED");
  const paymentRequestWhatsappEnabled = normalizedBooleanParam(
    environment, "PAYMENT_REQUEST_WHATSAPP_ENABLED");
  assert(paymentRequestWhatsappEnabled === "false" ||
    catchRepliesEnabled === "true",
  "PAYMENT_REQUEST_WHATSAPP_ENABLED requires " +
    "CATCH_WHATSAPP_REPLIES_ENABLED");
  // Organizers' own web addresses need our neutral zone and the host in it
  // that their CNAME points at.
  const customDomainsEnabled = normalizedBooleanParam(
    environment, "CUSTOM_DOMAINS_ENABLED");
  const customDomainsTarget =
    environment.CUSTOM_DOMAINS_CNAME_TARGET?.trim() || "";
  const customDomainsZone = environment.CUSTOM_DOMAINS_ZONE_ID?.trim() || "";
  assert(customDomainsTarget === "" ||
    /^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,63}$/.test(
      customDomainsTarget),
  "CUSTOM_DOMAINS_CNAME_TARGET must be a lowercase hostname");
  assert(customDomainsZone === "" || /^[a-f0-9]{32}$/.test(customDomainsZone),
    "CUSTOM_DOMAINS_ZONE_ID must be a Cloudflare zone id");
  const customDomainsToken =
    environment.CUSTOM_DOMAINS_TOKEN_VERSION?.trim() || "";
  const customDomainsPrefix =
    `projects/${projectId}/secrets/CATCH_CUSTOM_DOMAINS_TOKEN/versions/`;
  assert(customDomainsToken === "" ||
    customDomainsToken.startsWith(customDomainsPrefix) &&
    /^[1-9][0-9]*$/.test(customDomainsToken.slice(customDomainsPrefix.length)),
  "CUSTOM_DOMAINS_TOKEN_VERSION must pin CATCH_CUSTOM_DOMAINS_TOKEN in this project");
  assert(customDomainsEnabled === "false" || [customDomainsTarget,
    customDomainsZone, customDomainsToken].every((value) => value !== ""),
  "CUSTOM_DOMAINS_ENABLED requires CUSTOM_DOMAINS_CNAME_TARGET, " +
    "CUSTOM_DOMAINS_ZONE_ID and CUSTOM_DOMAINS_TOKEN_VERSION");
  // Ad conversions stay off unless an environment names a mode and both
  // credentials (docs/ads_conversion_spec.md, Server delivery).
  const adMode = environment.AD_CONVERSIONS_MODE?.trim() || "off";
  const adTokenVersion =
    environment.AD_CONVERSIONS_META_TOKEN_VERSION?.trim() || "";
  const adTestCode = environment.AD_CONVERSIONS_META_TEST_EVENT_CODE?.trim() || "";
  const adServiceAccount =
    environment.AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT?.trim() || "";
  assert(["off", "validate", "live"].includes(adMode),
    "AD_CONVERSIONS_MODE must be off, validate or live");
  const adTokenPrefix = `projects/${projectId}/secrets/CATCH_META_ADS_TOKEN/versions/`;
  assert(!adTokenVersion || adTokenVersion.startsWith(adTokenPrefix) &&
    /^[1-9][0-9]*$/.test(adTokenVersion.slice(adTokenPrefix.length)),
  "AD_CONVERSIONS_META_TOKEN_VERSION must pin CATCH_META_ADS_TOKEN in this project");
  assert(!adTestCode || /^TEST[A-Z0-9]{3,32}$/.test(adTestCode),
    "AD_CONVERSIONS_META_TEST_EVENT_CODE must be a Meta test-event code");
  // A suffix comparison, not a regex built from the project id argument.
  const adServiceAccountDomain = `@${projectId}.iam.gserviceaccount.com`;
  assert(!adServiceAccount ||
    adServiceAccount.endsWith(adServiceAccountDomain) &&
      /^[a-z][a-z0-9-]{4,28}$/.test(
        adServiceAccount.slice(0, -adServiceAccountDomain.length)),
  "AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT must be a service account in this project");
  assert(adMode === "off" || adTokenVersion && adServiceAccount,
    "AD_CONVERSIONS_MODE requires the Meta token version and Google service account");
  // The host customer list stays off unless an environment turns it on; it
  // uploads with the same pinned CatchAds token (docs/ads_conversion_spec.md,
  // Customer lists).
  const audiencesMode = environment.AD_AUDIENCES_MODE?.trim() || "off";
  assert(["off", "live"].includes(audiencesMode),
    "AD_AUDIENCES_MODE must be off or live");
  assert(audiencesMode === "off" || adTokenVersion,
    "AD_AUDIENCES_MODE live requires AD_CONVERSIONS_META_TOKEN_VERSION");
  // The daily ad spend import stays off unless an environment turns it on;
  // it reads Meta with the same pinned CatchAds token and Google Ads as the
  // same ads service account (functions/src/domain/payments/money/adSpendImport.ts).
  const spendImportMode = environment.AD_SPEND_IMPORT_MODE?.trim() || "off";
  assert(["off", "live"].includes(spendImportMode),
    "AD_SPEND_IMPORT_MODE must be off or live");
  assert(spendImportMode === "off" || adTokenVersion && adServiceAccount,
    "AD_SPEND_IMPORT_MODE live requires AD_CONVERSIONS_META_TOKEN_VERSION and AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT");
  // Meta host lead forms: one pinned webhook credential and numeric page IDs.
  const leadgenCredential = environment.META_LEADGEN_CREDENTIAL_VERSION?.trim() || "";
  const leadgenPages = environment.META_LEADGEN_PAGE_IDS?.trim() || "";
  const leadgenPrefix = `projects/${projectId}/secrets/CATCH_META_LEADGEN_WEBHOOK/versions/`;
  assert(!leadgenCredential || leadgenCredential.startsWith(leadgenPrefix) &&
    /^[1-9][0-9]*$/.test(leadgenCredential.slice(leadgenPrefix.length)),
  "META_LEADGEN_CREDENTIAL_VERSION must pin CATCH_META_LEADGEN_WEBHOOK in this project");
  assert(!leadgenPages || /^[0-9]{5,20}(,[0-9]{5,20})*$/.test(leadgenPages.replace(/\s+/g, "")),
    "META_LEADGEN_PAGE_IDS must be comma-separated Facebook page IDs");
  const params = {
    // Distinct names coexist with the SecretParams in immutable older packages.
    ALGOLIA_APPLICATION_ID: algoliaApplicationId,
    RAZORPAY_PUBLIC_KEY_ID: razorpayPublicKeyId,
    RAZORPAY_PLATFORM_PAYMENT_CONFIG_VERSION: platformVersion || " ",
    // Quoted whitespace satisfies legacy Firebase parameter discovery while
    // remaining unconfigured under the source-owned trim checks.
    META_WHATSAPP_APP_ID: appId || " ",
    META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID: configId || " ",
    META_WHATSAPP_GRAPH_VERSION: graphVersion,
    META_WHATSAPP_ENABLED: enabled,
    // Derived, never read from the environment: Functions packages built
    // before the receiver became credential-activated still declare it.
    // Remove once no such package can be promoted (CAT-186).
    CATCH_WHATSAPP_WEBHOOK_ENABLED: catchWebhookConfigured ? "true" : "false",
    CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED: catchConsumersEnabled,
    CATCH_WHATSAPP_REPLIES_ENABLED: catchRepliesEnabled,
    CATCH_WHATSAPP_HOST_APP_LINK_ENABLED: catchHostAppLinkEnabled,
    CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED: catchHostLeadWelcomeEnabled,
    CATCH_WHATSAPP_HOST_LEAD_WELCOME_META_ENABLED: catchHostLeadWelcomeMetaEnabled,
    CATCH_WHATSAPP_WALKTHROUGH_BOOKED_ENABLED: catchWalkthroughBookedEnabled,
    CATCH_WHATSAPP_DRAFTS_LINK_ENABLED: catchDraftsLinkEnabled,
    CATCH_WHATSAPP_DRAFTS_REMINDER_ENABLED: catchDraftsReminderEnabled,
    CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION:
      catchReplySender.CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION || " ",
    CATCH_WHATSAPP_REPLY_GRAPH_VERSION:
      catchReplySender.CATCH_WHATSAPP_REPLY_GRAPH_VERSION || " ",
    CATCH_WHATSAPP_WABA_ID: catchWabaId || " ",
    CATCH_WHATSAPP_PHONE_NUMBER_ID: catchPhoneNumberId || " ",
    CATCH_INSTAGRAM_CLAIMS_ENABLED: instagramClaimsEnabled,
    CATCH_INSTAGRAM_ACCOUNT_ID: instagramAccountId || " ",
    CATCH_INSTAGRAM_HANDLE: instagramHandle || " ",
    CATCH_INSTAGRAM_GRAPH_VERSION: instagramGraphVersion,
    CATCH_INSTAGRAM_DISCOVERY_CREDENTIAL_VERSION: discoveryCredential || " ",
    SUPPLY_MESSAGE_NOMINATIONS_ENABLED: messageNominationsEnabled,
    CATCH_WHATSAPP_AUTOREPLY_CREDENTIAL_VERSION: autoReplyCredential || " ",
    SERPAPI_KEY_VERSION: serpApiKey || " ",
    ...eventAssistance,
    // Blank preserves a fail-closed callable until hosting is provisioned.
    FORM_DOMAIN_CNAME_TARGET: formDomainTarget || " ",
    // Empty lets the function derive the URL from GCLOUD_PROJECT.
    FLIGHT_WEBHOOK_BASE_URL: flightWebhookBaseUrl || " ",
    FLIGHT_PROVIDER_CONFIG_VERSION: flightConfigVersion || " ",
    FLIGHT_PROVIDER_POLICY: " ",
    ...assistanceReferences,
    PROGRAM_ASSISTANT_ENABLED: programAssistantEnabled,
    PROGRAM_ASSISTANT_FEDERATION_RULE_ID: federationRuleId || " ",
    PROGRAM_TICKET_READING_ENABLED: ticketReadingEnabled,
    ANTHROPIC_ORGANIZATION_ID: anthropicOrganizationId || " ",
    AD_CONVERSIONS_MODE: adMode,
    AD_CONVERSIONS_META_TOKEN_VERSION: adTokenVersion || " ",
    AD_CONVERSIONS_META_TEST_EVENT_CODE: adTestCode || " ",
    AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT: adServiceAccount || " ",
    AD_AUDIENCES_MODE: audiencesMode,
    AD_SPEND_IMPORT_MODE: spendImportMode,
    META_LEADGEN_CREDENTIAL_VERSION: leadgenCredential || " ",
    META_LEADGEN_PAGE_IDS: leadgenPages.replace(/\s+/g, "") || " ",
    GUEST_RECEIPT_EMAIL_ENABLED: guestReceiptEmailEnabled,
    GUEST_RECEIPT_WHATSAPP_ENABLED: guestReceiptWhatsappEnabled,
    HOST_MEMBERSHIP_RENEWAL_REMINDER_EMAIL_ENABLED:
      renewalReminderEmailEnabled,
    HOST_MEMBERSHIP_RENEWAL_REMINDER_WHATSAPP_ENABLED:
      renewalReminderWhatsappEnabled,
    HOST_MEMBERSHIP_PREPAID_EXPIRY_ENABLED: prepaidExpiryEnabled,
    EVENT_RUN_UPDATES_ENABLED: eventRunUpdatesEnabled,
    EVENT_RUN_UPDATE_EMAIL_ENABLED: eventRunUpdateEmailEnabled,
    EVENT_NOTICE_EMAIL_ENABLED: eventNoticeEmailEnabled,
    ...noticesByWhatsapp,
    PAYMENT_REQUEST_EMAIL_ENABLED: paymentRequestEmailEnabled,
    PAYMENT_REQUEST_WHATSAPP_ENABLED: paymentRequestWhatsappEnabled,
    CUSTOM_DOMAINS_ENABLED: customDomainsEnabled,
    CUSTOM_DOMAINS_CNAME_TARGET: customDomainsTarget || " ",
    CUSTOM_DOMAINS_ZONE_ID: customDomainsZone || " ",
    CUSTOM_DOMAINS_TOKEN_VERSION: customDomainsToken || " ",
  };
  assert(
    Object.keys(params).join(",") === materializedNonSecretParams.join(","),
    "materialized params drifted from materializedNonSecretParams");
  return params;
}

const referenceNames = Object.freeze([
  "RAZORPAY_PLATFORM_PAYMENT_CONFIG_VERSION",
  "FLIGHT_PROVIDER_CONFIG_VERSION", "CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION",
  "EVENT_ASSISTANCE_GUEST_KEY_VERSION", "EVENT_ASSISTANCE_RCS_WEBHOOK_KEY_VERSION",
]);
const activationNames = Object.freeze([
  "CATCH_WHATSAPP_REPLIES_ENABLED", "EVENT_ASSISTANCE_RCS_WEBHOOK_ENABLED", "FLIGHT_PROVIDER_POLICY",
]);
function paramsContents(params) {
  return Object.entries(params).map(([key, value]) => `${key}=${JSON.stringify(value)}`).join("\n") + "\n";
}

export function functionsParamsProvenance({projectId, sourceSha, environment = process.env}) {
  assert(/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/u.test(projectId), "invalid Firebase project id");
  assert(/^[a-f0-9]{40}$/u.test(sourceSha ?? ""), "an exact source SHA is required for provenance");
  const params = normalizedProviderParams(environment, projectId);
  // No arbitrary environment entries or parameter values can enter this receipt.
  return {version: 1, projectId, sourceSha,
    paramsSha256: createHash("sha256").update(paramsContents(params)).digest("hex"),
    names: materializedNonSecretParams.map((name) => ({name,
      source: name === "FLIGHT_PROVIDER_POLICY" ? "source-disabled" :
        name !== "CATCH_WHATSAPP_WEBHOOK_ENABLED" && environment[name]?.trim() ?
          "deployment-environment" : "source-default"})),
    references: Object.fromEntries(referenceNames.map((name) => [name, params[name].trim() || null])),
    activation: Object.fromEntries(activationNames.map((name) => [name, name === "FLIGHT_PROVIDER_POLICY" ? Boolean(params[name].trim()) : params[name] === "true"])),
  };
}

function writePrivateOutput(outputPath, contents) {
  const descriptor = fs.openSync(outputPath,
    fs.constants.O_WRONLY | fs.constants.O_CREAT | fs.constants.O_TRUNC | fs.constants.O_NOFOLLOW, 0o600);
  try { fs.fchmodSync(descriptor, 0o600); fs.writeFileSync(descriptor, contents, "utf8"); }
  finally { fs.closeSync(descriptor); }
}

export function prepareFunctionsParamsForDeploy({
  functionsDir,
  projectId,
  environment = process.env,
  expectedProvenance,
  sourceSha,
}) {
  assert(/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(projectId),
    "invalid Firebase project id");
  const resolvedFunctionsDir = fs.realpathSync(functionsDir);
  assert(fs.statSync(resolvedFunctionsDir).isDirectory(),
    "Functions deploy path must be a directory");
  assert(fs.existsSync(path.join(resolvedFunctionsDir, "package.json")),
    "Functions deploy path must contain package.json");
  assert(environment.CATCH_DEPLOY_CONFIG_SHA256 === undefined,
    "CATCH_DEPLOY_CONFIG_SHA256 is reserved for verified materialization");
  const params = normalizedProviderParams(environment, projectId);
  const outputPath = path.join(resolvedFunctionsDir, `.env.${projectId}`);
  const contents = paramsContents(params);
  if (expectedProvenance !== undefined) {
    const actual = functionsParamsProvenance({projectId, sourceSha, environment});
    assert(JSON.stringify(actual) === JSON.stringify(expectedProvenance),
      "Deployment parameter provenance changed after readiness; repeat preflight");
  }
  const verifiedContents = expectedProvenance !== undefined ?
    contents + `CATCH_DEPLOY_CONFIG_SHA256=${JSON.stringify(expectedProvenance.paramsSha256)}\n` : contents;
  writePrivateOutput(outputPath, verifiedContents);
  return {outputPath, enabled: params.META_WHATSAPP_ENABLED === "true"};
}

function runCli() {
  if (process.argv.includes("--provenance-only")) {
    const receipt = functionsParamsProvenance({projectId: option("--project"), sourceSha: option("--source-sha")});
    writePrivateOutput(path.resolve(option("--output")), JSON.stringify(receipt, null, 2) + "\n");
    console.log("Wrote names/reference-only Functions parameter provenance.");
    return;
  }
  let expectedProvenance;
  if (process.argv.includes("--provenance")) {
    try { expectedProvenance = JSON.parse(fs.readFileSync(option("--provenance"), "utf8")); }
    catch { throw new Error("Invalid Functions parameter provenance file."); }
  }
  const result = prepareFunctionsParamsForDeploy({
    functionsDir: path.resolve(option("--functions-dir")), projectId: option("--project"),
    ...(process.argv.includes("--provenance") ? {expectedProvenance, sourceSha: option("--source-sha")} : {}),
  });
  console.log(`Materialized non-secret Functions params; Meta enabled: ${result.enabled}.`);
}

if (process.argv[1] === fileURLToPath(import.meta.url)) runCli();
