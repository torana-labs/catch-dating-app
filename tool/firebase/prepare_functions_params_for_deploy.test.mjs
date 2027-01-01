import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import {fileURLToPath} from "node:url";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";

import {prepareFunctionsParamsForDeploy, functionsParamsProvenance} from
  "./prepare_functions_params_for_deploy.mjs";
import {brand} from "@catch/brand";

const publicIds = {
  ALGOLIA_APPLICATION_ID: "CATCHDEV01",
  RAZORPAY_PUBLIC_KEY_ID: "rzp_test_example123",
};

function fixture() {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), "catch-params-"));
  fs.writeFileSync(path.join(directory, "package.json"), "{}\n");
  return directory;
}

test("disabled legacy Meta params remain visibly unconfigured", () => {
  const functionsDir = fixture();
  const result = prepareFunctionsParamsForDeploy({
    functionsDir,
    projectId: "catchdates-dev",
    environment: publicIds,
  });
  assert.equal(result.enabled, false);
  assert.equal(path.basename(result.outputPath), ".env.catchdates-dev");
  assert.equal(fs.readFileSync(result.outputPath, "utf8"), [
    'ALGOLIA_APPLICATION_ID="CATCHDEV01"',
    'RAZORPAY_PUBLIC_KEY_ID="rzp_test_example123"',
    'RAZORPAY_PLATFORM_PAYMENT_CONFIG_VERSION=" "',
    "META_WHATSAPP_APP_ID=\" \"",
    "META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID=\" \"",
    "META_WHATSAPP_GRAPH_VERSION=\"v23.0\"",
    "META_WHATSAPP_ENABLED=\"false\"",
    'CATCH_WHATSAPP_WEBHOOK_ENABLED="false"',
    'CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED="false"',
    'CATCH_WHATSAPP_REPLIES_ENABLED="false"',
    'CATCH_WHATSAPP_HOST_APP_LINK_ENABLED="false"',
    'CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED="false"',
    'CATCH_WHATSAPP_HOST_LEAD_WELCOME_META_ENABLED="false"',
    'CATCH_WHATSAPP_WALKTHROUGH_BOOKED_ENABLED="false"',
    'CATCH_WHATSAPP_DRAFTS_LINK_ENABLED="false"',
    'CATCH_WHATSAPP_DRAFTS_REMINDER_ENABLED="false"',
    'CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION=" "',
    'CATCH_WHATSAPP_REPLY_GRAPH_VERSION=" "',
    'CATCH_WHATSAPP_WABA_ID=" "',
    'CATCH_WHATSAPP_PHONE_NUMBER_ID=" "',
    'CATCH_INSTAGRAM_CLAIMS_ENABLED="false"',
    'CATCH_INSTAGRAM_ACCOUNT_ID=" "',
    'CATCH_INSTAGRAM_HANDLE=" "',
    'CATCH_INSTAGRAM_GRAPH_VERSION="v26.0"',
    'CATCH_INSTAGRAM_DISCOVERY_CREDENTIAL_VERSION=" "',
    'SUPPLY_MESSAGE_NOMINATIONS_ENABLED="false"',
    'CATCH_WHATSAPP_AUTOREPLY_CREDENTIAL_VERSION=" "',
    'SERPAPI_KEY_VERSION=" "',
    'EVENT_ASSISTANCE_RCS_ENABLED="false"',
    'EVENT_ASSISTANCE_RCS_WEBHOOK_ENABLED="false"',
    'EVENT_ASSISTANCE_SMS_REPORTS_ENABLED="false"',
    'FORM_DOMAIN_CNAME_TARGET=" "',
    'FLIGHT_WEBHOOK_BASE_URL=" "',
    'FLIGHT_PROVIDER_CONFIG_VERSION=" "',
    'FLIGHT_PROVIDER_POLICY=" "',
    'EVENT_ASSISTANCE_GUEST_KEY_VERSION=" "',
    'EVENT_ASSISTANCE_RCS_WEBHOOK_KEY_VERSION=" "',
    'PROGRAM_ASSISTANT_ENABLED="false"',
    'PROGRAM_ASSISTANT_FEDERATION_RULE_ID=" "',
    'PROGRAM_TICKET_READING_ENABLED="false"',
    'ANTHROPIC_ORGANIZATION_ID=" "',
    'AD_CONVERSIONS_MODE="off"',
    'AD_CONVERSIONS_META_TOKEN_VERSION=" "',
    'AD_CONVERSIONS_META_TEST_EVENT_CODE=" "',
    'AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT=" "',
    'AD_AUDIENCES_MODE="off"',
    'AD_SPEND_IMPORT_MODE="off"',
    'META_LEADGEN_CREDENTIAL_VERSION=" "',
    'META_LEADGEN_PAGE_IDS=" "',
    'GUEST_RECEIPT_EMAIL_ENABLED="false"',
    'GUEST_RECEIPT_WHATSAPP_ENABLED="false"',
    'HOST_MEMBERSHIP_RENEWAL_REMINDER_EMAIL_ENABLED="false"',
    'HOST_MEMBERSHIP_RENEWAL_REMINDER_WHATSAPP_ENABLED="false"',
    'HOST_MEMBERSHIP_PREPAID_EXPIRY_ENABLED="false"',
    'EVENT_RUN_UPDATES_ENABLED="false"',
    'EVENT_RUN_UPDATE_EMAIL_ENABLED="false"',
    'EVENT_NOTICE_EMAIL_ENABLED="false"',
    'EVENT_NOTICE_WHATSAPP_ENABLED="false"',
    'EVENT_REMINDER_WHATSAPP_ENABLED="false"',
    'CITY_OPENING_WHATSAPP_ENABLED="false"',
    'PAYMENT_REQUEST_EMAIL_ENABLED="false"',
    'PAYMENT_REQUEST_WHATSAPP_ENABLED="false"',
    'CUSTOM_DOMAINS_ENABLED="false"',
    'CUSTOM_DOMAINS_CNAME_TARGET=" "',
    'CUSTOM_DOMAINS_ZONE_ID=" "',
    'CUSTOM_DOMAINS_TOKEN_VERSION=" "',
    "",
  ].join("\n"));
  assert.equal(fs.statSync(result.outputPath).mode & 0o777, 0o600);
});

