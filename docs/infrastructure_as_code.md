---
doc_id: infrastructure_as_code
owner: backend_platform
status: active
---

# Infrastructure As Code

Catch manages selected Firebase and Google Cloud settings with Terraform in
`infra/`. A change is a pull request: CI shows the plan, a reviewer approves,
and GitHub Actions applies the exact plan that was reviewed. Nobody applies
from a laptop, and no service-account key exists. The one exception is
`infra/billing`, which the owner applies because it acts on the billing
account (see [Billing budget and export](#billing-budget-and-export)).

This is phase 1. It is deliberately narrow: it fixes phone sign-in and App
Check for Play-installed Android builds by registering the Play App Signing
certificate fingerprints. Play re-signs every installed build with a key
Google holds, and Firebase knew only the upload-key fingerprints.

## What is managed

One Terraform root module, `infra/firebase`, with one state, covers dev
and prod. A second root, `infra/billing`, holds the billing budget and the
billing export dataset under its own state prefix; CI neither plans nor
applies it.

| Resource | Apps | Managed fields |
|---|---|---|
| `google_firebase_android_app` (google-beta provider) | Consumer and Host in `catchdates-dev` and `catch-dating-app-64e51` | display name, package name, SHA-1 and SHA-256 certificate fingerprints |
| `google_firebase_app_check_play_integrity_config` (google provider) | The same four apps | adopted as is; `token_ttl` keeps its live value |
| `google_secret_manager_secret` and `google_secret_manager_secret_iam_member` (google provider) | `catchdates-dev` and `catch-dating-app-64e51` | Forms payment secret containers and their runtime grants, never values; see [Forms payment secrets](#forms-payment-secrets) |
| `google_firestore_database` and `google_firestore_backup_schedule` (google provider) | The `(default)` database in `catch-dating-app-64e51` | Point-in-time recovery, delete protection and a daily 14-day backup; see [Firestore recovery](#firestore-recovery) |
| `google_monitoring_alert_policy` and `google_monitoring_uptime_check_config` (google provider) | `catch-dating-app-64e51` | The Functions error and out-of-memory alerts, and the website-origin uptime check with its alert; see [Monitoring](#monitoring) |
| `google_storage_bucket` and `google_storage_bucket_iam_member` (google provider) | `catchdates-dev` and `catch-dating-app-64e51` | The restricted organiser takedown preservation bucket and its deploy-identity object grants; see [Takedown preservation bucket](#takedown-preservation-bucket) |

The Android inventory lives in `infra/firebase/terraform.tfvars`; the Forms
payment inputs live in `infra/firebase/form_payments.auto.tfvars`. Everything in it is
public: app IDs, which also ship in `firebase/<env>/**/google-services.json`,
and certificate fingerprints. Never put a secret there.

Guards, from first to last:

- Every resource is adopted with an `import` block, so adding an app to the
  inventory imports it and never creates one. An unknown app ID fails the
  plan.
- `lifecycle { prevent_destroy = true }` on every resource.
- A plan refuses to drop a fingerprint that is registered on the live app
  (preconditions read the live app through a data source). Retiring a signing
  key needs `allow_fingerprint_removal = true` in a reviewed PR.
- `infra/scripts/plan_guard.sh` fails any plan that would delete or replace a
  resource, create a Firebase app or App Check config instead of importing
  it, touch a resource type outside its allowlist (which leaves out
  `google_secret_manager_secret_version`, so no secret value can enter state),
  or grant a secret role other than the two the runtime needs, or to a
  `github-actions` identity. It also fails any plan that would create a
  Firestore database instead of importing it, turn off its delete
  protection or point-in-time recovery, or disable an alert policy, and any
  bucket without uniform access, enforced public access prevention and a
  retention policy of at least 180 days, or a bucket grant other than object
  create or read to a `github-actions-deploy` identity.
  This also covers a resource block deleted from the configuration, which
  takes its `prevent_destroy` with it.
- The committed inventory has blank display names and fingerprint lists until
  the live values are read (see [First adoption](#first-adoption)), and
  validation fails on blanks, so nothing can apply with incomplete lists.

Offline tests cover these guards: `infra/firebase/tests/guards.tftest.hcl`
(mock providers) and `infra/scripts/scripts.test.mjs`.

### What is deliberately not managed

- **App Check enforcement.** `google_firebase_app_check_service_config` exists
  for Firestore, Storage, Realtime Database and Authentication, but deleting
  that resource switches enforcement OFF. Phase 1 neither imports nor changes
  enforcement; it stays as documented in
  [`firebase/README.md`](../firebase/README.md). Callable Functions enforce
  App Check in code (`enforceAppCheck: true`); there is no service
  configuration to manage for them.
- **Play Integrity verdict settings.** Provider 8.7.0 manages only
  `token_ttl`. The API's `appIntegrity`, `accountDetails` and
  `deviceIntegrity` settings are not exposed, so Terraform neither reads nor
  changes them.
- **`deletion_policy`.** Setting it would put a state-only change into the
  first plan; the guards above already stop deletion.

## How to change it

1. Edit `infra/firebase` in a pull request. Keep each hash list in the order
   the Firebase API returns it and append new fingerprints at the end: the
   provider compares the lists in order, so reordering shows a diff.
2. **Infra Plan** (`.github/workflows/infra-plan.yml`) runs `terraform fmt
   -check`, `validate`, the offline tests and a live `plan` with the read-only
   identity, and writes the plan to the job summary. Read it in the PR.
3. Merge. **Infra Apply** (`.github/workflows/infra-apply.yml`) saves a plan
   from `main` and shows it in the run summary. When it has changes, the apply
   job waits in the `prod-platform` environment. A reviewer approves after
   reading that summary, and the job applies exactly that saved plan.
   Terraform refuses the saved plan if state changed after it was made; rerun
   Infra Apply from the Actions tab (`workflow_dispatch`) to plan again.
4. **Infra Drift** (`.github/workflows/infra-drift.yml`) plans nightly. A diff,
   for example a fingerprint added in the Firebase console, opens or updates
   the issue "[Infra drift] Live Firebase settings differ from infra/firebase";
   a clean plan closes it. Either commit the live value in a PR or run Infra
   Apply to restore the reviewed configuration.

Local use is offline only:

```sh
cd infra/firebase
terraform init -backend=false
terraform validate
terraform test
node --test ../scripts/scripts.test.mjs
```

The Terraform version is pinned in `tool/ci/toolchain.env`
(`TERRAFORM_VERSION`) and exactly in `versions.tf`. The workflows install the
toolchain version, so `terraform init` fails when the two differ. Provider versions are exact and locked in
`infra/firebase/.terraform.lock.hcl` for linux_amd64, darwin_arm64 and
darwin_amd64.

## Identities and roles

GitHub Actions signs in with Workload Identity Federation through a dedicated
OIDC provider, `github-platform`, in the existing `github-actions` pool of
project `574779808785`. The older `catch-dating-app` provider admits only
`main` jobs, so pull-request plans need their own. `github-platform` admits
only repository `1170579691` jobs in the `platform-plan` environment, or in
`prod-platform` on `refs/heads/main`; a job without an environment has no
environment claim and is rejected.

| Identity | Trusted by | Roles | Why |
|---|---|---|---|
| `github-actions-platform-plan@catch-dating-app-64e51` | `principalSet://…/attribute.repository_environment/1170579691:platform-plan` | Custom `catchPlatformPlanReader` in each of the three projects: `firebase.clients.get`, `firebase.clients.list`, `firebase.projects.get`, `firebaseappcheck.playIntegrityConfig.get`, `datastore.databases.get`, `datastore.databases.getMetadata`, `datastore.backupSchedules.get`, `datastore.backupSchedules.list`, `monitoring.alertPolicies.get`/`list`, `monitoring.uptimeCheckConfigs.get`/`list`, `monitoring.notificationChannels.get`/`list`, `storage.buckets.get`, `storage.buckets.getIamPolicy` | Read the apps Terraform imports, their Play Integrity configs, Firestore database settings and backup schedules, the alerting setup, and the takedown preservation bucket's settings and IAM (bucket metadata, never objects). `roles/firebase.viewer` was rejected: it includes Firestore data reads (`datastore.entities.get`), and pull-request jobs use this identity. No `datastore.entities.*` permission is granted. |
| | | `roles/storage.objectViewer` on the state bucket only | Read state. Plans run with `-lock=false`, so this identity never writes the bucket. |
| `github-actions-platform-apply@catch-dating-app-64e51` | `principalSet://…/attribute.repository_environment/1170579691:prod-platform` | Custom `catchPlatformApplier` in each project: the reads above plus `firebase.clients.update`, `firebaseappcheck.playIntegrityConfig.update`, `datastore.databases.update`, `datastore.backupSchedules.create`, `datastore.backupSchedules.update`, `monitoring.alertPolicies.create`/`update`, `monitoring.uptimeCheckConfigs.create`/`update` and `storage.buckets.create`/`update`/`setIamPolicy`. Prod only: `logging.notificationRules.create`/`update`/`delete` | Update an existing app's fingerprints and its Play Integrity config; change a Firestore database's recovery settings and add or change its backup schedule; add or change alert policies and uptime checks; create the takedown preservation bucket and set its settings and IAM (no `storage.buckets.delete`, no object permission). The three prod `logging` permissions are what Google asks for to create or change an alert that reads the logs. No `monitoring.*.delete`, and notification channels are only read. No `firebase.clients.create` or `delete`, no `firebaseappcheck.services.update` (enforcement), no `datastore.databases.create` or `delete` and no `datastore.backupSchedules.delete`. The narrowest predefined role with `firebase.clients.update` is Firebase Admin. |
| | | `roles/storage.objectUser` on the state bucket only | Write state and take the state lock. No bucket IAM. |
| Both platform identities, dev and prod only | As above | Custom `catchPlatformSecretsReader` (plan: `secretmanager.secrets.get`, `secretmanager.secrets.getIamPolicy`) and `catchPlatformSecretsAdmin` (apply: those plus `secretmanager.secrets.setIamPolicy`, `secretmanager.secrets.update`), each with the IAM condition `resource.name.startsWith('projects/<number>/secrets/FORM_RAZORPAY_')`; apply also has `catchPlatformSecretCreator` (`secretmanager.secrets.create`) unconditionally, because creation is checked on the project | Manage the Forms payment secret containers and their IAM. Neither identity holds any `secretmanager.versions.*` permission, so neither can read, add or disable a value. |
| `github-actions-play-publisher@catch-dating-app-64e51` (existing) | `prod-mobile`, `prod-mobile-release` | Unchanged | The fingerprints workflow reads generated APKs with it. |

The `platform-plan` environment has no reviewers and allows every branch,
because pull requests plan in it; its identity is read-only. `prod-platform`
requires a reviewer, allows only `main` and forbids administrator bypass.
Both environments hold `GCP_WORKLOAD_IDENTITY_PROVIDER` and
`GCP_SERVICE_ACCOUNT_EMAIL`.

State lives in `gs://catch-dating-app-64e51-terraform-state` (asia-south1,
object versioning, uniform bucket-level access, public access prevention
enforced) under the prefix `firebase`. The bootstrap seeds an empty state
there, because with no state object the GCS backend writes a lock and an
initial state even under `-lock=false`, which the read-only plan identity
cannot do.

## One-time bootstrap

The owner runs this once on a Mac, signed in to gcloud as an owner of all
three projects and to gh as a repository admin. The script is idempotent: it
reads before each step, only adds what is missing, creates no keys and changes
no Firebase setting.

```sh
gcloud auth login
gh auth login
git -C ~/catch-dating-app pull --ff-only
bash ~/catch-dating-app/infra/bootstrap/bootstrap.sh
```

It enables the APIs keyless sign-in needs, creates the state bucket, the two
service accounts, the custom roles and their bindings, the `github-platform`
provider, the plan identity's trust, both GitHub environments and their
variables. It binds the apply identity to `prod-platform` only after reading
back that the environment requires a reviewer, allows only `main` and forbids
administrator bypass. Without gh it prints the GitHub commands and stops before
that binding; run them, then rerun the script. `PLATFORM_REVIEWER=<login>`
names a reviewer other than the signed-in gh user.

The script also creates the Secret Manager roles behind
[Forms payment secrets](#forms-payment-secrets) and grants the Firestore
permissions behind [Firestore recovery](#firestore-recovery). If you ran it
before those existed, run it again: it only adds what is missing.

## First adoption

The live display names and the fingerprints Firebase holds today are not in the
repository, so the first PR reads them:

1. Run **Firebase Android Fingerprints**
   (`.github/workflows/play-signing-fingerprints.yml`) from `main`:
   `gh workflow run play-signing-fingerprints.yml --ref main`. Its defaults are
   the Play internal-track version codes 100001 (Consumer) and 457902 (Host).
   - The first job runs in `prod-mobile` with the Play publisher identity. It
     calls the Android Publisher API `generatedapks.list`
     (`GET applications/<package>/generatedApks/<versionCode>`), downloads the
     universal APK Play signed, and reads the certificate with
     `keytool -printcert -jarfile`. Both apps set minSdk 26, so Play may sign
     with APK Signature Scheme v2/v3 only, which keytool cannot read; then
     `apksigner verify --print-certs` from the runner's Android SDK reads it.
     Either way the SHA-256 must equal Play's `certificateSha256Hash`.
   - The second job runs in `platform-plan` and lists each project's active
     Android apps through the Firebase Management API, in API order, then
     appends the Play fingerprints that are not registered yet.
   - The run summary shows the fingerprints and a complete
     `infra/firebase/terraform.tfvars`; the job log prints it too, and the run
     keeps it as an artifact.
2. Replace `infra/firebase/terraform.tfvars` with it in a PR. Infra Plan should
   show, for each of the four apps, an import of the Android app and of its Play
   Integrity config, and in-place updates only on `prod-consumer` and
   `prod-host`, each adding one SHA-1 and one SHA-256. Until the Forms
   payment secrets exist, the same plan also creates the four secrets and
   four runtime grants described in
   [Forms payment secrets](#forms-payment-secrets). Anything else means the
   inventory is wrong: stop and compare with the Firebase console.
3. Merge and approve the `prod-platform` deployment in Infra Apply.
4. Verify with a Play-installed build: phone sign-in succeeds and App Check
   requests are accepted (Firebase console, App Check metrics).

Until step 2 merges, live plans fail validation by design, and Infra Drift
reports the pending imports as drift.

If the Play publisher identity gets a 403 on `generatedApks`, its Play Console
invitation lacks access to the app bundle explorer downloads; add that
permission for the two apps in Play Console (Users and permissions).

## New required secrets on deployed Functions

The deploy readiness gate checks a required Functions secret in three phases.
Before the deploy, a Function that does not exist yet (first deploy) and an
existing Function that gains a new required secret both have no live binding
to compare. For both, the gate requires that the secret's latest version
exists and is ENABLED and that the consumer's runtime service account already
holds `roles/secretmanager.secretAccessor` on that secret (for an existing
Function, the account it already runs as). The deploy itself adds the binding
and cannot create the secret or grant the role, so create the secret, add its
value and grant the runtime account before the deploy; otherwise the gate stops
it. After the deploy the binding must exist, and the post-deploy check fails if
it does not.

## Forms payment secrets

Forms payments use Catch's Razorpay Platform Partner OAuth application
([`host_forms.md`](host_forms.md), the paragraph on the partner config
secret). `infra/firebase/form_payments.tf`
owns, in `catchdates-dev` and `catch-dating-app-64e51`:

| Secret | Holds | Functions runtime grant |
|---|---|---|
| `FORM_RAZORPAY_PARTNER_CONFIG` | The partner application config, schema `catch.form-razorpay-partner/v1` | `roles/secretmanager.secretAccessor` on this secret only |
| `FORM_RAZORPAY_MERCHANT_CREDENTIALS` | The merchant credential vault that the config's `credentialSecretId` names; the runtime adds one version per connected organizer | Custom `catchFormCredentialVault`: `secretmanager.versions.add`, `secretmanager.versions.access`, `secretmanager.versions.disable` on this secret only. It cannot destroy versions or change the secret. |

The grants go to the Functions runtime identity, which is
`<project-number>-compute@developer.gserviceaccount.com` because the payment
Functions set no `serviceAccount` (see `form_payments.auto.tfvars`). The
deploy readiness gate still compares the observed runtime identity before a
deploy. `infra/bootstrap/bootstrap.sh` creates the custom roles, because an
identity that can edit roles could widen its own. Secrets use automatic
replication, like the Firebase CLI's Functions secrets, and have
`deletion_protection` plus `prevent_destroy`. If a secret with one of these
names already exists, add an `import` block for it in the same PR rather than
letting the apply fail on a duplicate.

Terraform never creates a secret version, so no credential reaches state or a
plan. The owner enters the partner config once per environment, after Infra
Apply has created the secrets:

```sh
bash infra/scripts/store_razorpay_partner_secret.sh dev
bash infra/scripts/store_razorpay_partner_secret.sh prod --live
```

First set the webhook on the partner application ("Manage Test Webhook" for
dev, "Manage Live Webhook" for prod): URL
`https://asia-south1-<project>.cloudfunctions.net/organizerRazorpayPartnerWebhook`,
event `account.app.authorization_revoked`. The script prompts with hidden input
for the OAuth client ID, the client secret and that webhook secret. It builds
exactly `{"schema":"catch.form-razorpay-partner/v2","clientId":…,
"clientSecret":…,"mode":…,"credentialSecretId":"FORM_RAZORPAY_MERCHANT_CREDENTIALS",
"webhookSecret":…}`, where `mode` is `test` in dev and `live` in prod. The
runtime still loads an older v1 version (no `webhookSecret`), but the
revocation webhook then answers 503. Prod refuses to run without
`--live` and a typed confirmation. The script sends the JSON to `gcloud
secrets versions add` on stdin, with no temporary file and nothing in a
process list or on screen, and prints only the new version's name in
project-ID form. The payment Functions read the newest version at runtime, so
the new config takes effect within a minute, with no deploy and no GitHub
variable. To rotate, run it again; keep the previous version enabled until
payments started under it have settled, because their records pin it. Register the
callback `https://asia-south1-<project>.cloudfunctions.net/organizerFormPaymentOauthCallback`
in the partner application for each environment.

## Firestore recovery

The production `(default)` database keeps two layers of recovery, both in
`infra/firebase/firestore_recovery.tf`:

- **Point-in-time recovery** keeps seven days of versions. Any document can be
  read as it was at any minute in that window, and the database can be
  restored to a new database from any minute in it.
- **A daily backup** is kept for 14 days, a restore point older than the
  point-in-time window.

**Delete protection** stops anyone, with any role, from deleting the database
until it is turned off again in a reviewed PR. The plan guard refuses that PR,
so turning it off also means changing the guard.

The database is imported, never created, and `deletion_policy = "ABANDON"`:
removing the resource block forgets the database instead of deleting it.

Cost: both are billed as storage, at the size of the retained versions and
backups. With pre-launch data that rounds to cents a month.

To restore, create a new database from a backup or a point in time, check it,
then point the apps at it or copy documents back:

```sh
gcloud firestore backups list --project=catch-dating-app-64e51 --location=asia-south1
gcloud firestore databases restore --project=catch-dating-app-64e51 \
  --source-backup=<backup name> --destination-database=restore-<date>
```

## Monitoring

`infra/firebase/monitoring.tf` holds production alerting. Every alert emails
the existing "Catch production Functions alerts" channel. Terraform reads that
channel through a data source and does not manage it, so its address stays out
of this public repository.

- **Functions errors** and **Functions OOM**: log-match alerts on any
  production Function (gen 1 or gen 2) that logs at `ERROR` or reports running
  out of memory. The errors alert leaves out memory events, so one event
  alerts once, and Google's record of admin actions, so a release that has to
  retry a Function's update doesn't alert. A release that fails is reported by
  its own workflow. At most one email an hour per alert; each closes itself after
  30 minutes. Both were made by hand in the console and are adopted with
  `import` blocks.
- **Website origin uptime**: Google checks
  `https://catch-dating-app-64e51.web.app/api/public-catalog` every five
  minutes from several regions. If two or more regions fail for ten minutes,
  an email goes out. The check reads the Hosting origin because Cloudflare's
  bot protection refuses Google's checkers on the public domain (see
  [release checks behind the edge](release_operations.md#release-and-monitoring-checks-behind-the-edge)).

Cost: none. Uptime checks get one million runs free per project each month,
and this check uses about 52,000. Google has not started billing alert
policies; when it does (no sooner than September 2027), log-match alerts cost
$0.35 a month each.

The plan guard refuses a plan that disables or deletes an alert policy or the
uptime check.

## Link redirect request log

The public link redirect (`/go/**`) keeps no IP address or browser with an
open, but Cloud Run's own request log would: each entry holds the full link,
the IP address and the browser. `tool/firebase/link_log_exclusion.mjs` leaves
those entries out of one log sink, named when it runs. Log sinks aren't
managed in Terraform.

```sh
# Shows the change, the gcloud command and how to undo it. Changes nothing.
node tool/firebase/link_log_exclusion.mjs --env dev --sink <name>
# Saves the sink's settings, makes the change, then checks nothing else moved.
node tool/firebase/link_log_exclusion.mjs --env dev --sink <name> \
  --save <new file outside the repo> --apply
# How many entries the sink's log bucket still got, as a number only.
node tool/firebase/link_log_exclusion.mjs --env dev --sink <name> --action count
```

Prod also needs `--allow-prod` and the owner's explicit approval first.
`--action remove` puts the entries back. The saved file names the sink, so
the script refuses to write it inside any Git checkout.

- An exclusion isn't retroactive: entries already kept stay until their
  bucket's retention ends.
- What the redirect logs itself still arrives, so a failed lookup or an open it
  couldn't record still raises the Functions errors alert. A crash that logs
  nothing would show only in Cloud Run's request-count metric.

## Takedown preservation bucket

`infra/firebase/takedown_preservation.tf` creates
`<project>-takedown-preservation` in `catchdates-dev` and
`catch-dating-app-64e51` (inputs in
`infra/firebase/takedown_preservation.auto.tfvars`). The organiser takedown
tool reads case files from and writes preservation snapshots, manifests and
BigQuery exports to `cases/<caseId>/` there, so nothing about a case reaches
this public repository's Actions artifacts (runbook:
[Organiser takedown](release_operations.md#organiser-takedown)).

- Uniform bucket-level access, public access prevention enforced, no
  versioning, soft delete off (destruction after the hold is final), no
  `force_destroy`, `prevent_destroy`.
- A 180-day retention policy, unlocked: no object can be deleted or
  overwritten for 180 days. Locking it is irreversible and is the owner's
  decision with counsel. A case held longer gets temporary object holds.
- The environment's `github-actions-deploy` identity gets
  `roles/storage.objectCreator` and `roles/storage.objectViewer` on the bucket
  only; project owners keep their project-level access. Nothing else is
  granted.

The apply identity creates the bucket and its IAM with the
`storage.buckets.create/get/update/getIamPolicy/setIamPolicy` permissions in
its custom role, and the plan identity reads bucket metadata; rerun
`infra/bootstrap/bootstrap.sh` once so the roles carry them before the first
plan that includes the bucket.

## Billing budget and export

`infra/billing` (FIX-17) is a separate root module with its own state
(`gs://catch-dating-app-64e51-terraform-state`, prefix `billing`). It holds:

- **Monthly budget**: `google_billing_budget.monthly` on the billing account
  that pays for `catch-dating-app-64e51`, for every project on that account.
  The ceiling is ₹2,000 a month, net of credits. Emails go out at 50%, 90% and
  100% of actual spend to the billing account's administrators and users
  (the default budget recipients). A budget only alerts; it never caps or
  stops a service. The billing account id is read from the project, so it
  stays out of this public repository. The amount is in INR, so the billing
  account must bill in INR.
- **Billing export dataset**: `billing_export` in `catch-dating-app-64e51`
  (`asia-south1`). Google has no API to switch the export on, so after the
  first apply the owner selects this dataset once under **Billing → Billing
  export → BigQuery export → Standard usage cost**.

Both resources have `prevent_destroy`. The budget lives on the billing
account, and the CI plan and apply identities deliberately hold no billing
account role, so the owner applies this root with their own credentials. You
need Billing Account Administrator (or Billing Account Costs Manager) on the
account and Owner on the project:

```sh
gcloud auth application-default login
terraform -chdir=infra/billing init
terraform -chdir=infra/billing fmt -check
terraform -chdir=infra/billing validate
terraform -chdir=infra/billing plan -out=billing.tfplan
terraform -chdir=infra/billing apply billing.tfplan
```

Commit the `.terraform.lock.hcl` that the first `init` writes. To change the
ceiling or the thresholds, edit `locals` in `infra/billing/budget.tf` in a PR,
then run the same plan and apply.

## What stays elsewhere

- **Store side stays in fastlane** (`fastlane/Fastfile`, run by Mobile Beta and
  Mobile Production): builds, signing with the upload key, uploads, tracks,
  rollouts, TestFlight and App Store review. See
  [`release_operations.md`](release_operations.md#mobile-releases).
- **Firebase deploys** (Functions, rules, indexes) stay in Deploy backend.
- **The on-time cron dispatcher** (`infra/cron-dispatcher`) is a Cloudflare
  Worker, not Terraform: it dispatches the time-sensitive scheduled
  workflows at their cron time, because GitHub starts them 12-14 hours late
  (#2651). The owner deploys it with wrangler; what it dispatches and the
  setup steps are in
  [`infra/cron-dispatcher/README.md`](../infra/cron-dispatcher/README.md).
  A change there still wakes Infra Plan, which plans only `infra/firebase`.
- **The Worker for organizers' own web addresses**
  (`infra/custom-domain-worker`) is deployed the same way, in a Cloudflare zone
  of its own; see
  [`infra/custom-domain-worker/README.md`](../infra/custom-domain-worker/README.md).
- **No API exists** for some console work: linking the Play Integrity API's
  Cloud project in Play Console, creating a Play app record and its first
  bundle upload, and accepting Apple's agreements in App Store Connect. A local
  Claude Code session with browser control does these with the owner, then
  records the result in the owning document.

## Follow-up phases

- **GitHub environments, secrets and variables** with the
  `integrations/github` Terraform provider, replacing the bootstrap's gh
  commands and the hand-set environment rules.
- **IAM and Workload Identity Federation**: the pool, providers, service
  accounts and bindings that the bootstrap script and
  `release_operations.md` set up by hand today.
- **Secret Manager** definitions and access bindings for the remaining
  Functions secrets (never values). The Forms payment secrets above are the
  first.

Each phase extends the plan guard's allowlist and this document in the same
PR.
