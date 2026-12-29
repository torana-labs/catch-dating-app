// Offline tests for the infra glue scripts and the owner bootstrap. Shell
// shims stand in for curl, keytool, apksigner, gcloud and gh, so nothing here
// reaches Google or GitHub. Run with: node --test infra/scripts/
import assert from "node:assert/strict";
import {spawnSync} from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import test from "node:test";
import {fileURLToPath} from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const infra = path.resolve(here, "..");

function sandbox(t) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "catch-infra-"));
  t.after(() => fs.rmSync(root, {recursive: true, force: true}));
  fs.mkdirSync(path.join(root, "bin"));
  return root;
}

function shim(root, name, body) {
  const file = path.join(root, "bin", name);
  fs.writeFileSync(file, `#!/usr/bin/env bash\n${body}\n`, {mode: 0o755});
}

function run(script, args, {root, env = {}, input} = {}) {
  return spawnSync("bash", [path.join(infra, script), ...args], {
    cwd: root, encoding: "utf8", input, timeout: 20000,
    env: {...process.env, PATH: `${path.join(root, "bin")}:${process.env.PATH}`, ...env},
  });
}

const sha1 = (c) => c.repeat(40).slice(0, 40);
const sha256 = (c) => c.repeat(64).slice(0, 64);

// --- plan_guard.sh ---------------------------------------------------------

function planWith(changes) {
  return {resource_changes: changes};
}
const androidUpdate = {
  address: 'google_firebase_android_app.app["prod-host"]', mode: "managed",
  type: "google_firebase_android_app",
  change: {actions: ["update"], importing: {id: "x"},
    before: {display_name: "Catch Host Prod Android", sha1_hashes: [sha1("a")], sha256_hashes: [sha256("b")]},
    after: {display_name: "Catch Host Prod Android", sha1_hashes: [sha1("a"), sha1("c")], sha256_hashes: [sha256("b"), sha256("d")]}},
};

function guard(t, plan) {
  const root = sandbox(t);
  fs.writeFileSync(path.join(root, "plan.json"), JSON.stringify(plan));
  return run("scripts/plan_guard.sh", ["plan.json"], {root});
}

test("plan guard passes an imported app that only gains fingerprints", (t) => {
  const result = guard(t, planWith([androidUpdate, {
    address: 'google_firebase_app_check_play_integrity_config.app["prod-host"]', mode: "managed",
    type: "google_firebase_app_check_play_integrity_config",
    change: {actions: ["no-op"], importing: {id: "y"}, before: {}, after: {}},
  }]));
  assert.equal(result.status, 0, result.stderr);
  assert.match(result.stdout, /\+ SHA-1 `c{40}`/u);
  assert.match(result.stdout, /\+ SHA-256 `d{64}`/u);
  assert.match(result.stdout, /\| import \|/u);
  assert.match(result.stdout, /Plan guard: passed/u);
});

test("plan guard reports a clean plan", (t) => {
  const result = guard(t, {});
  assert.equal(result.status, 0, result.stderr);
  assert.match(result.stdout, /No changes/u);
});

for (const [label, change] of [
  ["replace", {...androidUpdate, change: {...androidUpdate.change, actions: ["delete", "create"]}}],
  ["delete", {...androidUpdate, change: {...androidUpdate.change, actions: ["delete"]}}],
  ["create", {...androidUpdate, change: {...androidUpdate.change, actions: ["create"], importing: undefined}}],
  ["an unlisted type", {...androidUpdate, type: "google_firebase_app_check_service_config",
    address: 'google_firebase_app_check_service_config.firestore'}],
]) {
  test(`plan guard refuses ${label}`, (t) => {
    const result = guard(t, planWith([change]));
    assert.equal(result.status, 1, result.stdout);
    assert.match(result.stdout, /Plan guard: \*\*refused\*\*/u);
  });
}

// --- firebase_android_inventory.sh -----------------------------------------