test("empty GitHub repository variables default Meta to disabled", () => {
  const functionsDir = fixture();
  const result = prepareFunctionsParamsForDeploy({
    functionsDir,
    projectId: "catchdates-dev",
    environment: {
      ...publicIds,
      META_WHATSAPP_ENABLED: "",
      META_WHATSAPP_APP_ID: "",
      META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID: "",
      META_WHATSAPP_GRAPH_VERSION: "",
    },
  });
  assert.equal(result.enabled, false);
  assert.equal(fs.readFileSync(result.outputPath, "utf8"), [
    'ALGOLIA_APPLICATION_ID="CATCHDEV01"',
    'RAZORPAY_PUBLIC_KEY_ID="rzp_test_example123"',
    'RAZORPAY_PLATFORM_PAYMENT_CONFIG_VERSION=" "',
    "META_WHATSAPP_APP_ID=\" \"",
    "META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID=\" \"",
    "META_WHATSAPP_GRAPH_VERSION=\"v23.0\"",
    "META_WHATSAPP_ENABLED=\"false\"",
    'CATCH_WHATSAPP_WEBHOOK_ENABLED="false"',
    'CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED="false"',
    'CATCH_WHATSAPP_REPLIES_ENABLED="false"',
    'CATCH_WHATSAPP_HOST_APP_LINK_ENABLED="false"',
    'CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED="false"',
    'CATCH_WHATSAPP_HOST_LEAD_WELCOME_META_ENABLED="false"',
    'CATCH_WHATSAPP_WALKTHROUGH_BOOKED_ENABLED="false"',
    'CATCH_WHATSAPP_DRAFTS_LINK_ENABLED="false"',
    'CATCH_WHATSAPP_DRAFTS_REMINDER_ENABLED="false"',
    'CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION=" "',
    'CATCH_WHATSAPP_REPLY_GRAPH_VERSION=" "',
    'CATCH_WHATSAPP_WABA_ID=" "',
    'CATCH_WHATSAPP_PHONE_NUMBER_ID=" "',
    'CATCH_INSTAGRAM_CLAIMS_ENABLED="false"',
    'CATCH_INSTAGRAM_ACCOUNT_ID=" "',
    'CATCH_INSTAGRAM_HANDLE=" "',
    'CATCH_INSTAGRAM_GRAPH_VERSION="v26.0"',
    'CATCH_INSTAGRAM_DISCOVERY_CREDENTIAL_VERSION=" "',
    'SUPPLY_MESSAGE_NOMINATIONS_ENABLED="false"',
    'CATCH_WHATSAPP_AUTOREPLY_CREDENTIAL_VERSION=" "',
    'SERPAPI_KEY_VERSION=" "',
    'EVENT_ASSISTANCE_RCS_ENABLED="false"',
    'EVENT_ASSISTANCE_RCS_WEBHOOK_ENABLED="false"',
    'EVENT_ASSISTANCE_SMS_REPORTS_ENABLED="false"',
    'FORM_DOMAIN_CNAME_TARGET=" "',
    'FLIGHT_WEBHOOK_BASE_URL=" "',
    'FLIGHT_PROVIDER_CONFIG_VERSION=" "',
    'FLIGHT_PROVIDER_POLICY=" "',
    'EVENT_ASSISTANCE_GUEST_KEY_VERSION=" "',
    'EVENT_ASSISTANCE_RCS_WEBHOOK_KEY_VERSION=" "',
    'PROGRAM_ASSISTANT_ENABLED="false"',
    'PROGRAM_ASSISTANT_FEDERATION_RULE_ID=" "',
    'PROGRAM_TICKET_READING_ENABLED="false"',
    'ANTHROPIC_ORGANIZATION_ID=" "',
    'AD_CONVERSIONS_MODE="off"',
    'AD_CONVERSIONS_META_TOKEN_VERSION=" "',
    'AD_CONVERSIONS_META_TEST_EVENT_CODE=" "',
    'AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT=" "',
    'AD_AUDIENCES_MODE="off"',
    'AD_SPEND_IMPORT_MODE="off"',
    'META_LEADGEN_CREDENTIAL_VERSION=" "',
    'META_LEADGEN_PAGE_IDS=" "',
    'GUEST_RECEIPT_EMAIL_ENABLED="false"',
    'GUEST_RECEIPT_WHATSAPP_ENABLED="false"',
    'HOST_MEMBERSHIP_RENEWAL_REMINDER_EMAIL_ENABLED="false"',
    'HOST_MEMBERSHIP_RENEWAL_REMINDER_WHATSAPP_ENABLED="false"',
    'HOST_MEMBERSHIP_PREPAID_EXPIRY_ENABLED="false"',
    'EVENT_RUN_UPDATES_ENABLED="false"',
    'EVENT_RUN_UPDATE_EMAIL_ENABLED="false"',
    'EVENT_NOTICE_EMAIL_ENABLED="false"',
    'EVENT_NOTICE_WHATSAPP_ENABLED="false"',
    'EVENT_REMINDER_WHATSAPP_ENABLED="false"',
    'CITY_OPENING_WHATSAPP_ENABLED="false"',
    'PAYMENT_REQUEST_EMAIL_ENABLED="false"',
    'PAYMENT_REQUEST_WHATSAPP_ENABLED="false"',
    'CUSTOM_DOMAINS_ENABLED="false"',
    'CUSTOM_DOMAINS_CNAME_TARGET=" "',
    'CUSTOM_DOMAINS_ZONE_ID=" "',
    'CUSTOM_DOMAINS_TOKEN_VERSION=" "',
    "",
  ].join("\n"));
});

test("enabled provider requires and preserves real non-secret ids", () => {
  const functionsDir = fixture();
  const environment = {
    ...publicIds,
    META_WHATSAPP_ENABLED: "true",
    META_WHATSAPP_APP_ID: "12345",
    META_WHATSAPP_EMBEDDED_SIGNUP_CONFIG_ID: "67890",
    META_WHATSAPP_GRAPH_VERSION: "v24.0",
  };
  const result = prepareFunctionsParamsForDeploy({
    functionsDir,
    projectId: "catchdates-prod",
    environment,
  });
  assert.equal(result.enabled, true);
  const contents = fs.readFileSync(result.outputPath, "utf8");
  assert.match(contents, /META_WHATSAPP_APP_ID="12345"/);
  assert.match(contents, /META_WHATSAPP_ENABLED="true"/);
});

test("custom form target is operator supplied and otherwise disabled", () => {
  const functionsDir = fixture();
  const result = prepareFunctionsParamsForDeploy({
    functionsDir, projectId: "catchdates-dev",
    environment: {...publicIds,
      FORM_DOMAIN_CNAME_TARGET: `custom.${brand.web.domain}`},
  });
  assert.match(fs.readFileSync(result.outputPath, "utf8"),
    new RegExp(`FORM_DOMAIN_CNAME_TARGET="custom\\.${brand.web.domain.replaceAll(".", "\\.")}"`, "u"));
  assert.throws(() => prepareFunctionsParamsForDeploy({
    functionsDir, projectId: "catchdates-dev",
    environment: {...publicIds,
      FORM_DOMAIN_CNAME_TARGET: "attacker.example/path"},
  }));
});

test("provider enablement without real ids fails closed", () => {
  assert.throws(() => prepareFunctionsParamsForDeploy({
    functionsDir: fixture(),
    projectId: "catchdates-prod",
    environment: {...publicIds, META_WHATSAPP_ENABLED: "true"},
  }), /real Meta app and embedded-signup config ids are required/);
});

test("invalid project names and parameter shapes are rejected", () => {
  assert.throws(() => prepareFunctionsParamsForDeploy({
    functionsDir: fixture(),
    projectId: "../prod",
    environment: publicIds,
  }), /invalid Firebase project id/);
  assert.throws(() => prepareFunctionsParamsForDeploy({
    functionsDir: fixture(),
    projectId: "catchdates-prod",
    environment: {...publicIds, META_WHATSAPP_GRAPH_VERSION: "latest"},
  }), /must look like v23.0/);
});

test("plain provider ids never collide with legacy secret parameter names", () => {
  const result = prepareFunctionsParamsForDeploy({
    functionsDir: fixture(),
    projectId: "catchdates-dev",
    environment: {
      ...publicIds,
      ALGOLIA_APP_ID: "legacy-id",
      RAZORPAY_KEY_ID: "legacy-key-id",
      ALGOLIA_SEARCH_API_KEY: "must-not-be-emitted",
      RAZORPAY_KEY_SECRET: "must-not-be-emitted",
    },
  });
  const contents = fs.readFileSync(result.outputPath, "utf8");
  assert.match(contents, /ALGOLIA_APPLICATION_ID="CATCHDEV01"/);
  assert.match(contents, /RAZORPAY_PUBLIC_KEY_ID="rzp_test_example123"/);
  assert.doesNotMatch(contents,
    /ALGOLIA_APP_ID=|RAZORPAY_KEY_ID=|API_KEY=|KEY_SECRET=|must-not-be-emitted/);
});

test("missing or unsafe public provider ids fail before writing deployment config", () => {
  for (const environment of [
    {},
    {...publicIds, ALGOLIA_APPLICATION_ID: ""},
    {...publicIds, ALGOLIA_APPLICATION_ID: "INVALID\nENV"},
    {...publicIds, RAZORPAY_PUBLIC_KEY_ID: ""},
    {...publicIds, RAZORPAY_PUBLIC_KEY_ID: "rzp_test_key\nINJECTED=value"},
  ]) {
    const functionsDir = fixture();
    assert.throws(() => prepareFunctionsParamsForDeploy({
      functionsDir,
      projectId: "catchdates-dev",
      environment,
    }), /ALGOLIA_APPLICATION_ID|RAZORPAY_PUBLIC_KEY_ID/);
    assert.equal(fs.existsSync(path.join(functionsDir, ".env.catchdates-dev")),
      false);
  }
});

test("event assistance flags default false and accept explicit enablement", () => {
  const functionsDir = fixture();
  const result = prepareFunctionsParamsForDeploy({
    functionsDir,
    projectId: "catchdates-dev",
    environment: {
      ...publicIds,
      EVENT_ASSISTANCE_RCS_ENABLED: " TRUE ",
      EVENT_ASSISTANCE_RCS_WEBHOOK_ENABLED: "true",
    },
  });
  const contents = fs.readFileSync(result.outputPath, "utf8");
  assert.match(contents, /EVENT_ASSISTANCE_RCS_ENABLED="true"/);
  assert.match(contents, /EVENT_ASSISTANCE_RCS_WEBHOOK_ENABLED="true"/);
  assert.match(contents, /EVENT_ASSISTANCE_SMS_REPORTS_ENABLED="false"/);
});

test("event assistance flags reject non-boolean values before writing", () => {
  const functionsDir = fixture();
  assert.throws(() => prepareFunctionsParamsForDeploy({
    functionsDir,
    projectId: "catchdates-dev",
    environment: {
      ...publicIds,
      EVENT_ASSISTANCE_SMS_REPORTS_ENABLED: "1",
    },
  }), /EVENT_ASSISTANCE_SMS_REPORTS_ENABLED must be true or false/);
  assert.equal(fs.existsSync(path.join(functionsDir, ".env.catchdates-dev")),
    false);
});

test("Instagram claims switch on only with Catch's account and handle", () => {
  const functionsDir = fixture();
  const result = prepareFunctionsParamsForDeploy({
    functionsDir,
    projectId: "catchdates-dev",
    environment: {
      ...publicIds,
      CATCH_INSTAGRAM_CLAIMS_ENABLED: "true",
      CATCH_INSTAGRAM_ACCOUNT_ID: "17841400000000001",
      CATCH_INSTAGRAM_HANDLE: `@${brand.social.instagramHandle.toUpperCase()}`,
    },
  });
  const contents = fs.readFileSync(result.outputPath, "utf8");
  assert.match(contents, /CATCH_INSTAGRAM_CLAIMS_ENABLED="true"/);
  assert.match(contents, /CATCH_INSTAGRAM_ACCOUNT_ID="17841400000000001"/);
  assert.ok(contents.includes(`CATCH_INSTAGRAM_HANDLE="${brand.social.instagramHandle}"`));
  for (const [environment, message] of [
    [{CATCH_INSTAGRAM_CLAIMS_ENABLED: "true"},
      /requires the Instagram account id and handle/],
    [{CATCH_INSTAGRAM_ACCOUNT_ID: "@catch"}, /numeric Instagram account id/],
    [{CATCH_INSTAGRAM_GRAPH_VERSION: "latest"}, /must look like v26.0/],
  ]) {
    assert.throws(() => prepareFunctionsParamsForDeploy({
      functionsDir: fixture(), projectId: "catchdates-dev",
      environment: {...publicIds, ...environment},
    }), message);
  }
});

test("Instagram discovery pins a project-local token and needs Catch's account", () => {
  const version = "projects/catchdates-dev/secrets/CATCH_INSTAGRAM_DISCOVERY_TOKEN/versions/3";
  const result = prepareFunctionsParamsForDeploy({
    functionsDir: fixture(), projectId: "catchdates-dev",
    environment: {...publicIds, CATCH_INSTAGRAM_ACCOUNT_ID: "17841400000000001",
      CATCH_INSTAGRAM_DISCOVERY_CREDENTIAL_VERSION: version},
  });
  assert.match(fs.readFileSync(result.outputPath, "utf8"),
    new RegExp(`CATCH_INSTAGRAM_DISCOVERY_CREDENTIAL_VERSION="${version}"`));
  for (const [environment, message] of [
    [{CATCH_INSTAGRAM_ACCOUNT_ID: "17841400000000001",
      CATCH_INSTAGRAM_DISCOVERY_CREDENTIAL_VERSION: version.replace("catchdates-dev", "catch-dating-app-64e51")},
    /must pin CATCH_INSTAGRAM_DISCOVERY_TOKEN in this project/],
    [{CATCH_INSTAGRAM_DISCOVERY_CREDENTIAL_VERSION: version}, /requires CATCH_INSTAGRAM_ACCOUNT_ID/],
  ]) {
    assert.throws(() => prepareFunctionsParamsForDeploy({
      functionsDir: fixture(), projectId: "catchdates-dev",
      environment: {...publicIds, ...environment},
    }), message);
  }
});

test("flight provider config is opt-in and pins only a project-local version", () => {
  const version = "projects/catchdates-dev/secrets/FLIGHT_PROVIDER/versions/12";
  const result = prepareFunctionsParamsForDeploy({
    functionsDir: fixture(), projectId: "catchdates-dev",
    environment: {...publicIds, FLIGHT_PROVIDER_CONFIG_VERSION: version},
  });
  assert.ok(fs.readFileSync(result.outputPath, "utf8").includes(
    `FLIGHT_PROVIDER_CONFIG_VERSION="${version}"`));
  for (const value of [version.replace("catchdates-dev", "catchdates-prod"),
    version.replace("/12", "/latest"), "private-secret-value", `${version}\nx=y`]) {
    const functionsDir = fixture();
    assert.throws(() => prepareFunctionsParamsForDeploy({
      functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, FLIGHT_PROVIDER_CONFIG_VERSION: value},
    }), /must pin a secret in this project/);
    assert.equal(fs.existsSync(path.join(functionsDir, ".env.catchdates-dev")),
      false);
  }
});

test("platform Route config is opt-in and pins only a project-local version", () => {
  const version = "projects/catchdates-dev/secrets/PLATFORM_PAYMENTS/versions/12";
  const result = prepareFunctionsParamsForDeploy({
    functionsDir: fixture(), projectId: "catchdates-dev",
    environment: {...publicIds, RAZORPAY_PLATFORM_PAYMENT_CONFIG_VERSION: version},
  });
  assert.ok(fs.readFileSync(result.outputPath, "utf8").includes(
    `RAZORPAY_PLATFORM_PAYMENT_CONFIG_VERSION="${version}"`));
  for (const value of [version.replace("catchdates-dev", "catchdates-prod"),
    version.replace("/12", "/latest"), "private-secret-value", `${version}\nx=y`]) {
    const functionsDir = fixture();
    assert.throws(() => prepareFunctionsParamsForDeploy({
      functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, RAZORPAY_PLATFORM_PAYMENT_CONFIG_VERSION: value},
    }), /must pin a secret in this project/);
    assert.equal(fs.existsSync(path.join(functionsDir, ".env.catchdates-dev")),
      false);
  }
});


test("configured Catch account ids activate the receiver and never write secrets", () => {
  const result = prepareFunctionsParamsForDeploy({
    functionsDir: fixture(), projectId: "catchdates-dev",
    environment: {...publicIds,
      // A leftover environment switch is ignored; credentials decide.
      CATCH_WHATSAPP_WEBHOOK_ENABLED: "false",
      CATCH_WHATSAPP_WABA_ID: "123",
      CATCH_WHATSAPP_PHONE_NUMBER_ID: "456",
      CATCH_WHATSAPP_APP_SECRET: "must-not-be-emitted",
      CATCH_WHATSAPP_WEBHOOK_VERIFY_TOKEN: "must-not-be-emitted"},
  });
  const contents = fs.readFileSync(result.outputPath, "utf8");
  assert.equal(result.enabled, false);
  assert.match(contents, /META_WHATSAPP_ENABLED="false"/);
  assert.match(contents, /CATCH_WHATSAPP_WEBHOOK_ENABLED="true"/);
  assert.match(contents, /CATCH_WHATSAPP_WABA_ID="123"/);
  assert.match(contents, /CATCH_WHATSAPP_PHONE_NUMBER_ID="456"/);
  assert.doesNotMatch(contents, /APP_SECRET|VERIFY_TOKEN|must-not-be-emitted/);
});