function firebaseFixtures(root, files) {
  const dir = path.join(root, "fx");
  fs.mkdirSync(dir);
  for (const [url, body] of Object.entries(files)) {
    const key = url.replace(/^https:\/\/firebase\.googleapis\.com\/v1beta1\//u, "").replace(/[/:?=]/gu, "_");
    fs.writeFileSync(path.join(dir, `${key}.json`), JSON.stringify(body));
  }
  shim(root, "curl", 'url="${@: -1}"\nkey="$(printf \'%s\' "$url" | sed \'s#https://firebase.googleapis.com/v1beta1/##; s#[/:?=]#_#g\')"\ncat "$FIXTURES/$key.json"');
  return dir;
}

const base = "https://firebase.googleapis.com/v1beta1/projects/catch-dating-app-64e51/androidApps";
const consumer = "1:574779808785:android:81edbfa0d4aba7c48ea5b0";
const host = "1:574779808785:android:0093178ee6681c828ea5b0";

function inventory(t, {apps, play}) {
  const root = sandbox(t);
  const files = {[`${base}?pageSize=100`]: {apps: apps.map(({appId, state}) => ({appId, state}))}};
  for (const app of apps) files[`${base}/${app.appId}`] = app;
  const fixtures = firebaseFixtures(root, files);
  fs.writeFileSync(path.join(root, "play.jsonl"), play.map((entry) => JSON.stringify(entry)).join("\n"));
  return run("scripts/firebase_android_inventory.sh", ["--play", "play.jsonl", "prod=catch-dating-app-64e51"],
    {root, env: {FIXTURES: fixtures, FIREBASE_ACCESS_TOKEN: "test"}});
}

test("inventory keeps live order, appends only new Play fingerprints and skips removed apps", (t) => {
  const result = inventory(t, {
    apps: [
      {appId: host, packageName: "com.catchdates.host", displayName: "Catch Host Prod Android",
        sha1Hashes: [sha1("b"), sha1("a")], sha256Hashes: [sha256("b")]},
      {appId: consumer, packageName: "com.catchdates.app", displayName: "Catch Prod Android",
        sha1Hashes: [sha1("a")], sha256Hashes: [sha256("a")], state: "ACTIVE"},
      {appId: "1:574779808785:android:old", packageName: "com.example.catch", displayName: "Old", state: "DELETED"},
    ],
    play: [
      {package: "com.catchdates.app", sha1: sha1("c"), sha256: sha256("c")},
      // Already registered, in another case: must not be added twice.
      {package: "com.catchdates.host", sha1: sha1("A"), sha256: sha256("d")},
    ],
  });
  assert.equal(result.status, 0, result.stderr);
  const out = result.stdout;
  assert.ok(out.indexOf('"prod-consumer"') < out.indexOf('"prod-host"'), "stable key order");
  assert.ok(!out.includes("com.example.catch"), "deleted apps are not managed");
  const hostBlock = out.slice(out.indexOf('"prod-host"'));
  assert.ok(hostBlock.indexOf(sha1("b")) < hostBlock.indexOf(sha1("a")), "live order kept");
  assert.ok(!hostBlock.includes(sha1("A")), "case-insensitive duplicate not appended");
  assert.ok(hostBlock.indexOf(sha256("b")) < hostBlock.indexOf(sha256("d")), "Play SHA-256 appended last");
  const consumerBlock = out.slice(out.indexOf('"prod-consumer"'), out.indexOf('"prod-host"'));
  assert.ok(consumerBlock.includes(sha1("c")) && consumerBlock.includes(sha256("c")));
  assert.match(out, /allow_fingerprint_removal = false/u);
});

test("inventory refuses two active apps for one environment and role", (t) => {
  const result = inventory(t, {
    apps: [
      {appId: consumer, packageName: "com.catchdates.app", displayName: "A", sha1Hashes: [], sha256Hashes: []},
      {appId: "1:574779808785:android:dupe", packageName: "com.catchdates.app.beta", displayName: "B",
        sha1Hashes: [], sha256Hashes: []},
    ],
    play: [],
  });
  assert.equal(result.status, 1);
  assert.match(result.stderr, /same <environment>-<role> key/u);
});

// --- play_signing_fingerprints.sh ------------------------------------------

function play(t, {reported, keytool, apksigner, androidHomeApksigner}) {
  const root = sandbox(t);
  fs.writeFileSync(path.join(root, "generated.json"), JSON.stringify({generatedApks: [
    {certificateSha256Hash: reported, generatedUniversalApk: {downloadId: "dl/1"}},
  ]}));
  // Writes the list response for the list URL and a dummy APK for downloads.
  shim(root, "curl", [
    'out=""; url="${@: -1}"',
    'while [[ $# -gt 0 ]]; do if [[ "$1" == --output ]]; then out="$2"; shift; fi; shift; done',
    'case "$url" in *":download?alt=media") echo apk > "$out";; *) cp "$PWD/generated.json" "$out";; esac',
  ].join("\n"));
  shim(root, "keytool", keytool);
  const env = {PLAY_ACCESS_TOKEN: "test", ANDROID_HOME: path.join(root, "sdk"), ANDROID_SDK_ROOT: ""};
  if (androidHomeApksigner) {
    // The runner's build-tools apksigner, reached through a symlink.
    const tools = path.join(root, "sdk", "build-tools", "37.0.0");
    fs.mkdirSync(tools, {recursive: true});
    fs.writeFileSync(path.join(root, "apksigner-real"), `#!/usr/bin/env bash\n${androidHomeApksigner}\n`, {mode: 0o755});
    fs.symlinkSync(path.join(root, "apksigner-real"), path.join(tools, "apksigner"));
  } else {
    shim(root, "apksigner", apksigner ?? "exit 1");
  }
  return run("scripts/play_signing_fingerprints.sh", ["com.catchdates.app", "100001"], {root, env});
}

const colons = (hex) => hex.toUpperCase().match(/../gu).join(":");
const v1Cert = `echo "Signer #1:"; echo "	 SHA1: ${colons(sha1("ab"))}"; echo "	 SHA256: ${colons(sha256("cd"))}"`;

test("play fingerprints come from keytool and match Play's reported hash", (t) => {
  const result = play(t, {reported: sha256("cd").toUpperCase(), keytool: v1Cert});
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(JSON.parse(result.stdout), {package: "com.catchdates.app", versionCode: "100001",
    sha1: sha1("ab"), sha256: sha256("cd"), reader: "keytool"});
});

test("play fingerprints accept a base64 certificateSha256Hash", (t) => {
  const reported = Buffer.from(sha256("cd"), "hex").toString("base64");
  const result = play(t, {reported, keytool: v1Cert});
  assert.equal(result.status, 0, result.stderr);
});

test("play fingerprints fall back to apksigner for v2/v3-only APKs", (t) => {
  const result = play(t, {reported: sha256("ef"), keytool: 'echo "Not a signed jar file"',
    apksigner: `echo "Signer #1 certificate SHA-256 digest: ${sha256("ef")}"; echo "Signer #1 certificate SHA-1 digest: ${sha1("12")}"`});
  assert.equal(result.status, 0, result.stderr);
  assert.equal(JSON.parse(result.stdout).reader, "apksigner");
});

test("play fingerprints find a symlinked build-tools apksigner and read rotated-key output", (t) => {
  const result = play(t, {reported: sha256("ef"), keytool: 'echo "Not a signed jar file"',
    androidHomeApksigner: `echo "Signer (minSdkVersion=24, maxSdkVersion=2147483647) certificate SHA-256 digest: ${sha256("ef")}"; echo "Signer (minSdkVersion=24, maxSdkVersion=2147483647) certificate SHA-1 digest: ${sha1("12")}"`});
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(JSON.parse(result.stdout), {package: "com.catchdates.app", versionCode: "100001",
    sha1: sha1("12"), sha256: sha256("ef"), reader: "apksigner"});
});

test("play fingerprints pick the signer Play reported from hybrid v3.2 output", (t) => {
  const signer = (label, sha1Hex, sha256Hex) =>
    `echo "${label} certificate SHA-256 digest: ${sha256Hex}"; echo "${label} certificate SHA-1 digest: ${sha1Hex}"`;
  const result = play(t, {reported: sha256("ef"), keytool: 'echo "Not a signed jar file"',
    apksigner: [
      signer("V3.2 Hybrid Classical Signer: (minSdkVersion=37, maxSdkVersion=2147483647)", sha1("34"), sha256("56")),
      signer("Signer (minSdkVersion=24, maxSdkVersion=36)", sha1("12"), sha256("ef")),
    ].join("; ")});
  assert.equal(result.status, 0, result.stderr);
  assert.deepEqual(JSON.parse(result.stdout), {package: "com.catchdates.app", versionCode: "100001",
    sha1: sha1("12"), sha256: sha256("ef"), reader: "apksigner"});
});

test("play fingerprints read a lone hybrid v3.2 signer", (t) => {
  const result = play(t, {reported: sha256("56"), keytool: 'echo "Not a signed jar file"',
    apksigner: `echo "V3.2 Hybrid Classical Signer: (minSdkVersion=37, maxSdkVersion=2147483647) certificate SHA-256 digest: ${sha256("56")}"; echo "V3.2 Hybrid Classical Signer: (minSdkVersion=37, maxSdkVersion=2147483647) certificate SHA-1 digest: ${sha1("34")}"`});
  assert.equal(result.status, 0, result.stderr);
  assert.equal(JSON.parse(result.stdout).sha256, sha256("56"));
});

test("play fingerprints list every signer when none has Play's SHA-256", (t) => {
  const signer = (label, sha1Hex, sha256Hex) =>
    `echo "${label} certificate SHA-256 digest: ${sha256Hex}"; echo "${label} certificate SHA-1 digest: ${sha1Hex}"`;
  const result = play(t, {reported: sha256("99"), keytool: 'echo "Not a signed jar file"',
    apksigner: [
      signer("V3.2 Hybrid Classical Signer: (minSdkVersion=37, maxSdkVersion=2147483647)", sha1("34"), sha256("56")),
      signer("Signer #1", sha1("12"), sha256("ef")),
    ].join("; ")});
  assert.equal(result.status, 1);
  assert.ok(result.stderr.includes(
    `signers found: V3.2 Hybrid Classical Signer: (minSdkVersion=37, maxSdkVersion=2147483647)=${sha256("56")}; ` +
      `Signer #1=${sha256("ef")}; `,
  ), result.stderr);
  assert.match(result.stderr, /does not match Play's certificateSha256Hash/u);
});

test("play fingerprints explain why neither reader worked", (t) => {
  const result = play(t, {reported: sha256("ef"), keytool: 'echo "Not a signed jar file"',
    apksigner: 'echo "DOES NOT VERIFY"; echo "ERROR: no signers" >&2; exit 1'});
  assert.equal(result.status, 1);
  assert.match(result.stderr, /keytool found no v1 \(JAR\) signature: Not a signed jar file/u);
  assert.match(result.stderr, /apksigner verify --print-certs exited 1: DOES NOT VERIFY ERROR: no signers/u);
  assert.match(result.stderr, /downloaded 4 bytes, starting with 61706b0a/u);
});

test("play fingerprints fail when the APK certificate does not match Play", (t) => {
  const result = play(t, {reported: sha256("99"), keytool: v1Cert});
  assert.equal(result.status, 1);
  assert.match(result.stderr, /does not match Play's certificateSha256Hash/u);
});

// --- bootstrap.sh ------------------------------------------------------------

function bootstrap(t, {gh = true, protectedEnvironment = true} = {}) {
  const root = sandbox(t);
  const log = path.join(root, "calls.log");
  shim(root, "gcloud", [
    `echo "gcloud $*" >> "${log}"`,
    'case "$*" in',
    '  "config get-value account") echo owner@example.com;;',
    `  "storage cp --if-generation-match=0 - "*) cat > "${path.join(root, "seeded-state.json")}";;`,
    '  *" describe "*) exit 1;;',
    "esac",
  ].join("\n"));
  if (gh) {
    shim(root, "gh", [
      `echo "gh $*" >> "${log}"`,
      '[[ "$*" == *"--input -"* ]] && cat > /dev/null',
      'case "$*" in',
      '  "auth status") exit 0;;',
      '  "api user --jq .login") echo owner;;',
      '  "api users/owner --jq .id") echo 42;;',
      '  "api repos/torana-labs/catch-dating-app/environments/platform-plan") exit 1;;',
      '  *"deployment-branch-policies --jq [.branch_policies"*) echo branch:main;;',
      '  *"environments/prod-platform --jq"*) echo "$PROTECTED";;',
      "esac",
    ].join("\n"));
  } else {
    // Hide any real gh on the machine running the tests.
    shim(root, "gh", "exit 127");
  }
  const result = run("bootstrap/bootstrap.sh", [], {root,
    env: {PROTECTED: String(protectedEnvironment)}});
  const seeded = path.join(root, "seeded-state.json");
  return {result, calls: fs.existsSync(log) ? fs.readFileSync(log, "utf8") : "",
    seededState: fs.existsSync(seeded) ? JSON.parse(fs.readFileSync(seeded, "utf8")) : null};
}

const applyTrust = /add-iam-policy-binding github-actions-platform-apply@\S+ .*workloadIdentityUser.*1170579691:prod-platform/u;

test("bootstrap trusts the apply identity only after prod-platform is verified", (t) => {
  const {result, calls} = bootstrap(t);
  assert.equal(result.status, 0, result.stderr + result.stdout);
  assert.match(calls, applyTrust);
  assert.match(calls, /add-iam-policy-binding github-actions-platform-plan@\S+ .*1170579691:platform-plan/u);
  assert.ok(calls.indexOf("environments/prod-platform --jq") < calls.search(applyTrust),
    "verification precedes the apply binding");
  assert.match(calls, /buckets create gs:\/\/catch-dating-app-64e51-terraform-state .*--uniform-bucket-level-access --public-access-prevention/u);
  assert.match(calls, /buckets update gs:\/\/catch-dating-app-64e51-terraform-state --versioning/u);
  assert.match(calls, /storage.objectViewer/u);
  assert.match(calls, /storage.objectUser/u);
  for (const project of ["catch-dating-app-64e51", "catchdates-dev"]) {
    assert.match(calls, new RegExp(`roles create catchPlatformApplier --project=${project}`, "u"));
  }
  assert.match(calls, /providers create-oidc github-platform .*assertion.environment == 'prod-platform' && assertion.ref == 'refs\/heads\/main'/u);
});

test("bootstrap grants no create, delete or enforcement permission and makes no keys", (t) => {
  const {calls} = bootstrap(t);
  assert.doesNotMatch(calls, /firebase\.clients\.(create|delete)|firebaseappcheck\.services\.update/u);
  assert.doesNotMatch(calls, /keys create|remove-iam-policy-binding| delete /u);
  assert.doesNotMatch(calls, /roles\/(editor|owner|firebase\.(admin|viewer))/u);
});

test("bootstrap lets only prod's applier change alerts that read the logs", (t) => {
  const {calls} = bootstrap(t);
  const applier = (project) => calls.split("\n").find((line) =>
    line.includes(`roles create catchPlatformApplier --project=${project} `)) ?? "";
  assert.match(applier("catch-dating-app-64e51"),
    /logging\.notificationRules\.create,logging\.notificationRules\.update,logging\.notificationRules\.delete/u);
  assert.match(applier("catchdates-dev"), /monitoring\.alertPolicies\.update/u);
  assert.doesNotMatch(applier("catchdates-dev"), /logging\./u);
});

test("bootstrap refuses to trust an unprotected prod-platform", (t) => {
  const {result, calls} = bootstrap(t, {protectedEnvironment: false});
  assert.equal(result.status, 1);
  assert.doesNotMatch(calls, applyTrust);
});

test("bootstrap without gh prints the GitHub steps and does not trust prod-platform", (t) => {
  const {result, calls} = bootstrap(t, {gh: false});
  assert.equal(result.status, 0, result.stderr);
  assert.match(result.stdout, /gh variable set GCP_SERVICE_ACCOUNT_EMAIL --repo torana-labs\/catch-dating-app --env prod-platform/u);
  assert.doesNotMatch(calls, applyTrust);
});

// --- phase 1b: Forms payment secrets -----------------------------------------

const secretCreate = {
  address: 'google_secret_manager_secret.form_payment["prod-partner"]', mode: "managed",
  type: "google_secret_manager_secret",
  change: {actions: ["create"], before: null, after: {secret_id: "FORM_RAZORPAY_PARTNER_CONFIG"}},
};
const grant = (role, member) => ({
  address: 'google_secret_manager_secret_iam_member.form_partner_runtime_access["prod"]', mode: "managed",
  type: "google_secret_manager_secret_iam_member",
  change: {actions: ["create"], before: null, after: {role, member}},
});

test("plan guard lets Terraform create secret containers and the runtime grants", (t) => {
  const result = guard(t, planWith([secretCreate,
    grant("roles/secretmanager.secretAccessor", "serviceAccount:574779808785-compute@developer.gserviceaccount.com"),
    grant("projects/catch-dating-app-64e51/roles/catchFormCredentialVault",
      "serviceAccount:574779808785-compute@developer.gserviceaccount.com")]));
  assert.equal(result.status, 0, result.stdout + result.stderr);
});

for (const [label, change] of [
  ["a secret version, which would put a value in state", {...secretCreate,
    type: "google_secret_manager_secret_version", address: "google_secret_manager_secret_version.partner"}],
  ["a broader secret role", grant("roles/secretmanager.admin",
    "serviceAccount:574779808785-compute@developer.gserviceaccount.com")],
  ["a grant to a platform identity", grant("roles/secretmanager.secretAccessor",
    "serviceAccount:github-actions-platform-apply@catch-dating-app-64e51.iam.gserviceaccount.com")],
]) {
  test(`plan guard refuses ${label}`, (t) => {
    const result = guard(t, planWith([change]));
    assert.equal(result.status, 1, result.stdout);
  });
}

// --- Takedown preservation bucket --------------------------------------------

const preservationBucket = (after = {}) => ({
  address: 'google_storage_bucket.takedown_preservation["prod"]', mode: "managed", type: "google_storage_bucket",
  change: {actions: ["create"], before: null, after: {name: "catch-dating-app-64e51-takedown-preservation",
    uniform_bucket_level_access: true, public_access_prevention: "enforced", force_destroy: false,
    retention_policy: [{retention_period: "15552000", is_locked: false}], ...after}},
});
const bucketGrant = (role, member) => ({
  address: 'google_storage_bucket_iam_member.takedown_preservation_writer["prod"]', mode: "managed",
  type: "google_storage_bucket_iam_member",
  change: {actions: ["create"], before: null, after: {role, member}},
});
const deployIdentity = "serviceAccount:github-actions-deploy@catch-dating-app-64e51.iam.gserviceaccount.com";

test("plan guard lets Terraform create the restricted preservation bucket and the deploy identity's object grants", (t) => {
  const result = guard(t, planWith([preservationBucket(), bucketGrant("roles/storage.objectCreator", deployIdentity),
    bucketGrant("roles/storage.objectViewer", deployIdentity)]));
  assert.equal(result.status, 0, result.stdout + result.stderr);
});

for (const [label, change] of [
  ["a public bucket", preservationBucket({public_access_prevention: "inherited"})],
  ["a bucket without uniform access", preservationBucket({uniform_bucket_level_access: false})],
  ["a bucket without the 180-day retention", preservationBucket({retention_policy: []})],
  ["a shorter retention", preservationBucket({retention_policy: [{retention_period: "86400"}]})],
  ["a force-destroyable bucket", preservationBucket({force_destroy: true})],
  ["a bucket delete", {...preservationBucket(), change: {...preservationBucket().change, actions: ["delete"]}}],
  ["an object admin grant", bucketGrant("roles/storage.objectAdmin", deployIdentity)],
  ["a grant to anyone else", bucketGrant("roles/storage.objectViewer", "allUsers")],
]) {
  test(`plan guard refuses ${label}`, (t) => {
    const result = guard(t, planWith([change]));
    assert.equal(result.status, 1, result.stdout);
  });
}

// --- Firestore recovery -------------------------------------------------------

const recovered = {delete_protection_state: "DELETE_PROTECTION_ENABLED",
  point_in_time_recovery_enablement: "POINT_IN_TIME_RECOVERY_ENABLED"};
const databaseAdoption = {
  address: "google_firestore_database.prod", mode: "managed", type: "google_firestore_database",
  change: {actions: ["update"], importing: {id: "projects/catch-dating-app-64e51/databases/(default)"},
    before: {delete_protection_state: "DELETE_PROTECTION_DISABLED",
      point_in_time_recovery_enablement: "POINT_IN_TIME_RECOVERY_DISABLED"},
    after: recovered},
};
const backupSchedule = {
  address: "google_firestore_backup_schedule.prod_daily", mode: "managed",
  type: "google_firestore_backup_schedule",
  change: {actions: ["create"], before: null, after: {retention: "1209600s"}},
};

test("plan guard lets Terraform adopt the database, turn on recovery and add a backup schedule", (t) => {
  const result = guard(t, planWith([databaseAdoption, backupSchedule]));
  assert.equal(result.status, 0, result.stdout + result.stderr);
  assert.match(result.stdout, /Plan guard: passed/u);
});

for (const [label, change] of [
  ["creating a database instead of importing one", {...databaseAdoption,
    change: {...databaseAdoption.change, actions: ["create"], importing: undefined}}],
  ["turning delete protection off", {...databaseAdoption, change: {...databaseAdoption.change,
    after: {...recovered, delete_protection_state: "DELETE_PROTECTION_DISABLED"}}}],
  ["turning point-in-time recovery off", {...databaseAdoption, change: {...databaseAdoption.change,
    after: {...recovered, point_in_time_recovery_enablement: "POINT_IN_TIME_RECOVERY_DISABLED"}}}],
  ["deleting the backup schedule", {...backupSchedule,
    change: {actions: ["delete"], before: {retention: "1209600s"}, after: null}}],
]) {
  test(`plan guard refuses ${label}`, (t) => {
    const result = guard(t, planWith([change]));
    assert.equal(result.status, 1, result.stdout);
    assert.match(result.stdout, /Plan guard: \*\*refused\*\*/u);
  });
}

// --- Monitoring ----------------------------------------------------------------

const alertAdoption = {
  address: "google_monitoring_alert_policy.functions_errors", mode: "managed",
  type: "google_monitoring_alert_policy",
  change: {actions: ["no-op"], importing: {id: "projects/catch-dating-app-64e51/alertPolicies/82753548912916789"},
    before: {enabled: true}, after: {enabled: true}},
};
const uptimeCheck = {
  address: "google_monitoring_uptime_check_config.website_origin", mode: "managed",
  type: "google_monitoring_uptime_check_config",
  change: {actions: ["create"], before: null, after: {period: "300s"}},
};
const uptimeAlert = {
  address: "google_monitoring_alert_policy.website_origin_down", mode: "managed",
  type: "google_monitoring_alert_policy",
  change: {actions: ["create"], before: null, after: {enabled: true}},
};

test("plan guard lets Terraform adopt the alerts and add an uptime check with its alert", (t) => {
  const result = guard(t, planWith([alertAdoption, uptimeCheck, uptimeAlert]));
  assert.equal(result.status, 0, result.stdout + result.stderr);
  assert.match(result.stdout, /Plan guard: passed/u);
});

for (const [label, change] of [
  ["disabling an alert policy", {...alertAdoption, change: {...alertAdoption.change,
    actions: ["update"], after: {enabled: false}}}],
  ["deleting an alert policy", {...alertAdoption, change: {actions: ["delete"], before: {enabled: true}, after: null}}],
  ["deleting the uptime check", {...uptimeCheck, change: {actions: ["delete"], before: {period: "300s"}, after: null}}],
]) {
  test(`plan guard refuses ${label}`, (t) => {
    const result = guard(t, planWith([change]));
    assert.equal(result.status, 1, result.stdout);
    assert.match(result.stdout, /Plan guard: \*\*refused\*\*/u);
  });
}

function storePartner(t, args, input) {
  const root = sandbox(t);
  const log = path.join(root, "calls.log");
  const stdin = path.join(root, "stdin.bin");
  shim(root, "gcloud", [
    `echo "gcloud $*" >> "${log}"`,
    'case "$*" in',
    '  "secrets describe "*) echo projects/x/secrets/FORM_RAZORPAY_PARTNER_CONFIG;;',
    `  "secrets versions add "*) cat > "${stdin}"; case "$*" in *catchdates-dev*) n=619661127800;; *) n=574779808785;; esac;`,
    '    echo "projects/$n/secrets/FORM_RAZORPAY_PARTNER_CONFIG/versions/7";;',
    "  *) exit 9;;",
    "esac",
  ].join("\n"));
  shim(root, "gh", `echo "gh $*" >> "${log}"`);
  const result = run("scripts/store_razorpay_partner_secret.sh", args, {root, input});
  return {
    result,
    calls: fs.existsSync(log) ? fs.readFileSync(log, "utf8") : "",
    payload: fs.existsSync(stdin) ? fs.readFileSync(stdin, "utf8") : null,
  };
}

const clientSecret = 'sEcReT-"quoted"\\back-9f8e7d';
const webhookSecret = 'wHoOkSeCrEt-"q"\\b-42';

test("partner secret for dev is test mode, sent on stdin, and needs no deploy setting", (t) => {
  const {result, calls, payload} = storePartner(t, ["dev"], `rzp_client_123\n${clientSecret}\n${webhookSecret}\n`);
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, "projects/catchdates-dev/secrets/FORM_RAZORPAY_PARTNER_CONFIG/versions/7\n");
  assert.deepEqual(JSON.parse(payload), {schema: "catch.form-razorpay-partner/v2", clientId: "rzp_client_123",
    clientSecret, mode: "test", credentialSecretId: "FORM_RAZORPAY_MERCHANT_CREDENTIALS", webhookSecret});
  assert.deepEqual(Object.keys(JSON.parse(payload)),
    ["schema", "clientId", "clientSecret", "mode", "credentialSecretId", "webhookSecret"]);
  assert.match(result.stderr, /Manage Test Webhook/u);
  assert.match(calls, /secrets versions add FORM_RAZORPAY_PARTNER_CONFIG --project=catchdates-dev --data-file=-/u);
  assert.doesNotMatch(calls, /^gh /mu);
  assert.match(result.stderr, /no deploy is needed/u);
  for (const output of [calls, result.stdout, result.stderr]) {
    assert.ok(!output.includes("sEcReT"), "secret leaked");
    assert.ok(!output.includes("wHoOkSeCrEt"), "webhook secret leaked");
  }
});

test("partner secret for prod refuses without --live", (t) => {
  const {result, payload} = storePartner(t, ["prod"], `id\n${clientSecret}\n${webhookSecret}\n`);
  assert.equal(result.status, 2);
  assert.equal(payload, null);
});

test("partner secret for prod refuses a wrong confirmation", (t) => {
  const {result, payload} = storePartner(t, ["prod", "--live"], `yes\nid\n${clientSecret}\n${webhookSecret}\n`);
  assert.equal(result.status, 1);
  assert.equal(payload, null);
});

test("partner secret for prod is live mode after confirmation", (t) => {
  const {result, calls, payload} = storePartner(t, ["prod", "--live"],
    `live catch-dating-app-64e51\nrzp_live_client\n${clientSecret}\n${webhookSecret}\n`);
  assert.equal(result.status, 0, result.stderr);
  assert.equal(result.stdout, "projects/catch-dating-app-64e51/secrets/FORM_RAZORPAY_PARTNER_CONFIG/versions/7\n");
  assert.equal(JSON.parse(payload).mode, "live");
  assert.equal(JSON.parse(payload).webhookSecret, webhookSecret);
  assert.match(result.stderr, /Manage Live Webhook/u);
  assert.match(calls, /secrets versions add FORM_RAZORPAY_PARTNER_CONFIG --project=catch-dating-app-64e51 /u);
});

test("partner secret refuses --live in dev and values with spaces", (t) => {
  assert.equal(storePartner(t, ["dev", "--live"], "id\nsecret\nhook\n").result.status, 2);
  const spaced = storePartner(t, ["dev"], "id\nhas space\nhook\n");
  assert.equal(spaced.result.status, 1);
  assert.equal(spaced.payload, null);
});

test("partner secret refuses an empty or spaced webhook secret", (t) => {
  for (const hook of ["", "has space"]) {
    const {result, payload} = storePartner(t, ["dev"], `id\nsecret\n${hook}\n`);
    assert.equal(result.status, 1);
    assert.match(result.stderr, /webhook secret is empty or has spaces/u);
    assert.equal(payload, null);
  }
});

test("bootstrap scopes platform secret access to FORM_RAZORPAY_ secrets and never to versions", (t) => {
  const {result, calls} = bootstrap(t);
  assert.equal(result.status, 0, result.stderr + result.stdout);
  for (const [project, number] of [["catchdates-dev", "619661127800"], ["catch-dating-app-64e51", "574779808785"]]) {
    assert.match(calls, new RegExp(`roles create catchFormCredentialVault --project=${project} .*--permissions=secretmanager\\.versions\\.add,secretmanager\\.versions\\.access,secretmanager\\.versions\\.disable `, "u"));
    for (const [account, role] of [["plan", "catchPlatformSecretsReader"], ["apply", "catchPlatformSecretsAdmin"]]) {
      assert.match(calls, new RegExp(`add-iam-policy-binding ${project} .*--condition=expression=resource\\.name\\.startsWith\\('projects/${number}/secrets/FORM_RAZORPAY_'\\).* --member=serviceAccount:github-actions-platform-${account}@\\S+ --role=projects/${project}/roles/${role}`, "u"));
    }
  }
  // Only the runtime's vault role holds version permissions.
  for (const line of calls.split("\n").filter((entry) => /secretmanager\.versions\./u.test(entry))) {
    assert.match(line, /roles (create|update) catchFormCredentialVault /u);
  }
});

test("bootstrap seeds an empty state once so read-only plans never create it", (t) => {
  const {result, calls, seededState} = bootstrap(t);
  assert.equal(result.status, 0, result.stderr + result.stdout);
  assert.match(calls, /storage cp --if-generation-match=0 - gs:\/\/catch-dating-app-64e51-terraform-state\/firebase\/default\.tfstate/u);
  assert.equal(seededState.version, 4);
  assert.equal(seededState.serial, 0);
  assert.deepEqual(seededState.resources, []);
  assert.match(seededState.lineage, /^[0-9a-f-]{36}$/u);
});