test("Catch receiver rejects unpaired or unsafe sender ids", () => {
  for (const patch of [
    {CATCH_WHATSAPP_WABA_ID: "123"}, {CATCH_WHATSAPP_PHONE_NUMBER_ID: "456"},
    {CATCH_WHATSAPP_WABA_ID: "bad", CATCH_WHATSAPP_PHONE_NUMBER_ID: "456"},
    {CATCH_WHATSAPP_WABA_ID: "123", CATCH_WHATSAPP_PHONE_NUMBER_ID: "bad"},
  ]) {
    const functionsDir = fixture();
    assert.throws(() => prepareFunctionsParamsForDeploy({
      functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, ...patch},
    }), /Catch WABA|numeric Meta/);
    assert.equal(fs.existsSync(path.join(functionsDir, ".env.catchdates-dev")),
      false);
  }
});


test("Catch receipt consumers materialize false independently of ingress", () => {
  for (const value of [undefined, "", "  ", "false", " FALSE "]) {
    const functionsDir = fixture();
    // Regeneration must replace a stale file, not preserve a prior true value.
    const output = path.join(functionsDir, ".env.catchdates-dev");
    fs.writeFileSync(output, 'CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED="true"\n');
    const result = prepareFunctionsParamsForDeploy({
      functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, CATCH_WHATSAPP_WABA_ID: "123", CATCH_WHATSAPP_PHONE_NUMBER_ID: "456",
        CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED: value},
    });
    const contents = fs.readFileSync(result.outputPath, "utf8");
    assert.match(contents, /^CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED="false"$/m);
    assert.match(contents, /^CATCH_WHATSAPP_WEBHOOK_ENABLED="true"$/m);
    assert.equal(result.enabled, false);
  }
});

test("Catch consumers reject enablement without a receiver and malformed overrides", () => {
  for (const value of ["true", " TRUE ", "1", "yes", "false\nINJECTED=true"]) {
    const functionsDir = fixture();
    const output = path.join(functionsDir, ".env.catchdates-dev");
    const environment = {...publicIds,
      CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED: value};
    const generate = () => prepareFunctionsParamsForDeploy({
      functionsDir, projectId: "catchdates-dev", environment,
    });
    assert.throws(generate, /CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED (must|requires)/);
    assert.equal(fs.existsSync(output), false);
    fs.writeFileSync(output, "previous-file-must-survive\n");
    assert.throws(generate, /CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED (must|requires)/);
    assert.equal(fs.readFileSync(output, "utf8"), "previous-file-must-survive\n");
  }
});


const catchSender = {
  CATCH_WHATSAPP_WABA_ID: "123",
  CATCH_WHATSAPP_PHONE_NUMBER_ID: "456",
};
const catchReplySender = {
  CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION:
    "projects/catchdates-dev/secrets/CATCH_WHATSAPP_ACCESS_TOKEN/versions/12",
  CATCH_WHATSAPP_REPLY_GRAPH_VERSION: "v24.0",
};

function rejectsCatchConfig(patch, pattern = /Catch|CATCH_WHATSAPP/) {
  const functionsDir = fixture();
  const output = path.join(functionsDir, ".env.catchdates-dev");
  const generate = () => prepareFunctionsParamsForDeploy({
    functionsDir, projectId: "catchdates-dev",
    environment: {...publicIds, ...patch},
  });
  assert.throws(generate, pattern);
  assert.equal(fs.existsSync(output), false);
  fs.writeFileSync(output, "previous-file-must-survive\n");
  assert.throws(generate, pattern);
  assert.equal(fs.readFileSync(output, "utf8"), "previous-file-must-survive\n");
}

test("a reply sender can be staged while the gates stay off", () => {
  const functionsDir = fixture();
  const result = prepareFunctionsParamsForDeploy({
    functionsDir, projectId: "catchdates-dev",
    environment: {...publicIds, ...catchSender, ...catchReplySender},
  });
  const contents = fs.readFileSync(result.outputPath, "utf8");
  for (const [name, value] of Object.entries(catchReplySender)) {
    assert.ok(contents.includes(`${name}=${JSON.stringify(value)}\n`));
  }
  for (const name of ["RECEIPT_CONSUMERS_ENABLED", "REPLIES_ENABLED"]) {
    assert.ok(contents.includes(`CATCH_WHATSAPP_${name}="false"\n`));
  }
  // Configured account ids alone make the receiver live.
  assert.ok(contents.includes('CATCH_WHATSAPP_WEBHOOK_ENABLED="true"\n'));
});

test("unconfigured Catch account ids keep the receiver inert", () => {
  const result = prepareFunctionsParamsForDeploy({
    functionsDir: fixture(), projectId: "catchdates-dev",
    environment: {...publicIds, CATCH_WHATSAPP_WEBHOOK_ENABLED: "true"},
  });
  const contents = fs.readFileSync(result.outputPath, "utf8");
  assert.ok(contents.includes('CATCH_WHATSAPP_WEBHOOK_ENABLED="false"\n'));
  rejectsCatchConfig({CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED: "true"},
    /configured webhook account ids/);
});


test("flight policy stays blank across environments even with stored credentials", () => {
  for (const projectId of ["catchdates-dev", "catch-dating-app-64e51"]) {
    for (const policy of [undefined, "", "  "]) {
      const functionsDir = fixture();
      const output = path.join(functionsDir, `.env.${projectId}`);
      fs.writeFileSync(output, 'FLIGHT_PROVIDER_POLICY="old-pilot"\n');
      const version = `projects/${projectId}/secrets/FLIGHT_PROVIDER_CONFIG/versions/1`;
      const result = prepareFunctionsParamsForDeploy({functionsDir, projectId,
        environment: {...publicIds, FLIGHT_PROVIDER_CONFIG_VERSION: version,
          FLIGHT_PROVIDER_POLICY: policy},
      });
      const contents = fs.readFileSync(result.outputPath, "utf8");
      assert.match(contents, /^FLIGHT_PROVIDER_POLICY=" "$/m);
      assert.doesNotMatch(contents, /old-pilot/);
      assert.ok(contents.includes(`FLIGHT_PROVIDER_CONFIG_VERSION="${version}"`));
    }
  }
});

test("flight activation overrides fail before writing deployment config", () => {
  for (const policy of ["true", "polling-pilot", "{}", JSON.stringify({
    schema: "catch.flight-policy/v1", mode: "polling-pilot",
    programIds: ["program-1"], legIds: ["leg-1"],
    startsAt: "2026-10-03T11:00:00Z", expiresAt: "2026-10-03T12:00:00Z",
    maxRequestsPerDay: 5,
  })]) {
    const functionsDir = fixture();
    const output = path.join(functionsDir, ".env.catchdates-dev");
    const generate = () => prepareFunctionsParamsForDeploy({
      functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, FLIGHT_PROVIDER_POLICY: policy},
    });
    assert.throws(generate, /FLIGHT_PROVIDER_POLICY must remain unconfigured/);
    assert.equal(fs.existsSync(output), false);
    fs.writeFileSync(output, "previous-file-must-survive\n");
    assert.throws(generate, /FLIGHT_PROVIDER_POLICY must remain unconfigured/);
    assert.equal(fs.readFileSync(output, "utf8"), "previous-file-must-survive\n");
  }
});

test("provenance allowlists names and references without public IDs, private values or arbitrary environment fields", () => {
  const sourceSha = "a".repeat(40);
  const environment = {...publicIds, PRIVATE_KEY: "never-print-private",
    GOOGLE_APPLICATION_CREDENTIALS: "/private/never-read.json",
    FLIGHT_PROVIDER_CONFIG_VERSION: "projects/catchdates-dev/secrets/FLIGHT_PROVIDER_CONFIG/versions/7"};
  const receipt = functionsParamsProvenance({projectId: "catchdates-dev", sourceSha, environment});
  const serialized = JSON.stringify(receipt);
  assert.doesNotMatch(serialized, /never-print-private|never-read|CATCHDEV01|rzp_test_example123|PRIVATE_KEY/u);
  assert.equal(receipt.references.FLIGHT_PROVIDER_CONFIG_VERSION, environment.FLIGHT_PROVIDER_CONFIG_VERSION);
  assert.equal(receipt.names.find((entry) => entry.name === "ALGOLIA_APPLICATION_ID").source, "deployment-environment");
  assert.equal(receipt.names.find((entry) => entry.name === "FLIGHT_PROVIDER_POLICY").source, "source-disabled");
  assert.match(receipt.paramsSha256, /^[a-f0-9]{64}$/u);
  assert.equal(receipt.sourceSha, sourceSha);
});

test("materialization refuses changed provenance before writing and never follows a symlink", (t) => {
  const functionsDir = fixture(); t.after(() => fs.rmSync(functionsDir, {recursive: true, force: true}));
  const sourceSha = "b".repeat(40), projectId = "catchdates-dev";
  const expectedProvenance = functionsParamsProvenance({projectId, sourceSha, environment: publicIds});
  const output = path.join(functionsDir, `.env.${projectId}`);
  assert.throws(() => prepareFunctionsParamsForDeploy({functionsDir, projectId, sourceSha, expectedProvenance,
    environment: {...publicIds, META_WHATSAPP_GRAPH_VERSION: "v24.0"}}), /provenance changed/u);
  assert.equal(fs.existsSync(output), false);
  const result = prepareFunctionsParamsForDeploy({functionsDir, projectId, sourceSha, expectedProvenance, environment: publicIds});
  assert.equal(fs.statSync(result.outputPath).mode & 0o777, 0o600);
  fs.unlinkSync(output);
  const sentinel = path.join(functionsDir, "fake-existing.txt"); fs.writeFileSync(sentinel, "preserve");
  fs.symlinkSync(sentinel, output);
  assert.throws(() => prepareFunctionsParamsForDeploy({functionsDir, projectId, environment: publicIds}));
  assert.equal(fs.readFileSync(sentinel, "utf8"), "preserve");
});


test("supplied falsy or malformed provenance never writes a deployment file", () => {
  for (const receipt of [null, false, 0, "", "text", [], {}]) {
    const functionsDir = fixture();
    try {
      const receiptPath = path.join(functionsDir, "receipt.json");
      fs.writeFileSync(receiptPath, JSON.stringify(receipt));
      const result = spawnSync(process.execPath, [fileURLToPath(new URL("./prepare_functions_params_for_deploy.mjs", import.meta.url)),
        "--functions-dir", functionsDir, "--project", "catchdates-dev", "--source-sha", "a".repeat(40), "--provenance", receiptPath],
      {encoding: "utf8", env: publicIds});
      assert.notEqual(result.status, 0);
      assert.equal(fs.existsSync(path.join(functionsDir, ".env.catchdates-dev")), false);
    } finally { fs.rmSync(functionsDir, {recursive: true, force: true}); }
  }
});

test("assistance references are represented explicitly and constrained to their own secret", () => {
  const options = {projectId: "catchdates-dev", sourceSha: "a".repeat(40), environment: publicIds};
  const blank = functionsParamsProvenance(options);
  for (const [name, secret] of [["EVENT_ASSISTANCE_GUEST_KEY_VERSION", "EVENT_ASSISTANCE_GUEST_KEYS"],
    ["EVENT_ASSISTANCE_RCS_WEBHOOK_KEY_VERSION", "EVENT_ASSISTANCE_RCS_WEBHOOK_KEYS"]]) {
    assert.equal(blank.references[name], null);
    const reference = `projects/catchdates-dev/secrets/${secret}/versions/7`;
    assert.equal(functionsParamsProvenance({...options, environment: {...publicIds, [name]: reference}}).references[name], reference);
    for (const bad of [reference.replace("/7", "/latest"), reference.replace("catchdates-dev", "foreign-project"), reference.replace(secret, "OTHER_SECRET")]) {
      assert.throws(() => functionsParamsProvenance({...options, environment: {...publicIds, [name]: bad}}), /must pin its expected secret/);
    }
  }
});
test("clearing Catch configuration removes every previous activation and scope value", () => {
  const functionsDir = fixture();
  const generate = (environment) => prepareFunctionsParamsForDeploy({
    functionsDir, projectId: "catchdates-dev", environment: {...publicIds, ...environment},
  });
  generate({...catchSender, ...catchReplySender,
    CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED: "true",
    CATCH_WHATSAPP_REPLIES_ENABLED: "true"});
  const result = generate(Object.fromEntries([
    ...Object.keys(catchSender), ...Object.keys(catchReplySender),
    "CATCH_WHATSAPP_WEBHOOK_ENABLED",
    "CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED", "CATCH_WHATSAPP_REPLIES_ENABLED",
  ].map((name) => [name, ""])));
  const contents = fs.readFileSync(result.outputPath, "utf8");
  const defaults = prepareFunctionsParamsForDeploy({
    functionsDir: fixture(), projectId: "catchdates-dev", environment: publicIds,
  });
  assert.equal(contents, fs.readFileSync(defaults.outputPath, "utf8"));
  assert.equal(fs.statSync(result.outputPath).mode & 0o777, 0o600);
});

test("Catch gate combinations fail closed without coupling organizer or other channels", () => {
  const names = ["RECEIPT_CONSUMERS_ENABLED", "REPLIES_ENABLED"];
  for (let bits = 0; bits < 4; bits++) {
    const on = names.map((_, index) => Boolean(bits & (1 << index)));
    const gates = Object.fromEntries(names.map((name, index) =>
      [`CATCH_WHATSAPP_${name}`, String(on[index])]));
    const environment = {...catchSender, ...catchReplySender, ...gates};
    // Valid progression on a configured receiver: consumers, then replies.
    if (bits === 2) {
      rejectsCatchConfig(environment);
      continue;
    }
    const result = prepareFunctionsParamsForDeploy({
      functionsDir: fixture(), projectId: "catchdates-dev",
      environment: {...publicIds, ...environment,
        CATCH_WHATSAPP_ACCESS_TOKEN: "must-not-be-emitted"},
    });
    const contents = fs.readFileSync(result.outputPath, "utf8");
    for (const [name, value] of Object.entries(gates)) {
      assert.ok(contents.includes(`${name}="${value}"\n`));
    }
    assert.ok(contents.includes('CATCH_WHATSAPP_WEBHOOK_ENABLED="true"\n'));
    for (const name of ["META_WHATSAPP_ENABLED", "EVENT_ASSISTANCE_RCS_ENABLED",
      "EVENT_ASSISTANCE_RCS_WEBHOOK_ENABLED", "EVENT_ASSISTANCE_SMS_REPORTS_ENABLED"]) {
      assert.ok(contents.includes(`${name}="false"\n`));
    }
    assert.doesNotMatch(contents, /CATCH_WHATSAPP_ACCESS_TOKEN=|must-not-be-emitted/);
  }
});

test("consumers can run before replies are on", () => {
  const result = prepareFunctionsParamsForDeploy({
    functionsDir: fixture(), projectId: "catchdates-dev",
    environment: {...publicIds, ...catchSender,
      CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED: "true"},
  });
  const contents = fs.readFileSync(result.outputPath, "utf8");
  assert.match(contents, /^CATCH_WHATSAPP_REPLIES_ENABLED="false"$/m);
});

test("a partial reply sender and unpaired sender ids never overwrite config", () => {
  for (const name of Object.keys(catchReplySender)) {
    rejectsCatchConfig({...catchSender, [name]: catchReplySender[name]});
    rejectsCatchConfig({...catchSender, ...catchReplySender, [name]: " "});
  }
  rejectsCatchConfig({...catchReplySender});
  rejectsCatchConfig({...catchReplySender, CATCH_WHATSAPP_WABA_ID: "123"});
  rejectsCatchConfig({CATCH_WHATSAPP_PHONE_NUMBER_ID: "456"});
  rejectsCatchConfig({...catchSender, CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED: "true",
    CATCH_WHATSAPP_REPLIES_ENABLED: "true"});
});

test("support replies need only the sender credential and Graph version", () => {
  const sender = catchReplySender;
  const gates = {CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED: "true",
    CATCH_WHATSAPP_REPLIES_ENABLED: "true"};
  const result = prepareFunctionsParamsForDeploy({
    functionsDir: fixture(), projectId: "catchdates-dev",
    environment: {...publicIds, ...catchSender, ...sender, ...gates},
  });
  const contents = fs.readFileSync(result.outputPath, "utf8");
  assert.match(contents, /^CATCH_WHATSAPP_REPLIES_ENABLED="true"$/m);
  for (const [name, value] of Object.entries(sender)) {
    assert.ok(contents.includes(`${name}=${JSON.stringify(value)}\n`));
  }
  // Replies on without the sender pair fail closed.
  for (const name of Object.keys(sender)) {
    rejectsCatchConfig({...catchSender, ...sender, ...gates, [name]: " "});
  }
});

test("the automatic host app link stays off by default and needs replies", () => {
  const sender = catchReplySender;
  const gates = {CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED: "true",
    CATCH_WHATSAPP_REPLIES_ENABLED: "true"};
  const generate = (environment) => fs.readFileSync(prepareFunctionsParamsForDeploy({
    functionsDir: fixture(), projectId: "catchdates-dev",
    environment: {...publicIds, ...catchSender, ...sender, ...environment},
  }).outputPath, "utf8");
  assert.match(generate(gates), /^CATCH_WHATSAPP_HOST_APP_LINK_ENABLED="false"$/m);
  assert.match(generate({...gates, CATCH_WHATSAPP_HOST_APP_LINK_ENABLED: "true"}),
    /^CATCH_WHATSAPP_HOST_APP_LINK_ENABLED="true"$/m);
  rejectsCatchConfig({...catchSender, ...sender,
    CATCH_WHATSAPP_HOST_APP_LINK_ENABLED: "true"});
  rejectsCatchConfig({...catchSender, ...sender, ...gates,
    CATCH_WHATSAPP_HOST_APP_LINK_ENABLED: "yes"});
});

test("the automatic welcome and walkthrough messages stay off by default and need replies", () => {
  const sender = catchReplySender;
  const gates = {CATCH_WHATSAPP_RECEIPT_CONSUMERS_ENABLED: "true",
    CATCH_WHATSAPP_REPLIES_ENABLED: "true"};
  const generate = (environment) => fs.readFileSync(prepareFunctionsParamsForDeploy({
    functionsDir: fixture(), projectId: "catchdates-dev",
    environment: {...publicIds, ...catchSender, ...sender, ...environment},
  }).outputPath, "utf8");
  const defaults = generate(gates);
  for (const name of ["CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED",
    "CATCH_WHATSAPP_HOST_LEAD_WELCOME_META_ENABLED", "CATCH_WHATSAPP_WALKTHROUGH_BOOKED_ENABLED"]) {
    assert.match(defaults, new RegExp(`^${name}="false"$`, "m"));
  }
  const on = generate({...gates, CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED: "true",
    CATCH_WHATSAPP_HOST_LEAD_WELCOME_META_ENABLED: "true", CATCH_WHATSAPP_WALKTHROUGH_BOOKED_ENABLED: "true"});
  assert.match(on, /^CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED="true"$/m);
  assert.match(on, /^CATCH_WHATSAPP_HOST_LEAD_WELCOME_META_ENABLED="true"$/m);
  assert.match(on, /^CATCH_WHATSAPP_WALKTHROUGH_BOOKED_ENABLED="true"$/m);
  rejectsCatchConfig({...catchSender, ...sender, CATCH_WHATSAPP_HOST_LEAD_WELCOME_ENABLED: "true"});
  rejectsCatchConfig({...catchSender, ...sender, CATCH_WHATSAPP_WALKTHROUGH_BOOKED_ENABLED: "true"});
  rejectsCatchConfig({...catchSender, ...sender, ...gates, CATCH_WHATSAPP_HOST_LEAD_WELCOME_META_ENABLED: "true"});
  rejectsCatchConfig({...catchSender, ...sender, ...gates, CATCH_WHATSAPP_WALKTHROUGH_BOOKED_ENABLED: "yes"});
});

test("the drafts reminder needs the drafts link, and the link needs replies", () => {
  const on = {CATCH_WHATSAPP_DRAFTS_LINK_ENABLED: "true", CATCH_WHATSAPP_DRAFTS_REMINDER_ENABLED: "true"};
  rejectsCatchConfig({...catchSender, CATCH_WHATSAPP_DRAFTS_LINK_ENABLED: "true"});
  rejectsCatchConfig({...catchSender, CATCH_WHATSAPP_DRAFTS_REMINDER_ENABLED: "true"});
  rejectsCatchConfig({...catchSender, ...on, CATCH_WHATSAPP_REPLIES_ENABLED: "false"});
});

test("malformed reply senders reject foreign credentials and versions", () => {
  const credential = catchReplySender.CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION;
  const invalid = {
    CATCH_WHATSAPP_REPLY_CREDENTIAL_VERSION: [
      credential.replace("catchdates-dev", "catch-dating-app-64e51"),
      credential.replace("CATCH_WHATSAPP_ACCESS_TOKEN", "ORGANIZER_WHATSAPP_ACCESS_TOKENS"),
      ...["latest", "0", "01", "-1", "12/extra"].map((value) =>
        credential.replace("/12", `/${value}`)), "token-value", `${credential}\nx=y`],
    CATCH_WHATSAPP_REPLY_GRAPH_VERSION: ["latest", "v0.0", "v24", "v24.0/path"],
  };
  for (const [name, values] of Object.entries(invalid)) {
    for (const value of values) {
      rejectsCatchConfig({...catchSender, ...catchReplySender, [name]: value});
    }
  }
});

test("Catch gates reject non-booleans even with complete valid scope", () => {
  for (const name of ["RECEIPT_CONSUMERS_ENABLED", "REPLIES_ENABLED"]) {
    for (const value of ["1", "yes", "false\nINJECTED=true"]) {
      rejectsCatchConfig({...catchSender, ...catchReplySender,
        [`CATCH_WHATSAPP_${name}`]: value}, /must be true or false/);
    }
  }
});

test("Deploy backend forwards non-secret configuration without secret payloads", () => {
  const workflow = fs.readFileSync(new URL(
    "../../.github/workflows/_backend-deploy.yml", import.meta.url), "utf8");
  const step = workflow.slice(
    workflow.indexOf("      - name: Materialize Functions parameters"),
    workflow.indexOf("\n      - ", workflow.indexOf("      - name: Materialize Functions parameters") + 1));
  assert.match(step, /ENVIRONMENT_VARIABLES: \$\{\{ toJSON\(vars\) \}\}/);
  assert.match(step, /prepare_functions_params_for_deploy\.mjs/);
  assert.doesNotMatch(step, /secrets\.|CATCH_WHATSAPP_ACCESS_TOKEN|CATCH_WHATSAPP_APP_SECRET|CATCH_WHATSAPP_WEBHOOK_VERIFY_TOKEN/);
});

test("verified materialization alone owns the canonical deployment digest marker", () => {
  const functionsDir = fixture();
  try {
    const sourceSha = "a".repeat(40), projectId = "catchdates-dev";
    const expectedProvenance = functionsParamsProvenance({projectId, sourceSha, environment: publicIds});
    const result = prepareFunctionsParamsForDeploy({functionsDir, projectId, sourceSha, expectedProvenance, environment: publicIds});
    const contents = fs.readFileSync(result.outputPath, "utf8");
    assert.ok(contents.endsWith(`CATCH_DEPLOY_CONFIG_SHA256="${expectedProvenance.paramsSha256}"\n`));
    for (const marker of ["", "c".repeat(64)]) assert.throws(() => prepareFunctionsParamsForDeploy({functionsDir, projectId,
      environment: {...publicIds, CATCH_DEPLOY_CONFIG_SHA256: marker}}), /reserved/);
  } finally { fs.rmSync(functionsDir, {recursive: true, force: true}); }
});

test("the wedding assistant switches on only with an Anthropic federation rule and organization", () => {
  const rule = "fdrl_01AbCdEfGhJkMnPq";
  const organization = "0e1d2c3b-4a59-4687-9a1b-2c3d4e5f6a7b";
  const materialize = (config) => {
    const functionsDir = fixture();
    prepareFunctionsParamsForDeploy({functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, ...config}});
    return fs.readFileSync(path.join(functionsDir, ".env.catchdates-dev"), "utf8");
  };
  const blank = materialize({});
  assert.match(blank, /^PROGRAM_ASSISTANT_ENABLED="false"$/m);
  assert.match(blank, /^PROGRAM_ASSISTANT_FEDERATION_RULE_ID=" "$/m);
  assert.match(blank, /^ANTHROPIC_ORGANIZATION_ID=" "$/m);
  // The params are not secret references and carry no provenance activation.
  const provenance = functionsParamsProvenance({projectId: "catchdates-dev",
    sourceSha: "a".repeat(40), environment: publicIds});
  assert.equal("PROGRAM_ASSISTANT_KEY_VERSION" in provenance.references, false);
  assert.equal("PROGRAM_ASSISTANT_ENABLED" in provenance.activation, false);
  const on = materialize({PROGRAM_ASSISTANT_FEDERATION_RULE_ID: ` ${rule} `,
    ANTHROPIC_ORGANIZATION_ID: organization, PROGRAM_ASSISTANT_ENABLED: "true"});
  assert.match(on, /^PROGRAM_ASSISTANT_ENABLED="true"$/m);
  assert.match(on, new RegExp(`^PROGRAM_ASSISTANT_FEDERATION_RULE_ID="${rule}"$`, "m"));
  assert.match(on, new RegExp(`^ANTHROPIC_ORGANIZATION_ID="${organization}"$`, "m"));
  // Configured but off is allowed: the kill switch stays the only gate.
  assert.match(materialize({PROGRAM_ASSISTANT_FEDERATION_RULE_ID: rule,
    ANTHROPIC_ORGANIZATION_ID: organization}), /^PROGRAM_ASSISTANT_ENABLED="false"$/m);
  for (const config of [{}, {PROGRAM_ASSISTANT_FEDERATION_RULE_ID: rule},
    {ANTHROPIC_ORGANIZATION_ID: organization}]) {
    assert.throws(() => materialize({...config, PROGRAM_ASSISTANT_ENABLED: "true"}),
      /PROGRAM_ASSISTANT_ENABLED requires PROGRAM_ASSISTANT_FEDERATION_RULE_ID and ANTHROPIC_ORGANIZATION_ID/);
  }
  for (const bad of ["fdrl_", "fdis_01AbCdEf", "fdrl_01-AbCd", "01AbCdEf",
    "projects/catchdates-dev/secrets/ANTHROPIC_API_KEY/versions/2"]) {
    assert.throws(() => materialize({PROGRAM_ASSISTANT_FEDERATION_RULE_ID: bad}),
      /must be an Anthropic federation rule id/);
  }
  for (const bad of ["org-123", organization.slice(1), `${organization}0`]) {
    assert.throws(() => materialize({ANTHROPIC_ORGANIZATION_ID: bad}),
      /must be an Anthropic organization UUID/);
  }
  assert.throws(() => materialize({PROGRAM_ASSISTANT_ENABLED: "yes"}), /must be true or false/);
  // Reading tickets is a second yes on top of the assistant's.
  assert.match(on, /^PROGRAM_TICKET_READING_ENABLED="false"$/m);
  assert.throws(() => materialize({PROGRAM_TICKET_READING_ENABLED: "true"}),
    /PROGRAM_TICKET_READING_ENABLED requires PROGRAM_ASSISTANT_ENABLED/);
  assert.match(materialize({PROGRAM_ASSISTANT_FEDERATION_RULE_ID: rule, ANTHROPIC_ORGANIZATION_ID: organization,
    PROGRAM_ASSISTANT_ENABLED: "true", PROGRAM_TICKET_READING_ENABLED: "true"}),
  /^PROGRAM_TICKET_READING_ENABLED="true"$/m);
});

test("ad conversions stay off unless a mode and both credentials are set", () => {
  const materialize = (config) => {
    const functionsDir = fixture();
    prepareFunctionsParamsForDeploy({functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, ...config}});
    return fs.readFileSync(path.join(functionsDir, ".env.catchdates-dev"), "utf8");
  };
  const token = "projects/catchdates-dev/secrets/CATCH_META_ADS_TOKEN/versions/1";
  const account = "catch-ads-automation@catchdates-dev.iam.gserviceaccount.com";
  assert.match(materialize({}), /^AD_CONVERSIONS_MODE="off"$/m);
  const live = materialize({AD_CONVERSIONS_MODE: "live",
    AD_CONVERSIONS_META_TOKEN_VERSION: token,
    AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT: account,
    AD_CONVERSIONS_META_TEST_EVENT_CODE: "TEST12345"});
  assert.match(live, /^AD_CONVERSIONS_MODE="live"$/m);
  assert.match(live, new RegExp(`^AD_CONVERSIONS_META_TOKEN_VERSION="${token}"$`, "m"));
  assert.throws(() => materialize({AD_CONVERSIONS_MODE: "validate"}),
    /requires the Meta token version and Google service account/);
  assert.throws(() => materialize({AD_CONVERSIONS_MODE: "on"}),
    /must be off, validate or live/);
  assert.throws(() => materialize({AD_CONVERSIONS_META_TOKEN_VERSION:
    "projects/other/secrets/CATCH_META_ADS_TOKEN/versions/1"}),
  /must pin CATCH_META_ADS_TOKEN in this project/);
  assert.throws(() => materialize({AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT:
    "catch-ads-automation@other.iam.gserviceaccount.com"}),
  /must be a service account in this project/);
  // The project id is matched literally: "." is not a wildcard.
  assert.throws(() => materialize({AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT:
    "catch-ads-automation@catchdates-devXiamXgserviceaccountXcom"}),
  /must be a service account in this project/);
  assert.throws(() => materialize({AD_CONVERSIONS_META_TEST_EVENT_CODE: "test1"}),
    /must be a Meta test-event code/);
});

test("the host customer list stays off unless live with the Meta token", () => {
  const materialize = (config) => {
    const functionsDir = fixture();
    prepareFunctionsParamsForDeploy({functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, ...config}});
    return fs.readFileSync(path.join(functionsDir, ".env.catchdates-dev"), "utf8");
  };
  const token = "projects/catchdates-dev/secrets/CATCH_META_ADS_TOKEN/versions/1";
  assert.match(materialize({}), /^AD_AUDIENCES_MODE="off"$/m);
  assert.match(materialize({AD_AUDIENCES_MODE: " "}), /^AD_AUDIENCES_MODE="off"$/m);
  // Independent of the conversion queue's mode.
  assert.match(materialize({AD_AUDIENCES_MODE: "live",
    AD_CONVERSIONS_META_TOKEN_VERSION: token}), /^AD_AUDIENCES_MODE="live"$/m);
  assert.throws(() => materialize({AD_AUDIENCES_MODE: "live"}),
    /AD_AUDIENCES_MODE live requires AD_CONVERSIONS_META_TOKEN_VERSION/);
  for (const value of ["on", "validate", "LIVE"]) {
    assert.throws(() => materialize({AD_AUDIENCES_MODE: value}),
      /AD_AUDIENCES_MODE must be off or live/);
  }
});

test("the ad spend import stays off unless live with both ad credentials", () => {
  const materialize = (config) => {
    const functionsDir = fixture();
    prepareFunctionsParamsForDeploy({functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, ...config}});
    return fs.readFileSync(path.join(functionsDir, ".env.catchdates-dev"), "utf8");
  };
  const token = "projects/catchdates-dev/secrets/CATCH_META_ADS_TOKEN/versions/2";
  const account = "catch-ads-automation@catchdates-dev.iam.gserviceaccount.com";
  assert.match(materialize({}), /^AD_SPEND_IMPORT_MODE="off"$/m);
  assert.match(materialize({AD_SPEND_IMPORT_MODE: " "}), /^AD_SPEND_IMPORT_MODE="off"$/m);
  // Independent of the conversion queue's mode, which stays off here.
  const live = materialize({AD_SPEND_IMPORT_MODE: "live",
    AD_CONVERSIONS_META_TOKEN_VERSION: token,
    AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT: account});
  assert.match(live, /^AD_SPEND_IMPORT_MODE="live"$/m);
  assert.match(live, /^AD_CONVERSIONS_MODE="off"$/m);
  for (const config of [{}, {AD_CONVERSIONS_META_TOKEN_VERSION: token},
    {AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT: account}]) {
    assert.throws(() => materialize({AD_SPEND_IMPORT_MODE: "live", ...config}),
      /AD_SPEND_IMPORT_MODE live requires AD_CONVERSIONS_META_TOKEN_VERSION and AD_CONVERSIONS_GOOGLE_SERVICE_ACCOUNT/);
  }
  for (const value of ["on", "validate", "LIVE"]) {
    assert.throws(() => materialize({AD_SPEND_IMPORT_MODE: value}),
      /AD_SPEND_IMPORT_MODE must be off or live/);
  }
});

test("the lead-form credential pins this project; pages are numeric", () => {
  const materialize = (config) => {
    const functionsDir = fixture();
    prepareFunctionsParamsForDeploy({functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, ...config}});
    return fs.readFileSync(path.join(functionsDir, ".env.catchdates-dev"), "utf8");
  };
  const credential = "projects/catchdates-dev/secrets/CATCH_META_LEADGEN_WEBHOOK/versions/1";
  const on = materialize({META_LEADGEN_CREDENTIAL_VERSION: credential,
    META_LEADGEN_PAGE_IDS: "123456789, 987654321"});
  assert.match(on, /^META_LEADGEN_PAGE_IDS="123456789,987654321"$/m);
  assert.match(on, new RegExp(`^META_LEADGEN_CREDENTIAL_VERSION="${credential}"$`, "m"));
  assert.throws(() => materialize({META_LEADGEN_CREDENTIAL_VERSION:
    "projects/other/secrets/CATCH_META_LEADGEN_WEBHOOK/versions/1"}),
  /must pin CATCH_META_LEADGEN_WEBHOOK/);
  assert.throws(() => materialize({META_LEADGEN_PAGE_IDS: "my-page"}),
    /comma-separated Facebook page IDs/);
});

test("bridge message lanes are switches; WhatsApp needs the platform replies", () => {
  const materialize = (config) => {
    const functionsDir = fixture();
    prepareFunctionsParamsForDeploy({functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, ...config}});
    return fs.readFileSync(path.join(functionsDir, ".env.catchdates-dev"), "utf8");
  };
  assert.match(materialize({GUEST_RECEIPT_EMAIL_ENABLED: "true"}),
    /^GUEST_RECEIPT_EMAIL_ENABLED="true"$/m);
  assert.throws(() => materialize({GUEST_RECEIPT_WHATSAPP_ENABLED: "true"}),
    /GUEST_RECEIPT_WHATSAPP_ENABLED requires CATCH_WHATSAPP_REPLIES_ENABLED/);
  assert.throws(() => materialize({GUEST_RECEIPT_EMAIL_ENABLED: "yes"}),
    /GUEST_RECEIPT_EMAIL_ENABLED must be true or false/);
  assert.match(materialize({HOST_MEMBERSHIP_PREPAID_EXPIRY_ENABLED: "true"}),
    /^HOST_MEMBERSHIP_PREPAID_EXPIRY_ENABLED="true"$/m);
  assert.match(materialize({
    HOST_MEMBERSHIP_RENEWAL_REMINDER_EMAIL_ENABLED: "true"}),
  /^HOST_MEMBERSHIP_RENEWAL_REMINDER_EMAIL_ENABLED="true"$/m);
  assert.throws(() => materialize({
    HOST_MEMBERSHIP_RENEWAL_REMINDER_WHATSAPP_ENABLED: "true"}),
  /HOST_MEMBERSHIP_RENEWAL_REMINDER_WHATSAPP_ENABLED requires CATCH_WHATSAPP_REPLIES_ENABLED/);
  for (const name of ["EVENT_RUN_UPDATES_ENABLED",
    "EVENT_RUN_UPDATE_EMAIL_ENABLED"]) {
    assert.match(materialize({[name]: "true"}),
      new RegExp(`^${name}="true"$`, "mu"));
  }
  assert.match(materialize({EVENT_NOTICE_EMAIL_ENABLED: "true"}),
    /^EVENT_NOTICE_EMAIL_ENABLED="true"$/m);
  for (const name of ["EVENT_NOTICE_WHATSAPP_ENABLED",
    "EVENT_REMINDER_WHATSAPP_ENABLED", "CITY_OPENING_WHATSAPP_ENABLED"]) {
    assert.throws(() => materialize({[name]: "true"}),
      new RegExp(`${name} requires CATCH_WHATSAPP_REPLIES_ENABLED`, "u"));
  }
  assert.match(materialize({PAYMENT_REQUEST_EMAIL_ENABLED: "true"}),
    /^PAYMENT_REQUEST_EMAIL_ENABLED="true"$/m);
  assert.throws(() => materialize({PAYMENT_REQUEST_WHATSAPP_ENABLED: "true"}),
    /PAYMENT_REQUEST_WHATSAPP_ENABLED requires CATCH_WHATSAPP_REPLIES_ENABLED/);
});

test("organizers' web addresses need the zone, its host and a pinned token", () => {
  const materialize = (config) => {
    const functionsDir = fixture();
    prepareFunctionsParamsForDeploy({functionsDir, projectId: "catchdates-dev",
      environment: {...publicIds, ...config}});
    return fs.readFileSync(path.join(functionsDir, ".env.catchdates-dev"), "utf8");
  };
  const ready = {
    CUSTOM_DOMAINS_ENABLED: "true",
    CUSTOM_DOMAINS_CNAME_TARGET: "addresses.neutral.example",
    CUSTOM_DOMAINS_ZONE_ID: "0123456789abcdef0123456789abcdef",
    CUSTOM_DOMAINS_TOKEN_VERSION:
      "projects/catchdates-dev/secrets/CATCH_CUSTOM_DOMAINS_TOKEN/versions/1",
  };
  assert.match(materialize(ready), /^CUSTOM_DOMAINS_ENABLED="true"$/m);
  for (const missing of Object.keys(ready).slice(1)) {
    assert.throws(() => materialize({...ready, [missing]: ""}),
      /CUSTOM_DOMAINS_ENABLED requires/);
  }
  assert.throws(() => materialize({...ready, CUSTOM_DOMAINS_TOKEN_VERSION:
    "projects/other/secrets/CATCH_CUSTOM_DOMAINS_TOKEN/versions/1"}),
  /must pin CATCH_CUSTOM_DOMAINS_TOKEN/);
  assert.throws(() => materialize({CUSTOM_DOMAINS_CNAME_TARGET: "https://x"}),
    /must be a lowercase hostname/);
});
