---
doc_id: release_operations
owner: recursive_audit_loop
status: active
---

# Release Operations

## Local Firebase Safety

Catch has two Firebase environments: `dev` (`catchdates-dev`) and `prod`
(`catch-dating-app-64e51`). The staging environment was retired on 2026-11-20.

The checked `.firebaserc` default points to `catchdates-dev` as a local safety
net. Remote commands must still select `dev` or `prod` explicitly:

```sh
./tool/firebase_with_env.sh dev projects:list
npm --prefix functions run deploy -- dev
npm --prefix functions run logs -- prod --limit 50
```

Do not use bare `firebase deploy` or `firebase functions:log`. The Functions
package scripts route through the checked wrapper and reject a missing or
unknown environment. Hosting targets are intentionally mapped only for the
production project. A development `hosting:<target>` deployment
therefore fails until that target is explicitly created and mapped; do not
work around that failure by falling back to production.

Flutter, Node, Java, Firebase CLI, CocoaPods, the GitHub-hosted Apple runner,
and the minimum Xcode version are owned together in `tool/ci/toolchain.env`.
GitHub Actions reads that contract;
`bash tool/ci/check_toolchain_consistency.sh` fails when a required pin, the
Functions Node engine, or an Apple-native workflow runner drifts. Keep the
Apple runner major aligned with the minimum Xcode major. The repository enforces
Xcode 26.2.0 or newer for the locked Firebase Apple SDK 12.19.0. Although
`connectivity_plus` 7.x requires only Xcode 26.1.1 or newer, Firebase sets the
higher repository minimum. Native build, release, and hosted visual-smoke
workflows use `macos-26`.

## Deployment Image Retention and Cost Alerts

`tool/firebase/artifact_registry_cleanup_policy.json` owns the seven-day
Artifact Registry policy for `gcf-artifacts` in `asia-south1` and `us-central1`
for dev and production. Apply the same checked policy explicitly to
each repository and read it back:

```sh
gcloud artifacts repositories set-cleanup-policies gcf-artifacts \
  --project <project-id> --location <region> \
  --policy tool/firebase/artifact_registry_cleanup_policy.json --no-dry-run
gcloud artifacts repositories describe gcf-artifacts \
  --project <project-id> --location <region> --format=json
```

The policy expires tagged and untagged build images after seven days. There is
no keep-count exception that can retain old images indefinitely. Firebase keeps
the deployed runtime separately; these build images are not user uploads or
application data. Artifact Registry executes cleanup asynchronously, and storage
reclamation can lag version deletion. The immutable source-bound GitHub delivery
packages retain their separate 90-day recovery window.

The combined `Catch pre-launch` billing budget is ₹400 per calendar month,
scoped to the three Catch projects, with actual-spend alerts at 50%, 80%, and
100% plus a forecast alert at 100%. Budgets send alerts; they do not cap spending.
Keep unrelated project budgets separate. Attribute changes by project and SKU
before removing resources or claiming savings from the invoice.

## Firebase Environment Readiness

The Deploy backend workflow installs its pinned source parser without lifecycle
scripts and verifies affected targets before cloud authentication. Its deploy
job builds Functions, replans just before deploying, authenticates, installs the cloud
CLIs and materializes parameters. The target-aware metadata preflight then
runs before any backend mutation.
Hosting and explicit Remote Config/Extensions operations have separate owners:

```sh
node tool/firebase/check_environment_readiness.mjs --manifest-only
node tool/firebase/check_environment_readiness.mjs \
  --env dev \
  --targets firestore:indexes,functions,firestore:rules,storage
```

`tool/firebase/environment_readiness.json` owns required secret bindings, direct
readers and Firestore TTL policies. Offline checks reconcile source declarations,
consumers and binding intent. The command above inspects deployed state; `Deploy backend`
runs it before each deploy. Projects resolve only through `.firebaserc`. Metadata commands
describe projects and exact secret versions, project allowlisted Function fields,
and read secret IAM/TTL policies; identity-specific checks also read IAM metadata.
There is no apply mode or secret-payload access. See
[Credential readiness and deployment provenance](#credential-readiness-and-deployment-provenance)
for evidence limits and recovery.

Confirmed missing state exits `1`; authentication, authorization, unavailable
tooling, or malformed metadata exits `2`; invalid invocation exits `64`. All
non-zero results block deployment. Add a requirement in the same change that
introduces a new `defineSecret`, TTL-dependent capability, or deploy-time
project prerequisite. A missing or indeterminate prerequisite must fail before
deployment; do not move this gate into Firebase predeploy hooks.

## Firebase Functions Deployment Parity

Repository checks prove the authored Functions package, not what a Firebase
project currently exposes. After every Functions deployment, the safe deploy
wrapper compares the live inventory with the exact deployment-eligible target
set resolved by its planner and confirms that every literal `defineSecret()`
name exists in the selected project. A broad `functions` plan resolves every
eligible export, so it retains full parity; an exact selective plan does not
require unrelated exports:

```sh
node tool/firebase/check_deploy_parity.mjs --env dev
node tool/firebase/check_deploy_parity.mjs --env prod --json
node tool/firebase/check_deploy_parity.mjs --env prod \
  --targets functions:firstCallable,functions:secondCallable
```

Without `--targets`, the command remains a strict full-parity check. Missing
selected exports (or any deployment-eligible export in full mode) and missing
declared secret names fail the deployment. Selectors not eligible in the exact
source fail closed. Environment-only Functions are counted but ignored because
installed Firebase Extensions legitimately own exports that are absent from
this repository. The check uses only `firebase functions:list` and Secret
Manager resource-name metadata; it never requests a secret version or payload.
Authentication, authorization, tooling, and malformed-metadata failures fail
closed.

### What is on and what is off

`tool/firebase/feature_states.json` is the one list of every feature that can be
on or off: what people get, its state, why it isn't on, what happens next, who
that waits on and when to look again. Run
`node tool/firebase/feature_states.mjs` to read it.

- **States:** `on`, `test`, `off` (waiting on something), `unfinished` (built,
  but the last step is missing) and `parked` (off for now, on purpose).
- **On every change** `--check` refuses a feature switch, a never-released
  Function, a hard-coded off value or a backend action no screen calls that the
  list doesn't explain, and an entry the code no longer matches.
- **Every day** `feature-states.yml` compares the list with production and
  keeps one issue open while anything disagrees or a review date has passed.

Change the entry in the same pull request that switches the feature. A feature
that was built and never switched on is not dead code: it gets an entry here,
not a deletion. The repository is public, so keep entries free of strategy,
prices and names.

### Dormant scheduled Functions

Catch's bounded deployment policy in
`tool/firebase/list_firebase_function_targets.mjs` keeps the following recurring
Functions implemented and testable but excludes them from logical and exact
Function deployment plans:

- `expireCrossPathsInvitations`
- `expireCrossPathsPairHolds`

They were undeployed from dev and production on 2026-09-02 after live
queries found no pending campaigns, delivery operations, rehearsal sessions,
payment reconciliation, waitlist offers, invitations, pair holds, or future
active events.

`expireEventWaitlistOffers` left this list on 14 Dec 2026 (owner decision,
#1061), because hosts send waitlist offers in production. It runs every five
minutes (Asia/Kolkata), warns guests an hour before an offer lapses and expires
lapsed `active` and `accepted` offers, 200 of each per run, through the
`eventWaitlistOffers (status, expiresAt)` index. Its four empty-or-small
queries per run cost about 35,000 Firestore reads and one Scheduler job a
month, well under a dollar.

`dispatchScheduledOrganizerCampaigns` and
`dispatchPendingOrganizerFollowerUpdates` left it on 25 Dec 2026 (owner
decision to switch on what is built). The Host app lets a host pick a send
time, so with the first one undeployed a scheduled campaign was accepted and
never sent. Both run every five minutes and read three small, indexed queries
each: about 52,000 Firestore reads and two Scheduler jobs a month while there
is nothing to send, well under a dollar.

`expireEventRehearsals` left it the same day (owner decision). A practice event
is promised to last 24 hours, and without this hourly job none was ever
removed. Each run deletes up to 200 expired practice events with their guests,
actions, messages, cases and movements, and nothing else.

A job behind something a person can press may not be on this list. Re-enabling
one is a deliberate source-policy change: prove the
corresponding live workload, define its environment scope and monthly budget,
run its focused Functions tests, deploy dev then production, and
verify both the Function and Scheduler job after each environment. Do not use a
bare Firebase CLI deployment to bypass this gate.

## Firebase Rules Deployment Drift

Emulator tests prove the checked-out Firestore and Storage rules, not the rules
currently enforced by a Firebase project. Compare the active releases with an
explicit environment or project:

```sh
node tool/run.mjs check firebase:rules-deployment-drift
node tool/firebase/check_rules_deployment_drift.mjs --env dev
node tool/firebase/check_rules_deployment_drift.mjs --env prod
```

The check lists active Rules releases, fetches their immutable ruleset source,
and compares `firestore.rules` plus every active bucket release using a
normalized SHA-256. Normalization removes a UTF-8 BOM, line-ending differences,
trailing horizontal whitespace, and extra final blank lines. It deliberately
does not discard comments or parse and rewrite the Rules language: a transparent
content comparison is deterministic, while a home-grown semantic parser could
hide a meaningful source change.

With `--env`, the check compares the live rules with the commit named by the
environment's last delivered `deploy:backend` record (read with `gh`), not with
the checkout. Deploy backend delivers rules once a day, so a rules change merged
since then reports `pending-deploy` and passes while the live rules still match
the deployed commit. It fails as `undelivered` once that delivery is more than
30 hours old (`--max-deploy-age-hours`), because the daily deploy is then not
delivering. Live rules that differ from the deployed commit fail as drift:
they were changed outside the workflow (a console edit or a hand deploy). Deploy
backend's own verification uses `--against tree`, which compares with the commit
it just deployed. Without `gh` access the check compares with the checkout and
says so.

Authentication uses `FIREBASE_RULES_ACCESS_TOKEN`,
`GOOGLE_OAUTH_ACCESS_TOKEN`, or an authenticated `gcloud` session. A machine
with no credentials prints a clear skip and exits zero so untrusted CI remains
usable. A Claude Code cloud session counts as having none: its `gcloud` token
comes from `CLOUDSDK_AUTH_ACCESS_TOKEN`, which belongs to the session's egress
proxy and cannot read Catch's projects, so the check skips without sending it.
An explicit token still runs the comparison there. Once credentials exist,
API/authorization errors, missing releases, and content drift fail. The
authenticated backend promotion runs the same check against the exact
CI-approved source after its ordered deploy stages, with a bounded retry window
for Rules release propagation.

## Storage Rules Cross-Service Readiness

Storage rules that use `firestore.get()` or `firestore.exists()` need one
project-level dependency outside the ruleset: the Firebase Storage service
agent must hold `roles/firebaserules.firestoreServiceAgent`. The required
member is derived from each checked Firebase project number:

```text
service-{projectNumber}@gcp-sa-firebasestorage.iam.gserviceaccount.com
```

Check all environments before a Storage deploy. Check mode is read-only and
fails if any binding is absent:

```sh
node tool/firebase/storage_rules_firestore_iam.mjs --all
```

Provision only missing bindings after reviewing the output. Production apply
is intentionally double-guarded:

```sh
node tool/firebase/storage_rules_firestore_iam.mjs \
  --all --apply --allow-prod
```

`tool/deploy_firebase_targets.sh` runs the single-environment check before its
Storage phase, so a ruleset cannot deploy while its cross-service dependency is
known missing. The deploy identity needs `resourcemanager.projects.getIamPolicy`
for that preflight; it does not need permission to change IAM. Owner-operated
apply preserves the policy etag, conditions, unrelated roles, and members.

Emulator rules tests do not prove deployed IAM, App Check, or production
cross-service access-call limits. After rules or this binding changes, run the
authenticated upload/delete canary with an existing active participant and
match. App Check is enforced, so provide a registered environment-owned debug
token without placing it on the command line:

```sh
export FIREBASE_STORAGE_CANARY_APPCHECK_DEBUG_TOKEN='...'
node tool/firebase/probe_chat_storage_rules.mjs \
  --env dev --uid <uid> --match-id <active-match> --apply
node tool/firebase/probe_chat_storage_rules.mjs \
  --env prod --uid <uid> --match-id <active-match> --apply --allow-prod
```

The probe uploads one fixed 1x1 PNG through Firebase Auth and App Check, then
deletes it through the same client rules. It never prints credentials. Chat
image rules use the canonical match document for participant/status checks so
one evaluation stays under Storage Rules' Firestore document-access limit;
blocking projects that match to `status: blocked`. Creates require immutable
`uploaderUid` custom metadata, updates are denied, and only that uploader may
perform compensating deletion. Do not replace this with a blanket signed-in
write rule.

This is the durable owner for CI gates, Firebase deployment ordering, and
release-readiness evidence. It replaces dated one-off runbooks and should stay
short enough to be read before a deploy.

## Native Splash Assets

The Consumer native splash is generated from
`apps/consumer/flutter_native_splash.yaml`, which flutter_native_splash reads
before the pubspec; edit that config and run
`dart run flutter_native_splash:create` from `apps/consumer` instead of
hand-editing platform drawables/storyboards. Host splash assets come only from
the brand generator below. The Consumer launch screen is night ink (`#141114`)
in both themes, with out over more in cream centred on it: the same stack, in
the same place, that the launch reel's first Flutter frame draws
(`CatchBrandReelLayout`). The mark is a transparent 288pt square at 4x drawn by
`tool/branding/generate_catch_icon.swift`, separate from the opaque launcher
icon; edit the generator and the config, then re-run the Swift generator and
`flutter_native_splash:create`. Finally run
`dart run tool/branding/generate_native_brand_assets.dart`: it reapplies the
Consumer splash colours and the iOS constraints that centre the 288pt mark, and
writes the whole Host launch screen. Host's is the same night ink in both
themes, with the Host icon's lockup centred on it in a 288pt square
(`assets/branding/catch_host_launch_mark.png`): out over more in cream, `host`
in coral under it at 60% size. Host's boot screen draws that lockup in the
same place and folds it into the Host sign-in header, but never plays the
reel. Never hand-edit those generated storyboards or platform drawables.

## Required PR Checks

Configure GitHub branch protection for `main` to require the single stable
`CI / Required CI` result. That aggregate always exists for pull requests,
pushes, and merge queues. It fails when planning fails or any selected lane
fails; unaffected lanes are explicit skips, so path scoping never leaves a
required check permanently pending. Required CI has no mandatory human backend
source-review job. The merge queue reruns it on the exact combined source of
each group before `main` moves, so a pull request result never needs to stay
current with `main`. A `main` push whose exact commit the merge queue proved re-runs no
validation lane, source preflight included: it only plans and records the
reused run ID in its summary. The proof is the queue run's `Required CI` job
(`tool/ci/main_push_queue_proof.mjs`): a `merge_group` run of `ci.yml` for
exactly that commit, with exactly one `Required CI` job, succeeded, in the
run's current attempt. The run's own conclusion is not required, because the
queue merges on `Required CI` while reporting lanes may still be running.
Marketing Website reads the queue run's Marketing and capture evidence,
validating its own source when the queue run selected neither. App builds then
run in nightly validation, and signed store builds come from
[Mobile releases](#mobile-releases). Without that proof for the same commit, `main`
runs every selected lane.

Proof reuse runs in shadow (Phase 1, 22 Nov 2026); it skips nothing and gates
nothing, and the owner decides on reuse after a full week of shadow runs with
no miss. On a ready pull request and in the merge queue, the `Compute
proof-reuse keys` job (`tool/ci/proof_reuse_shadow.mjs`) hashes each lane's
inputs at the head commit with `tool/nx/lane_key.mjs`: every file the lane's
Nx tasks and ci.yml jobs read, its workflow and toolchain files, and the
hasher's own version. A pull request records the keys once, as a `proof-keys`
notice on that job. In a queue group the job then decides, per lane, whether
the queued pull request's pass could have been reused. The pull request must
come from this repository and change no workflow, composite action,
`tool/ci/**` or `tool/nx/**` file. The lane must have passed in the pull
request's latest `ci.yml` run for its current head, read from GitHub's job
records, never from the notice or an artifact. Its key, recomputed by the
group's own hasher at the pull request head, must equal both the recorded key
and the key at the group head. A record made by another hasher version (a
merge changed `lane_key.mjs`, `workflow_callers.mjs` or the other hasher
sources since the pull request ran) cannot cross-check the key, but both keys
are still recomputed by the group's hasher and the result still comes from
job records, so a match is recorded separately as `would_reuse_unchecked`
and compared the same way (RE, 23 Nov 2026); a record of the same version
with a different key stays `hasher_mismatch`. Only `contracts` and
`operations` can qualify:
the other lanes narrow their tests on pull requests, run different steps there,
or share a job, so a pull request pass does not prove their queue result; their
keys are still compared and reported. The `Compare proof-reuse verdicts with
the lanes` job joins each verdict with the lane's real queue result, writes the
`proof-reuse-shadow-<run>-<attempt>` artifact and a summary table, and warns on
a miss: a lane that would have been reused, checked or unchecked, but failed. Both jobs are
`continue-on-error` and outside `Required CI`; any unknown means not eligible.

`Proof reuse daily` (`.github/workflows/proof-reuse-daily.yml`,
`tool/ci/proof_reuse_report.mjs`) runs once a day (see "Once-a-day reports"
under the Test read map) and rolls up the previous
UTC day's queue runs, bucketed by run creation time, into the
`proof-reuse-daily-<date>` artifact (`proof-reuse-daily-<date>.json`, schema
`proof-reuse-daily/1`, kept 90 days) and a summary table. `runs` counts the
day's queue runs; `runsWithoutReport` lists those with no shadow report
(cancelled or replaced groups among them); `perRun` holds each reported run's
lane verdicts. Per lane, `savedSeconds` sums the runtime of the lane's jobs in
runs where it would have been reused and passed, and `potentialSavedSeconds`
does the same for narrowed lanes whose keys matched and that passed on the
pull request, the evidence for running those lanes queue-equivalent on pull
requests. The `unchecked*` fields (`wouldReuseUnchecked`, `uncheckedHits`,
`uncheckedMisses`, `uncheckedSavedSeconds`) count `would_reuse_unchecked`
verdicts apart from the checked ones, and each `misses` entry says whether it
was `unchecked`. Times are runner time (summed job runtimes), not wall-clock.
Each miss, checked or unchecked, is posted once to the open `Proof reuse shadow miss` issue, opened if
none is open; close it once the miss is understood. To rebuild a day, run the
workflow from the Actions tab with its `date` input (`YYYY-MM-DD`). The report
is read-only on Actions and writes only that issue.

`.github/workflows/ci.yml` is the orchestration owner. Its planner reads
`tool/harness/component_graph.json`, fails closed for an unmapped or ambiguous
path, and invokes reusable validation workflows only for affected targets.
Pull requests, merge queues, main pushes, and nightly full validation use the
explicit `pr`, `merge_group`, `main`, and `nightly` graph modes respectively.
For `pr`, `merge_group` and `main`, `tool/nx/select_lanes.mjs` runs the lanes
`nx affected` selects, and only those (design A; main from 22 Nov 2026). The
lane list, the Nx project-to-lane map and the per-mode rules (capture freshness
for app inputs in the queue only, iOS only for a native or build input, the slow
lanes left to the queue) are `selectNxLanes` in `tool/nx/lanes.mjs`. The planner's selection is a
shadow. The plan summary lists each lane the planner would also run, with the
`shadow_plan.mjs` rule that explains it, or UNEXPLAINED. The count of
unexplained lanes is the `planner_unexplained` output and is also stored in the
uploaded plan (`laneSelection`). Every lane runs, with a warning, in four cases:
the history cannot be read, `nx affected` fails, an Nx task maps to no lane, or
a changed path is under a top-level entry `tool/nx/lane_coverage.mjs` does not
list. Pull requests still leave the queue-only lanes to the queue. The kill
switch is `nxSelectsAlone` in `select_lanes.mjs`. Emptying it restores the
union, in which Nx may only add to the planner's lanes. A lane only Nx selects
still gets complete inputs: a build lane without planner targets builds both
apps. Every lane job reads only the change range, the final lanes and outputs
pinned by `select_lanes.test.mjs`. `tool/nx/lane_coverage.test.mjs` replaces
the planner's refusal of an unowned path. Every tracked file must be an input
of a lane task, a selector, or listed in `noLaneReads` with why no lane reads
it. A main push plans the commit window since the last main run that ran,
and Nx reads that range as it reads a pull request's. A main push the merge
queue already validated runs no lane: the plan job looks for that queue run
before anything else, skips Install Nx when it finds it, and passes
`--queue-verified` so `select_lanes.mjs` keeps the planner's plan without
calling Nx. That path stays on the sparse planner checkout and costs nothing
extra (about 24 s); a main push without it adds Install Nx (about 30 s) and
the Nx query (about 10 s) to a run that executes lanes for about 20 minutes.
On main the native app builds (`flutter_build_android`, `_ios`, `_web`) run
only for a native build input (owner decision, 22 Nov 2026): native project
folders, pubspec files and lockfiles, Gradle, CocoaPods and Xcode files, and
native plugin code (`nativeBuildInputGlobs` in `tool/nx/lanes.mjs`). A Dart-only
app change relies on the merge queue's web smoke and the nightly full builds,
so main runs neither; a build lane the CI caller graph selects (its workflow, a
script it runs, a selector) still runs (`mainBuildLanes`). Main's builds upload
nothing: release builds come from the mobile beta and production workflows.
A `workflow_dispatch` with `base_sha` plans exactly like a main push. Nightly
and full runs keep the planner's selection.
Retry a `ci.yml` run with **Re-run all jobs**: every lane job requires the
plan of its own attempt (`producer_attempt`), so **Re-run failed jobs** re-executes
nothing and Required CI exits 64. Only tasks the change affects
select a lane (`--excludeTaskDependencies`): the tasks they depend on do not,
so a website-only change does not run Admin because the website builds
`@catch/web-ui`. Nx inputs name what each task reads. Markdown is not an
input of code tasks; the Functions README and its rate-limit and inventory
audits are the `functions:check` target, so a README edit runs that check
rather than the Functions suite. Each contract family (`contracts-admin`,
`-bigquery`, `-catalogs`, `-client-writes`, `-fixtures`, `-http`, `-patches`,
`-storage`) is its own Nx project, and only the projects that consume it depend
on it: for a BigQuery or HTTP contract change Nx selects Functions and its
readers, not the Flutter app. `tool/nx/lane_inputs.test.mjs` pins these
inputs.
A document a check reads is an input of the lane that runs the check.
`tool/nx/markdown_inputs.test.mjs` requires two things. First, every Markdown
`impactPath` in the tools manifest must be a `lane-tools` input, because
`affected-tools` re-runs those entries in the Tools lane. Second, every script
CI runs that names a Markdown path must be listed. A reader is listed with the
lanes that run its read, and the test checks through `nx affected` that the
document selects those lanes. A mention is listed with why the name is not a
read. Storybook stories and config are capture-freshness inputs, because the
capture workflow renders from the Storybook build.
The `nx-shadow` comparison explains every disagreement by a rule in
`tool/nx/shadow_plan.mjs`, and a fixture from the real commit pins each rule.
In `pr` and `merge_group` it compares Nx with the planner after the manifest
diff narrows it, the selection those runs used before the cut-over. The
cut-over needed a replay of at least 200 main commits with no unexplained
disagreement (#1824: 229 commits, none).
Changes to the shared Harness control plane intentionally run every declared
target. The graph explicitly owns the `Deploy backend` workflows and the
backend package verifier: those changes run Functions,
contracts, rules, policy and the affected Tools check closure without compiling
unrelated clients. Files PR validation never executes run only their own Tools
checks and policy: harness and CI tests, release, deploy and operations
workflows, and `tool/ci` release scripts no PR workflow invokes
(`harness-scoped-control`). Selector controls, including the planner and the
graph, still run every target. For CI configuration
(`.github/**` and `tool/ci/**`), every file PR CI executes or reads still
selects every lane that executes or reads it. `tool/nx/workflow_callers.mjs`
derives this from `ci.yml`: from each lane job it follows reusable workflows,
composite actions, scripts named in `run:` steps, the npm scripts and
`tool/run.mjs check` manifest checks those steps invoke, the modules those
scripts import and the data files they open. A command it cannot resolve
selects every lane, never none. What the plan or source-preflight job executes
or reads (`load-toolchain`, `setup-flutter`, `generate-contracts`) selects
every lane, because every lane needs those jobs. Selector files select every
lane with no narrowing: `ci.yml` and its `Required CI` job, `tool/harness.mjs`
and `tool/harness/**`, `component_graph.json`, the `tool/nx/**` selection code,
`tool/ci/main_push_base.mjs`, `tool/ci/main_push_queue_proof.mjs`,
`tool/ci/required_ci_floor.mjs`, `nx.json`,
`tool/ci/toolchain.env` and every file the planner entry points import or
load; tests in those directories are not selectors. Outside CI
configuration, a tool script or module that a lane job executes selects that
job's lanes: the script a `run:` step names, the `tool/run.mjs` runner behind
`run.mjs check`, and everything they statically import. A gate job selects
every lane. Data files a script names, the app sources it names, and tool
tests and fixtures keep their Nx inputs. This means a broken
`tool/run.mjs` fails in the queue, in every lane that runs it, before main
reuses the queue's result (#1831).
The tools manifest (`tool/manifest/`) selects by semantic diff (`tool/nx/manifest_diff.mjs`)
in `pr` and `merge_group`, in both the planner and Nx: an edit runs Tools and
policy, which run the changed checks and validate the manifest, plus every lane
whose `ci.yml` jobs run a changed or removed entry by name (through reusable
workflows, composite actions, scripts and npm scripts) or run any entry
(`affected-tools`, variable ids, `--all`). Entries compare after
canonicalisation, so reordering and whitespace are no change; an entry that
runs a changed one through `alsoCheckIds` changes too. It selects every lane
when either version fails to parse, anything outside `tools[]` changes
(`version` and `updated` aside), an id is duplicated, an entry has a field the
diff does not know, a selector file changes in the same commit, the other
files do not plan completely, or the history cannot be read. `main` pushes
still run every lane for a manifest edit; the plan job summary and the
`nx-shadow` run on each main push report what the rule would have selected,
until release engineering reviews a week of that data.
Workflow files that checks read as text are covered by workflow policy
(actionlint, zizmor and the wiring tests), which runs for every workflow change.
This narrowing applies to `pr` and `merge_group` alike, with the same closure
and selector rules; pull requests still leave the queue-only lanes to the
queue. `main` pushes and the nightly run are not narrowed by it, and the
nightly full run, which still runs every lane, is the backstop.
In the merge queue the iOS simulator builds (`flutter_build_ios`) run only
when a change reaches an iOS build input (owner decision, 15 Nov 2026): the
apps' native projects, any pubspec, bundled assets, the build, environment and
Maps-key scripts, the toolchain pins in `tool/ci/toolchain.env`, and
`app-build-matrix.yml` with the composite actions its iOS job uses. The list
is `tool/ci/ios_build_inputs.mjs`. The planner filter (`planAffected`, which
records `queueNarrowedCiTargets`) and Nx (`compare()` and the `lane-build-ios`
inputs in `nx.json`) both use it, and `tool/ci/ios_build_inputs.test.mjs` pins
`nx.json` to it and requires every tracked native iOS file to be on it. Harness,
Nx-only and pure Dart changes, Catch UI included, no longer build iOS in the
queue; Android, web and the package suites still compile them. Pull requests
never build iOS, `main` pushes keep their selection, and the nightly builds iOS
every night. The Host design reference check that rides in the Host iOS job
also runs in Tools whenever its inputs change.
`tool/nx/workflow_callers.test.mjs` proves the closure against both the planner
and Nx, with a negative control for each, and pins that an
`app-build-matrix.yml` edit still selects the iOS queue lane. Every tracked
`.github/**` and `tool/ci/**` file is a selector, reached by a `ci.yml` job, or
listed with its reason in `notCalledByCi` in that module; Nx selects every lane
for any other (new, renamed or deleted) CI configuration file, so a new
workflow or script is classified on purpose. The workflows `ci.yml` never calls
(deploy, release, maintenance and operations workflows, and those with their
own pull request triggers) are `harness-scoped-control` in every mode,
including `main` pushes: an edit runs policy and its own Tools checks, and
`component_graph.test.mjs` pins the checks each deploy workflow selects.
`website-release.yml` keeps Marketing (`website-release-control`), whose
validation runs its release-train tests. The tool planner honors the graph's terminal classifications
and includes every declared check plus its transitive dependencies; it does not
reapply a broader workflow glob or drop graph-required checks. Shared CI
orchestration, toolchains, the cross-product delivery core,
unknown files and actual app changes retain their broader validation. A nightly
scheduled full run catches drift hidden by ordinary impact routing.
Dedicated validation-workflow edits run their own lane plus policy validation.
The policy lane runs the existing `agent:harness-v2` wiring suite when Tools is
absent, with the pinned Node version and only root npm dependencies. When Tools
is selected alongside a workflow change, its check closure owns that suite;
ordinary prose keeps its lightweight document checks.
The graph selects validation only. No plan authorizes a Firebase deployment or
a mobile release: `Deploy backend` plans from its own `deploy:backend` deployment record, and
mobile builds run in `Mobile Beta` and `Mobile Production`.

The packaged callable IAM helper is deployment tooling, not compiled Functions
runtime. Its exact script and test paths select backend validation without
redeploying runtime exports. After a Functions deployment, the executor passes
only that phase's verified exact targets to scope-aware packages. Discovery
must find every selected target active before any IAM request; non-callable
HTTP handlers need no callable permission update. Unrelated services are not
read or changed. Older immutable packages retain their original scan through
an explicit capability check; an unknown capability version fails. Existing
conditional bindings and policy etags are preserved when adding the intended
unconditional public invoker binding.

Main pushes plan from the push's `before` commit. Harness, Tools
preflight/execution and Flutter test selection use the union of every path
touched in that committed history, including reversions, merge-parent changes
and transient removed files. Current unowned paths still fail; unowned
transient history broadens validation to the existing nightly/full mode.

A newer merge never cancels a main push run that has started (owner decision,
12 Nov 2026). Main runs share one concurrency group without
`cancel-in-progress`, so GitHub keeps the running run and one pending run, and
a newer merge replaces only the pending one. A replaced run never starts, so
each run plans from the nearest earlier main push run that ran and whose commit
is an ancestor of the head, nearest by commit history rather than by run order
(`tool/ci/main_push_base.mjs`). GitHub can create a queue batch's push runs out
of order, so a run for a later commit may exist before this one; such a run's
window can start after this commit, so it is never trusted to cover it. Every
commit on main is then in some finished run's committed window. When no earlier
run that ran is an ancestor of the head, the run validates everything in the
nightly full mode. Pull requests and nightly runs retain their existing validation
flow.

Root and app-package Flutter unit/widget tests are selected by
`tool/harness/lib/flutter_test_selection.dart` from the exact base and head Git
objects. Dart's parser follows imports, exports, conditional imports and parts
in both snapshots, so deleted or moved dependencies remain covered. Every
ancestor `flutter_test_config.dart` counts as an import of the tests beneath it.
A test that reaches a file-reading file under `test/`, `tool/`, an app's or
package's `test/` or `packages/catch_test_support/lib/` runs only when a
changed path is one that file can read, if those reads are bounded
(`tool/harness/lib/flutter_test_reads.dart`). A file reads files when it
imports `dart:io` or the `repoFile()` library of `packages/catch_test_support`.
Reads are bounded when every path the file gives `File`, `Directory`, `Link`,
`FileSystemEntity`, `repoFile` or `repoDirectory` is a string literal, a
constant of the same file, or an interpolation or conditional of those, or
when the file names its roots in a `// test-selection-reads:` comment
(TESTS.md, "Filesystem reads"). `repoFile` paths are repository paths;
other paths resolve against the test's package directory, so a shared
test-support helper with one is a probe. A changed
path such a test can read counts as covered, so a test fixture with a known
reader no longer keeps the full suite. Any other `dart:io` file is a filesystem
probe and its tests always run, as does a declared file that uses `Process`,
`Directory.current` or `Platform.script`, has a literal or constant-prefixed
path outside its roots, or names a root that is not in the tree. Declared roots
are trusted for computed paths, so the nightly full run is the backstop for a
wrong declaration. Dart files anywhere in the repository are covered by the
import graph.
`dart run tool/harness/lib/flutter_test_selection.dart --probes-only true
--head <sha> --output <file>` lists that always-run set at one commit, each
test with `why`: `probe` (its imports reach a filesystem probe) or
`reads_elsewhere` (a shared reader's relative reads were bounded for another
package's directory). It selects nothing and writes no plan or shards; the
nightly read-map shadow compares this set with what the tests actually read.
Paths outside the packages the shards test (backend, web, design, docs,
tooling, CI, golden and integration suites, the app packages' native folders,
`integration_test/` and goldens, the `packages/catch_ui` and `packages/kernel`
test suites that the package-tests job runs, firebase configuration and
Markdown outside test or asset directories) are probe-only.
A root test can only read them from disk, so the probes cover them without
broadening the selection; a root test that imports one is still selected
through the import graph.
The schema contract Dart under `packages/platform/lib/schema_contracts/generated`
and each context package's `lib/data/generated` is not tracked, so the selector renders it:
`tool/harness/lib/flutter_contract_outputs.mjs` runs
`tool/contracts/generate_schema_contracts.mjs` on archives of the base and head
commits (once when their `contracts/` and `tool/contracts/` trees match) with
the job's installed `functions/node_modules`. The rendered files join both
import graphs, so a change to a tracked file a generated module imports selects
that module's importers, and a `contracts/**` or generator change selects the
importers of each generated file whose content changed. An input that changes
no generated Dart, such as a BigQuery, Admin or runtime-module contract, selects
only the filesystem probes. A changed generated file with no importing test,
a render failure, a `functions/package-lock.json` at a rendered commit that
differs from the installed one, or a commit window that touches a generator
input keeps the full suite.
These inputs keep the full suite: package manifests and the lockfile, analyzer,
runner, build and localization configuration, `.arb` sources, the Flutter SDK
pin and the Flutter CI job, and any path that either snapshot's `flutter:`
manifest section could bundle as an asset. The same goes for test fixtures,
assets, native folders, unknown roots, and any changed `lib/`, `test/` or package
source with no provable dependent test, even when another changed source has
proven coverage.
Scheduled and manual CI resolve their base revision to an exact commit before
binding any lane inputs or artifacts. Nightly and explicit full runs
also execute every test. Native, package, golden, integration, analyzer and
contract checks retain their separate owners.

The selected tests include every app's and package's own
(`apps/<app>/test`, `packages/<package>/test`) but the two suites the
package-tests job runs, and never a `goldens/` or `integration/` folder. Their
`lib/` and `test/` need import proof like the root package's, while an app's
native folders, `integration_test/` and goldens stay probe-only. The plan
records the package directory of each file. Each shard lists its files in
groups, one per package, and runs each group's `flutter test` from that
directory. Each group is its own run and pays a cold compile, counted as 15
test files, so the planner places whole packages, largest first, and splits
only one too large for a shard. A dart:io test file in an app or package
bounds its relative reads against that package's directory, and a test
that reaches a reader bounded for another package always runs. A test config
counts only up to the test's package directory. Coverage includes
`catch_host_app` and `catch_consumer_app`.
`tool/test/flutter_coverage_report.mjs --package-lcov <directory>` rebases each
group's LCOV to repository paths, so each package's `lib/` stays apart.

One job, "Kernel, Catch UI & Widgetbook package tests", runs the Kernel and
Catch UI package suites and then the Widgetbook dependency resolution, golden
inventory and web build, after one shared setup. `host-website.yml`'s queue
validation looks up "Analyze & test", which passes only when every Flutter job
did. Each suite is its own step with `!cancelled()` and its own setup step's success in
its condition, so a failing suite never hides an independent one; any failure
still fails the job, and a final step lists every suite's outcome in the job
summary. On a pull request, each package suite and the Widgetbook steps run
only when the change reaches them (`tool/ci/flutter_package_scope.mjs`).
A suite's closure is its package directory and those of its transitive pubspec
path dependencies (only `lib/` and `assets/` of the root package), plus what
those manifests bundle from outside their directories and every Dart file the
closure's sources reach transitively through relative `import`, `export` or
`part` URIs that leave those directories (Widgetbook's and Consumer's tests
import root `test/` helpers this way), read from the head commit at run time. A `contracts/**` or `tool/contracts/**` change reaches
`packages/platform` and the root package, where the generated contract Dart
lives. These keep every suite running: a workspace input (any `pubspec.lock`,
`analysis_options*.yaml`, `l10n.yaml`, `build.yaml`, `dart_test.yaml`,
`.metadata`, `tool/ci/toolchain.env`, `tool/harness/**`, the scope script, the
Flutter CI workflow or its setup actions); any path no rule classifies; and a
manifest the script cannot read. A `packages/*` directory with a
`package.json` and no `pubspec.yaml` (the React and web packages, found in the
head tree at run time) is classified as web-only, so a change there skips
every suite unless a closure bundles or imports one of its files. A skipped suite leaves its job green with a
"not affected: <reason>" summary, so the Required CI names are unchanged.
Merge queue, main, nightly, manual and full runs execute every suite.

### Semantic checks gate

Whole-repo semantic checks block a merge only after a clean replay (owner
decision, 22 Nov 2026; evidence in
[plans/semantic_check_replay_report.md](plans/semantic_check_replay_report.md)).

**Which checks are in the gate.**
- A check is in the gate when its own manifest file, `tool/manifest/tools/<id>.json`, carries `"queueGate": "always"`. There is no shared list.
- `"candidate"` marks a check still gathering history: it runs and reports, and never blocks.
- Three checks joined the gate with a short but clean replay (21 to 27 commits, no failures) at the architecture sign-off (#2445): `audit:functions-contexts`, `contracts:client-write-contracts` and `contracts:bigquery-export-paths`. They also block in the functions and contracts lanes, which run them only when Nx selects the lane; the gate blocks every merge-queue entry, so a change to a file only the check reads (the context map, an export env file) cannot skip them.
- `contracts:account-deletion-erasure` joined the gate with sign-off condition 3 (#2444): every registered collection whose schema holds a uid needs an entry in `functions/src/safety/accountDeletionErasure.json`. It also blocks in the contracts lane.
- Three checks joined the gate on 24 Nov 2026 after #2496 merged with `tool/contracts/schema_modules.test.mjs` failing. That test ran only in the Tools lane, which reports and does not block, so main went red. The three are:
  - `contracts:schema-modules`: the checks of `contracts:generate-schemas` (the schema module and schema spec tests) as their own whole-repo tool, about 2-4 s. The generator itself cannot gate, because the gate runs a tool's manifest command and `validateQueueGates` refuses generators.
  - `docs:function-catalog`: promoted from candidate, 0.1 s.
  - `data:run-record-adoption`: 0.1 s.

  Two other Tools-lane consistency checks stay out because they are too slow for the 10 s budget: `firebase:function-binding-intent` (about 60 s) and `contracts:organizer-nomenclature` (9-15 s). Affected-tools selection still runs them.
- `node tool/ci/semantic_gates.mjs list --candidates` prints both.
- `validateQueueGates` (`tool/lib/semantic_gates.mjs`, run by `meta:tool-manifest`) admits the field only on an active whole-repo check: local, non-generator, a repository script, no Flutter or browser setup.
- `tool/lib/semantic_gates.test.mjs` pins the approved list. A gated check leaving the manifest, losing its field, or a new gate fails that test until the list changes on purpose.

**How the runner works.**
- `node tool/ci/semantic_gates.mjs run` runs each gate's manifest command, serially and all of them, even after a failure. It writes a step summary and, with `--timings <file>`, per-check timings.
- It needs what the tools lane prepares: root and Functions dependencies, the schema contracts, and the Admin build modules.
- A gate that also matches affected-tools still runs in the tools lane. That duplication goes in a later phase.

**The budget.**
- Every gate must stay under 10 s at p95.
- `node tool/ci/semantic_gates.mjs budget --timings-dir <dir>` reads the newest nightly timings and lists any gate over budget, with the fix: speed it up, or drop its `queueGate` so affected-tools selects it only when its `impactPaths` change.
- It is report-only: a slow check is not a broken `main`, so it posts a "Semantic gate over budget" issue instead of failing the nightly.
- The nightly budget report is the `semantic-budget` job of `Main CI alert`: it keeps that one issue in step (opened, its body updated, closed once every gate is back within budget).

**Where it runs and gates.** The `Semantic checks` job in `ci.yml` runs the gates (with `--candidates`) on:
- every `merge_group` run. Required CI needs it, so a failed gate fails Required CI. Its "Require every selected lane" step also demands `success` in a merge-queue run, the nightly and a `main` push with no queue proof, so a skipped job cannot pass there either;
- every non-draft pull request. It continues on error there, so an author sees a red job before queueing, but Required CI is not blocked;
- the nightly, which provides the budget timings;
- a `main` push with no merge-queue proof (a bypass or a stale proof), where it feeds Main CI alert like any other lane.

The job takes no plan selection, and uploads `semantic-timings-<run>-<attempt>` for the budget report.

### Tool buckets

The full Tools matrix (control-plane changes, the nightly, a full dispatch)
runs every active tool in six jobs, `Tool checks (bucket-1)` to
`(bucket-6)`. `tool/ci/tool_buckets.mjs` (manifest `ci:tool-buckets`) assigns
each tool to exactly one bucket by longest-first balancing over the measured
seconds in `tool/ci/tool_bucket_timings.json`. Tools that share a check command
or the shared Functions build are placed together, so the runner still runs
each shared command once. A tool the file does not list
yet counts as its `defaultSeconds`. Each bucket installs only the setup its
tools' CI requirements need (Flutter, `pub get`, ripgrep, root and Functions npm,
the browser), by the same projection the affected job uses, and the balancing
counts that setup (`SETUP_SECONDS`), so tools with the same needs gather. A tool
that declares no `ciRequirements` needs the full setup, so declaring them lets
more buckets skip it. Checkouts keep full history: ratchets compare with
`origin/main`.

- See the split: `node tool/ci/tool_buckets.mjs plan`.
- One bucket's tools or setup: `ids --bucket <n>`, `setup --bucket <n>`.
- Refresh the timings after the buckets drift (the test fails when bucket
  finishes, setup included, differ by more than a minute): save each bucket job's log from a recent
  full-matrix run as `<run-id>-<job>.log`, then run
  `node tool/ci/tool_buckets.mjs regenerate --runs <run-id,...> <log>...`.
  GitHub returns only a log's last lines, so a long bucket log can start
  partway; add `--fallback tool/ci/tool_bucket_timings.json` to keep the
  current seconds for tools the new logs do not cover.
  Logs from several runs are averaged per tool.
- Some tools run in Tools only in some runs: a full dispatch or the nightly
  selects the marketing lane, and Tools hands it the website build, Storybook
  build and Storybook accessibility check ("provided by the required same-run
  React marketing lane"). Such a line gives that tool no sample, and a tool
  handed over in any log takes its longest run from the logs where Tools ran
  it, because tools-only PR and queue runs execute it in Tools. Include at least
  one such run (a tools-only PR's full matrix) when regenerating;
  `source.handedOverWithoutMeasuredRun` lists any tool still unmeasured.
- The first `dart analyze` and `flutter test` in a job pay a one-off analyzer
  and test-runner startup (about 26 s and 9 s). Regenerate takes it off the
  first such tool in each log and `SETUP_SECONDS` charges it to every bucket
  with `pub get`, so the cost stays with the bucket.

Bucket names carry no meaning: no ruleset, Required CI need or test pins a
tool to a named bucket, so a regenerated split changes only which job runs it.

### Selected Check Contracts

The graph selects obligations; selection is not execution evidence. Selector-control
edits compare the actual Git base and head graph/engine snapshots on identical
changed paths and require the union of their full validation targets. Main
comparison includes transient and reverted paths in the committed window.
Comparison artifacts record selected IDs, differences, source and selector-input
hashes; they are not executed-test evidence or a cross-SHA reuse permission.
Missing snapshot dependencies and incomplete selection fail closed.

Orchestration job guards use `!cancelled()` so cancellation can terminate the
planner and aggregate instead of leaving an `always()` job running. Failed runs
still execute the rejecting aggregate; every selected target requires a
successful owning job. Drafts skip planning and publish no Required CI context
until they are marked ready. A cancelled workflow has no
successful validation authority. Reusable Flutter and Tools aggregates use the same cancellation guard. See [GitHub cancellation semantics](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-cancellation).

The required source preflight runs beside the validation lanes, from a full checkout
with pinned Node/Flutter and selected generator dependencies. It checks the
structural and generation obligations in `verify_local.mjs`, collects failures,
and refuses unavailable checks. Sparse planning explicitly allows deferral;
that preliminary result cannot satisfy the required complete preflight job.
No lane waits on it or reads its result; Required CI lists it and accepts only
its success, or its skip on a run that cites a passing queue run for the same
source.

Preserve these contracts when narrowing work:

| Invariant and owner | Inputs and trigger | Environment and evidence | Failure action |
|---|---|---|---|
| Backend permissions and transaction behavior; backend platform | Functions source/tests/package inputs, Rules, and generated backend contracts conservatively select backend integration | Pinned Node/Java/Firebase CLI, Firestore and Storage emulators; strict runner rejects missing emulators, zero executed tests, failures, skips and TODOs. Seven-day artifact records selected/executed tests, summaries, source SHA, Node version and input hashes | Repair the failing assertion or missing execution; do not replace an emulator run with ordinary Functions discovery |
| Root Flutter behavior; app platform | Every changed Dart source needs a base/head import-path proof; unproven mixed paths retain full selection | Pinned Flutter; existing selected-file/shard artifacts and actual test results | Repair coverage or retain full fallback; filesystem probes do not establish coverage for unrelated files |
| App journeys and rendering; app platform | App source changes select visual/integration obligations | Independent Ubuntu headless journeys; macOS goldens, repeated Widgetbook rendering and native smoke remain separate required jobs | Fix the earliest behavior/render assertion; native dependency retry never retries a product assertion |
| Generated schema freshness; backend platform | Generated schema bindings and backend package inputs select Contracts, including output-only edits | Contracts installs Functions generator dependencies and executes checked-source freshness commands | Run the named generator, inspect the diff and rerun freshness; a plan's codegen ID alone proves nothing |
| Component/route/design source integrity; design system | Existing semantic checks and seeded dedupe probes remain blocking | Design parity retains component, route, screen, feature and preview contracts; focused similarity tests exercise reporting code | Repair the named source invariant; metadata checks do not establish live Figma or pixel parity |
| Capture provenance and website image copies; marketing website | Website, shared React, capture-tool and capture-image inputs select capture freshness and full React validation. App inputs select neither: Marketing Website produces captures for that commit before it publishes | Pinned macOS canonical producer renders or validates exact-source captures; Linux consumers verify immutable artifact identity and import before builds; selected lane must succeed in finalization and Required CI. The merge queue skips the macOS render; there the marketing lane builds with the tracked images only when the run's own jobs prove the render was deferred, and the main push and nightly render | Repair the source or producer failure; never replace missing artifact proof with stale tracked images or restamped PNGs outside that proven queue deferral |

Whole-product widget similarity is advisory and has no product acceptance
threshold. Request it explicitly with `check_design_parity.mjs --check --reports`
or run its registered report command. Its extractor/clustering probes and focused
generator regressions remain blocking. Scoped snapshot/export checks prove only their documented source/metadata
invariants; the explicit handoff command checks all of them together.

Use GitHub run/job timestamps and execution artifacts to measure time to first
actionable failure, ready-to-merge latency, completed job-seconds by runner,
reruns, selector misses, unexpected skips and regeneration-conflict effort.
Record source/toolchain identity and deduplicate retained job IDs across retry
attempts. These observations are not money saved or proof permitting cross-SHA
result reuse. Keep run measurements in task/CI evidence, not tracked ledgers.

The same planner follows the lint engine's seeded and generated probe imports.
The expensive Catch UI plugin smoke check runs when its engine, configuration,
corpus or transitive probe APIs change, and on full runs. When the actual Tools
plan already selects that registered check, Flutter consumes the same CI run's
required Tools result and omits its duplicate invocation. Standalone Flutter
runs retain their own engine check. The engine stages its existing fixture
libraries together and supplies every exact file to one analyzer process.
Positive and negative assertions remain per-file; plugin failure, missing
fixtures or malformed diagnostics fail the run. The application analyzer and zero-diagnostic
gate still run on every selected Flutter lane. The workspace analyzer saves its
root diagnostics once; the lint gate and report reuse that output instead of
launching a second root analysis.
Selector safety tests run before any selective job can proceed; planner failure
fails the aggregate. The selected inventory and reasons are CI artifacts, not
a tracked registry.

Each selected test shard collects line coverage during its single test run
and fails unless it uploads that LCOV. The coverage job requires all planned
shard artifacts and merges their observed lines without rerunning tests or
counting shared source files twice. Coverage is visibility-only, so the merge
runs only outside pull requests and queue groups (nightly and unverified main
runs); a pull request does not wait a runner turn for it. Compare nightly
reports for full-suite trends. A shard
containing only repository probes can legitimately observe no product lines.
The planner sizes the matrix to the selection: one shard per 125 files of
work, where each package adds 15 for its compile, between one and five
(`shardCount` in `tool/harness/lib/flutter_test_shards.dart`), so a small
selection doesn't pay the setup and runner wait of five shards. The matrix
contains at most five nonempty shards and the required aggregate
rejects missing planner or test results, and a missing coverage result outside
pull requests and queue groups.

The orchestrator also owns cancellation. Reusable fanout workflows must not
derive a concurrency group from `github.workflow`: inside a called workflow
that value is the caller name, so sibling lanes would share one key and cancel
one another. Standalone/manual workflow dispatches may add a distinct
workflow-specific key, but normal CI fanout inherits the orchestrator boundary.

Local `node tool/harness/verify_local.mjs --base origin/main --list` resolves
Tools checks through the same affected-tool planner and registered runner as CI,
including full fallback. Literal package working directories are preserved;
commands with unresolved environment or Actions context remain explicit gaps.
Each Tools bucket uses one runner invocation, so identical registered commands
execute once across its tools in manifest order; tools that share a command are
always assigned to the same bucket (see Tool buckets). Repeated
`--category` arguments retain that behavior locally; every category must exist
before any check executes. Local checks
stop on shell pipeline failures and incomplete ownership cannot report success.

When the actual CI plan selects Marketing, Tools reuses that same run's required
React marketing accessibility and screenshot comparisons. It omits only the
two exact registered browser commands; syntax, configuration and scanner
self-tests still execute. The required aggregate owns both lanes, so a failed
or cancelled React check still blocks CI. Reusable and standalone Tools runs
default to executing their own browser checks. No result crosses source commits
or CI attempts, and altered commands lose the omission until their equivalence
is verified again.

On a Marketing main push, `ci.yml` owns React validation and its canonical
native capture producer. `marketing-website.yml` waits up to 90 minutes for the
exact source/workflow/run/attempt. It verifies executed-job timestamps against
the attempt start and selects only the exact attempt's capture artifact by name,
ID and digest. Rehydrated old job results cannot authorize a new attempt. The
consumer independently verifies the artifact and its bytes again before import.
Missing, failed, cancelled or ambiguous evidence blocks packaging.

An explicitly skipped Marketing lane requires standalone React validation. If
that same CI attempt produced captures for a native-only change, its exact bundle
is reused; otherwise standalone validation requests the existing producer once.
Manual validation uses the same path. Native source, fixture, package/font and
capture helper changes trigger Marketing Website so refreshed media can reach
its existing main release path. No source or attempt crosses this boundary.

Production packaging still materializes read-only live organizer listings,
validates production environment inputs and builds exact production bytes. It
compares the built image and manifest bytes with the verified capture bundle
before the existing Hosting package inventory and promotion checks. Recovery
promotes an existing package without regeneration. A PR bundle never supplies
production bytes. The contracts remain `ci:main-marketing-validation` and
`ci:web-hosting-delivery-workflow`.


Flutter reuses design parity and handoff checks only when the actual required
Tools plan owns their complete registered checks. Standalone Flutter runs default
to executing them. Otherwise its handoff step selects Figma/Claude/context checks
from the exact committed input window; full runs and control changes retain all
handoff checks. Ordinary unrelated app logic no longer regenerates the context
pack. Failure or cancellation of the owning Tools lane still fails Required CI.

Design parity source checks are explicit commands in the tools manifest (`tool/manifest/tools/`),
shared by the local umbrella and the tool runner. Identical scanner commands run
once: their tools always share one tool bucket. Whole-product similarity and
advisory migration reports remain explicit `--reports` output. These prove
source contracts, never live visual parity; generated reports do not replace UI
journeys, renderer tests or ownership checks.

Route inventory version 5 records semantic presentation identities, not physical
line positions or a hash of the entire router file. Its router fingerprint includes
the configuration and reachable local callable signatures/bodies; route deletion,
retargeting and composition changes still invalidate it. Imperative identities hash
the normalized builder and fullscreen-dialog expressions, with an occurrence
counter for identical presentations. The resolved Dart checker independently
reconstructs those identities and verifies each typed presentation owner. Use
`node tool/ui_capture/check_route_inventory.mjs --locations` for current diagnostic
lines and `--update` to regenerate after a semantic route change. Review the
resulting route/capture obligations rather than editing hashes by hand.

The complete impact plan is written to `build/ci/impact-plan.json` and rendered
from that file. Only bounded booleans and role arrays cross the GitHub step/job
output boundary, alongside bounded test-shard descriptors. Do not expand the
per-file plan into an environment variable:
large pull requests can exceed the operating system argument limit before the
summary shell even starts.

Generated Dart bindings under `packages/platform/lib/schema_contracts/generated/**` are
validation inputs, not mobile-release authorization. They run the Flutter
analysis/test lane but do not select iOS, Android, web artifact builds, or a
Consumer/Host internal release on their own. A mobile release requires an
owning runtime-source, native-platform, asset/dependency, or mobile-build-control
change. This keeps backend/admin contract generation from producing signed app
artifacts while still detecting stale or invalid Dart bindings.

Backend validation and backend deployment are also separate decisions.
CI-control changes intentionally validate Functions, contracts, and rules, but
they do not authorize a Firebase mutation. Only directly owned Functions,
rules, index, or Storage-rules sources may emit their bounded deploy group;
contract and Firebase configuration changes alone never grant mutation. After
every selected validation lane passes, CI packages those explicit groups once,
but no workflow promotes that package: `Deploy backend` deploys the exact
`main` commit instead (see Deploy Backend).

The app package-graph gate must also work in a clean checkout before
`flutter pub get`. It validates governed native-package declarations directly
from each app package and enriches the report with Flutter-generated plugin
metadata when available. Release receipt checks remain the authoritative proof
that forbidden native frameworks are absent from the compiled Host payload.

The current workflows are:

| Workflow | Purpose |
|---|---|
| `.github/workflows/ci.yml` | Always-running impact planner, reusable-workflow fanout, scheduled full matrix, and stable required aggregate. |
| `.github/workflows/flutter-ci.yml` | Reusable design parity, exhaustive root-and-nested-package analysis, fail-closed unit/widget test selection, and UI lint smoke checks. |
| `.github/workflows/functions-ci.yml` | Functions lint/test plus the Firestore contract check and the Functions context check (`audit:functions-contexts`) on Node 24. On a pull request, `npm test` runs only the node --test files the change can reach (`tool/impact/functions_unit_test_selection.mjs`, through `CATCH_UNIT_TEST_SELECTION`); a change outside `functions/` and `contracts/` reaches a test only when its import tree can read that path (`tool/lib/functions_test_reads.mjs`, `// test-selection-reads:` declarations), and a tree with an unbounded read keeps the broad top-level-folder rule. The merge queue, main and nightly run every discovered test; the nightly also keeps a JUnit report for the test selection miss report. |
| `.github/workflows/firestore-rules-ci.yml` | One `Plan emulator shards` job runs the Firestore and Storage contract checks and chooses the strict emulator tests; then zero, one or three emulator shards run them. A pull request no strict test can reach starts no emulator, up to 15 selected tests run in one shard, and merge-queue, main and nightly runs always use three. npm, the Firebase CLI and the emulator jars are cached. |
| `.github/workflows/contracts-ci.yml` | Validates the `contracts/` schema source of truth: source validity, generated-output freshness, schema/type boundaries, path literals, and rules semantics. It also runs the client-write contract, BigQuery export path, composite query index, read-limit and account deletion erasure checks (`contracts:client-write-contracts`, `contracts:bigquery-export-paths`, `contracts:firestore-query-indexes`, `contracts:firestore-read-limits`, `contracts:account-deletion-erasure`), which block Required CI with the lane. |
| `.github/workflows/operations-ci.yml` | Reusable Operations platform contracts, tests, boundaries, and CLI smoke lane, selected independently from general repository tooling. |
| `.github/workflows/app-build-matrix.yml` | Reusable role/platform-selective dev web, Android debug APK, and parallel per-role iOS simulator build gates. Cheap app-structure ratchets run before any expensive compile. |
| `.github/workflows/backend-deploy.yml` | The one backend path: dev on every backend-relevant merge, prod automatically after dev succeeds. See Deploy Backend. |
| `.github/workflows/_backend-deploy.yml` | Reusable per-environment job: credential-free plan from the newest `deploy:backend-functions` (else `deploy:backend`) deployment, readiness check, index `READY` wait, `deploy_firebase_targets.sh`, a `deploy:backend-functions` deployment once Functions pass parity, rules drift check, then a `deploy:backend` deployment records the commit. |
| `.github/workflows/data-validation.yml` | Read-only Firestore data validation, nightly and manual. |
| `.github/workflows/app-check-watch.yml` | Daily, report-only prod watch of iOS App Check: DeviceCheck or failed App Attest exchanges, or an iOS app's ALLOW verifications dropping to none, keep one issue open. See "iOS App Check provider check". |
| `.github/workflows/booking-check.yml` | Daily, report-only prod check that phone codes and walkthrough bookings still add up; keeps one count-free issue open while a rule fires. See "Walkthrough booking check". |
| `.github/workflows/_web-hosting-build.yml` | Builds one production Admin or Marketing Vite bundle or standalone Host Flutter web bundle, packages one lifecycle-hook-free Hosting target, and publishes workflow/run/source-bound bytes with an exact file inventory. |
| `.github/workflows/_web-hosting-promote.yml` | Downloads one Hosting artifact by immutable id, installs the pinned Firebase CLI before credentials, verifies the GitHub digest and every packaged byte, then promotes without installing source dependencies, rebuilding frontend bytes, or rematerializing organizer data. |
| `.github/workflows/marketing-website.yml` | Validates marketing source and Storybook accessibility, calls the exact build/promote adapters on matching `main` pushes, then requires production 404 and launch-route postconditions. |
| `.github/workflows/admin-website.yml` | Reuses the merge queue's Admin validation of the exact commit, or validates Admin source itself when the queue did not run it, then calls the exact build/promote adapters, which check live callable dependencies, for the production `admin` target. |
| `.github/workflows/host-website.yml` | Validates the Host target, then reuses the merge queue's Flutter validation of the exact commit, or runs standalone roster tests and Host-owned Flutter analysis itself when the queue did not run it, then builds and promotes the independent production `host` target. |
| `.github/workflows/release-readiness.yml` | Manual prod release gate. Fails first while an open issue carries `release-block:mobile` (see Main CI alert). |
| `.github/workflows/mobile-beta.yml` | Nightly (when app sources changed) and on-demand fastlane test builds: builds, verifies and uploads each app to TestFlight internal testers or the Play internal track in one job, with build provenance. See Mobile releases. |
| `.github/workflows/mobile-production.yml` | Reviewer-gated fastlane promotion of a build testers already have: App Store review submission or a Play staged rollout, with no rebuild. See Mobile releases. |
| `.github/workflows/store-listing.yml` | Manual fastlane download of the App Store and Play store listings into a reviewable artifact, or reviewer-gated upload of the committed listing in `fastlane/metadata/<role>/`. See Store listings. |
| `.github/workflows/observability-evidence.yml` | Manual Crashlytics and Analytics evidence capture. |
| `.github/workflows/website-production-observability.yml` | Best-effort quarter-hour and manual production probes, offset from busy cron boundaries with a sparse checkout of the standalone probe. GitHub scheduling is not a latency SLA. |
| `.github/workflows/branch-hygiene.yml` | Daily semantic branch audit, supervised integrated-ref candidates, and an issue plus failed run for stale code outside `main` without an open PR. |

The Host Website push filter follows its production byte closure explicitly:
Host/runtime source, declared assets and fixtures, production Host Firebase
configuration, the app-target resolver, and the environment wrappers. It must
not use `tool/platform/**`; validator-only and external-store-status changes
belong to CI and must not rebuild or deploy production Hosting.
No production Hosting caller may list `*.test.mjs` in its push filter. Test
changes are validated by CI; they do not alter deployable bytes and therefore
cannot authorize an Admin, Marketing, or Host production promotion.

### Shared iOS dependency policy

Edit `tool/platform/ios/Podfile.template` and
`tool/platform/ios/CatchBuildSettings.xcconfig.template`, then run
`node tool/platform/sync_ios_pod_policy.mjs --write` before native builds. The
Consumer and Host Podfiles and Runner settings are generated verbatim;
their separate Pod lockfiles, plugin graphs and app targets remain independent.
`platform:ios-pod-policy` checks freshness in every selected iOS-native lane,
and the existing compile-codegen catalog selects the same check before commit.
A checkout with current generated files needs no extra generation step.
Generator or template edits retain both iOS validation builds and freshness
checks. The nightly `Mobile Beta` path gate builds new TestFlight builds only
when files under `apps/` or the other app inputs change.

Each generated Podfile contains the complete policy. Do not replace it with a
runtime Ruby import: Flutter's warm-checkout pod-install decision and
CocoaPods' checksum observe the Podfile itself. The generator writes only
changed outputs and never updates dependency locks or installation receipts,
so no-op generation avoids extra installs and failed installs remain pending.
The app's explicit-module setting and the Podfile's pod-target setting apply
to different build targets; both remain required while CocoaPods is in use.

### iOS App Check provider check

Both iOS apps choose their App Check provider natively:
`OutmoreAppCheckProviderFactory` in each `AppDelegate.swift` is set first
thing in `didFinishLaunching` and returns App Attest on a device. Firebase
makes its App Check instance during native startup, before Dart's
`FirebaseAppCheck.activate()` runs, and keeps the provider it was made with.
On 18 Dec 2026 a Flutter upgrade changed that order: both apps used the SDK's
DeviceCheck default, which this project has no key for, every Firestore read
was refused, and nothing in CI noticed (#3004 added the factory).

`tool/ci/ios_app_check_provider_check.sh <dev|prod> <consumer|host>` builds
a probe of one app as a debug iPhone simulator app, installs and launches it
with `simctl`, and reads the result the probe writes to the app's temporary
directory. The probe (`apps/<app>/integration_test/app_check_provider_probe.dart`,
body in `packages/catch_test_support/lib/app_check/`) runs the app's real
entrypoint, waits for its Firebase start (through activate()), forces a token
refresh and a limited-use token from Dart, and records how many token requests
the native factory's provider served. On a simulator the factory returns
`OutmoreSimulatorAppCheckProvider`, Firebase's debug provider counting the
requests it serves, and the simulator-only `outmore/app_check_probe` channel
reports that count, never a token. The check passes when the count rose. The
requests themselves are refused on CI, where simulators have no registered
debug token, and after that the SDK's backoff keeps the cached refresh from
reaching the provider; the limited-use request still reaches it (1 to 2 on
both apps). It fails when the factory line goes, or when a Flutter or Firebase
upgrade makes the App Check instance before it: the count then stays at zero
(0 to 0 on both apps with the line removed). It does not use `flutter test`,
which on CI waited forever for a debug connection. `tool/flutter_with_env.sh`
lets this one target build only as a debug simulator app, and the check fails
with "did not run the probe target" when the app it built ran another
entrypoint.

`Mobile Beta` runs it with the prod configuration in each iOS job before the
fastlane lane, so such a build is never uploaded to TestFlight. The App Build
Matrix's iOS simulator jobs run it with dev after their build, which puts it
in the merge queue for every iOS build input (the native projects, every
pubspec and lockfile, `tool/ci/toolchain.env`'s Flutter pin, and
`packages/catch_pages/lib/frame/app_bootstrap.dart`) and in the nightly. Run it locally with
one simulator at a time; it uses a booted iPhone simulator if there is one,
and replaces that simulator's installed copy of the app with the probe.

`.github/workflows/app-check-watch.yml` watches the builds people already
have, daily and read-only on prod (`tool/ci/app_check_watch.mjs`). It reads
Cloud Monitoring counts for the last 24 hours: App Check exchanges by method
and response code, and verifications by app and result. Any
`ExchangeDeviceCheckToken` call (no app here uses DeviceCheck), any failed App
Attest exchange, or an iOS app whose ALLOW verifications drop to none after a
week with some opens the issue "Prod iOS apps are not getting App Check tokens
from App Attest", comments on it while it lasts and closes it on a clean day.
Builds made before #3004 keep calling DeviceCheck until testers update, so
check which build is in use first. It never reads or prints a token. The
repository is public, so the issue and the job's log name the kind of problem
without its totals; `node tool/ci/app_check_watch.mjs --details`, on your own
machine with a gcloud login that can read prod's Cloud Monitoring, prints them
and refuses to run in CI.

### Walkthrough booking check

`.github/workflows/booking-check.yml` runs `tool/ci/booking_check.mjs` daily,
read-only on prod with prod's existing workload identity. It exists because
"Text me a code" on `/host/walkthrough/` once reloaded the page before any
code was sent, and nothing noticed until the owner tried it. It reads Cloud
Monitoring totals only, never a person's record:

- phone codes sent (`SendVerificationCode` 200), refused for reasons that are
  ours to fix (401, 403, 429, 5xx) and refused for a bad number (400, the
  visitor's mistake), by API key: Firebase's Browser key is the website, its
  iOS and Android keys the apps;
- codes confirmed (`SignInWithPhoneNumber` 200; a 400 is a wrong code);
- booking page loads (`getWalkthroughSlots` 200, which every load asks for),
  booking requests and server errors (`bookWalkthrough`), and accepted
  waitlist and host-lead submissions (`joinWaitlist` 200).

It asks for attention when the website sent codes in the last 7 days and none
was confirmed, when code requests on the website or iOS key were mostly
refused for reasons of ours, when `bookWalkthrough` answered with a server error, or when the
booking page loaded at least 15 times in 14 days with no booking request and
no website code request. Bookings falling is not a rule: daily bookings vary
too much for one. The minimums are explained in the script.

It cannot see whether a visitor reached the code step, which website page a
code came from (every page shares the browser key), or a code confirmed on the
booking page with no booking request after it. Nor does it alert on the
Android key: automated callers without an App Check token are refused there
every day with the same 401 a broken app would get, so real phones failing
to get a code on Android are hidden among them. A page that breaks before the
code is sent is caught only once enough people load it; the browser test
before each website release is the first line for that.

A failed sign-in step on the website also reaches Sentry, as a `SignInFailure`
named `sign-in <send-code|verify> failed: <reason>`
(`website/src/features/account/signInFailure.ts`). The reason is a Firebase
Auth code from a fixed list of ones that are ours to fix (reCAPTCHA, App Check,
quotas, project settings, the network, Firebase itself, and its own refusal to
send a text, `auth/error-code:-39`; a trailing dot the SDK keeps from the
server's sentence is dropped), `auth-other`,
`not-configured` or `unexpected`. The visitor's own mistakes (a wrong or expired
code, a bad number) and the account boundary's plain-language refusals send
nothing. The report is a new error made only of that name, never the original
error. Each name goes once per page load, and pages on a private link (the
manage page, `/account/`) never report. It reports failures only, with no
successes, attempts or counts, so it runs without a cookie choice, like the
site's other error reports.

The booking itself reports the same way, as a `WalkthroughBookingFailure`
named `booking <slots|book> failed: <problem>`
(`website/src/features/walkthroughs/walkthroughBookingFailure.ts`). The problem
is the one the page already chose from its closed list (`app_check`,
`rate_limited`, `invalid`, `not_configured`, `offline`, `not_found`,
`not_yours`, `failed`, and `request_changed` when the fresh request is
refused too). The booking's ordinary answers send nothing: a taken or
closed time, an existing booking, or a number that isn't verified or doesn't
match. A failure to read the slots always reports. The same rules apply: a new
error made only of that name, each name once per page load, failures only.

The repository is public, so the issue "The walkthrough booking check needs
attention" and the job's log carry no totals, rates or rule names. Run
`node tool/ci/booking_check.mjs --details` on your own machine, with a gcloud
login that can read prod's Cloud Monitoring, to see which rule fired and the
totals behind it; it refuses to run in CI.

It needs two APIs on in prod: Cloud Monitoring, and the API Keys API, which
it uses to tell the keys apart by name (it never reads a key string). Both are
in `infra/bootstrap/bootstrap.sh`. With the API Keys API off, the run fails
before it reads any total, with "apikeys.googleapis.com answered 403", and
opens no issue. A local `--details` run can still work then, because your own
gcloud login may bill that call to another project, so check a change with a
run of the workflow itself.

#### The browser check before each website release

`Next Website Preview` runs `website/scripts/next/walkthroughSignInCheck.mjs`
against the built container, after the consent tag check and before the image
is kept or anything is deployed. In Chromium and WebKit, at 390 and 1280px, it
books a walkthrough from a chosen time to the confirmation. Along the way it
sends a code that fails, then one that works, enters a wrong code, an expired
code and the right one. The page must never reload. The time and details must
survive each failure, and exactly one booking must be sent, for the chosen
time. Firebase Auth, App Check, reCAPTCHA and the booking callables are stand-ins,
and every other outside request is refused, so no text is sent and nothing
reaches a live project. The container's own server is configured for
production (the production image answers 503 for any other project), so the
page may only read from it: GET and HEAD, no `/api/*` route. Any other request
fails the run and names its method and path, never its body. It runs main's
copy of the check with the release's own labels, under a 5-minute
step timeout. A failure stops the release before anything is deployed. To run
it yourself against a local build, start the production server (`npm run
start:next --workspace catch-marketing`, with `CATCH_WEBSITE_STAGE=production`,
`CATCH_PUBLIC_FIRESTORE_PROJECT=catch-dating-app-64e51` and no Google
credentials) and run `node website/scripts/next/walkthroughSignInCheck.mjs
http://127.0.0.1:3107`. `WALKTHROUGH_CHECK_ENGINES` picks the engines, and
`WALKTHROUGH_CHECK_EVIDENCE` names a folder for screenshots.

**Rollbacks skip it.** The promotion's automatic rollback and the emergency
path both re-clone a version already on Hosting without a rebuild, so the
preview job never runs:
`firebase hosting:clone catch-dating-app-64e51@<version> catch-dating-app-64e51:live --project catch-dating-app-64e51`,
with `<version>` from the failed promotion run's `rollback.json` artifact (see
"Website rollback to the static Vite build", step 2). That version passed this
check only if its own preview ran it. Releases previewed before the check was
wired, and the static Vite build, never did; a version older than #3212 also
has the reload the check catches.

### Apple builds run the target they name

Each flavored Runner configuration in the iOS and macOS projects
(`Debug|Profile|Release-dev|prod`) sets `FLUTTER_TARGET` to its
`lib/main_<env>.dart`. That project setting wins over the `-t` Flutter writes
to `Generated.xcconfig`, so a flavored `flutter run`, `build` or `test` with
another target used to build and run the normal app without a word: the App
Check probe first, and the Consumer's native-prod payment acceptance run
(`-t integration_test/cat151_razorpay_acceptance_harness.dart`, whose
`Profile-prod` build resolved `FLUTTER_TARGET` to the app's `main_prod.dart`).
`tool/flutter_with_env.sh` now writes the command's own target (the `-t` it
passes, or a single device integration-test file) to
`<app>/build/flutter_target_override.xcconfig` and exports it as
`XCODE_XCCONFIG_FILE`, which Xcode applies over every project setting; a
caller's own `XCODE_XCCONFIG_FILE` is kept through `#include`. Other platforms
ignore it. `tool/flutter_with_env.test.sh` pins the file's contents, and the
iOS App Check provider check proves on a simulator that the built app runs the
target it named. Run flavored Apple builds through the wrapper, not bare
`flutter`.

### Dependency maintenance

GitHub-native Dependabot is the sole routine dependency-update service. It
checks npm, Pub, and GitHub Actions each Wednesday, groups compatible minor and
patch updates into at most one open pull request per ecosystem, and keeps
security updates grouped separately. Functions npm updates come on the first of
each month instead, because a merged Functions lockfile change redeploys every
Function that loads a changed package; security updates still open
immediately. Major versions are deliberately excluded:
each major upgrade needs its own impact review and full selected CI evidence.

Dependabot pull requests merge without a click.
`.github/workflows/dependabot-auto-merge.yml` turns on auto-merge for every
Dependabot pull request that is not a major version, so it joins the merge
queue once Required CI passes. It first waits for the pull request's whole CI
run, and turns auto-merge on only when every job passed or was skipped,
including the reporting lanes (tools, operations, docs-policy, app-builds)
that Required CI leaves out under the sprint floor. A person reads those lanes
before merging their own pull request; nobody reads them for a Dependabot
update, and #2553 merged with the icon-catalog check red in the tools lane. A
red or unfinished run leaves the update for a manual merge. It acts as the repository's auto-merge GitHub
App, not the built-in Actions token: GitHub starts no workflows for events
that token causes, and a dependency merge must start `main`'s workflows like
any other. The App has read-and-write Contents, Pull requests and Workflows
permissions (Dependabot also updates workflow files) and is installed on this
repository only; its ID and private key are the Dependabot secrets
`AUTOMERGE_APP_ID` and `AUTOMERGE_APP_PRIVATE_KEY`, because a workflow
Dependabot triggers can read only Dependabot secrets. Without them the
workflow leaves each update for a manual merge.

The 2026-08-10 Pub baseline upgraded every release resolvable under the current
constraints: 74 packages (33 in the Firebase family and 41 in the remaining
Flutter/tooling family). `flutter pub outdated --json` then reported zero
upgradeable packages, zero advisory-affected packages, zero discontinued
packages, and 38 packages blocked by coordinated constraints or major-version
boundaries. Do not describe the `flutter pub get` summary as 38 independent
patches.

iOS remains on CocoaPods. A Consumer simulator experiment with Flutter 3.44.9
resolved and linked Firebase Apple SDK 12.18.0 through SwiftPM with the locked
Maps/Razorpay CocoaPods fallback, but failed permission-policy parity:
`geolocator_apple` 2.3.14 loses the Podfile's
`BYPASS_PERMISSION_LOCATION_ALWAYS=1` define and compiles Always-location code
back into the app. Both architectures reproduced the difference against newly
compiled CocoaPods objects. That Flutter version has no supported per-plugin
opt-out. Revisit when a supported package or fallback preserves this policy;
the upstream [permission-policy issue](https://github.com/Baseflow/flutter-geolocator/issues/1763)
and [proposed fix](https://github.com/Baseflow/flutter-geolocator/pull/1788)
describe the missing support. Before enabling SwiftPM, prove the compiled
permission selector is absent, Firebase has one verified binary distribution
owner, Maps/Razorpay versions and role/flavor settings are preserved, and
Consumer plus Host release builds pass. Keep existing explicit-module settings
until their removal has native proof.

`tool/app_targets.json#appleNativeDependencies` binds the checked-in
`firebase_core` and `cloud_firestore` Flutter versions to the Firebase Apple SDK
used by all four iOS/macOS Podfiles and lockfiles. The app-target structural
gate fails before native compilation when a compatible Pub update changes one
side without regenerating the CocoaPods graphs.

## Git Branch Hygiene

Treat PR branches as single-use. After a PR branch is merged into `main`, do
not keep committing to that same branch for the next slice of work. GitHub adds
a merge commit to `main`, and a reused branch can look locally ahead while still
missing the new `origin/main` merge commit. That produces repeat PR conflicts
and huge compare diffs.

Before staging or opening a PR:

1. Run `git fetch origin main`.
2. Check `git rev-list --left-right --count origin/main...HEAD`.
3. If the first number is not `0`, the current branch is behind `origin/main`;
   start a fresh `codex/<task>` branch from `origin/main` or rebase before new
   work.
4. If the branch already has a merged or conflicted PR, prefer a fresh branch
   from `origin/main` and cherry-pick only the still-needed commits.

Do not trust stale local `main` for this check. Use `origin/main` as the source
of truth, and close any superseded conflicted PR after the replacement branch is
published.

Push a new branch as soon as it is created; local-only branches and stashes are
not preservation. Before a rebase, reset, amend, or conflict-heavy merge, create
and push a dated `backup/` ref. Do not rewrite a branch with a shared upstream.
For reconciliation merges touching more than 50 paths, run
`node tool/git/audit_merge_drops.mjs` with the base, both sides, and merged result
and require explicit discard receipts. After a squash merge is verified on
`origin/main`, delete the single-use branch and prune tracking refs.

### Daily orphan-branch detection

GitHub's repository-level delete-after-merge setting is enabled, but it only
removes the exact PR head. `.github/workflows/branch-hygiene.yml` evaluates the
remaining gap every day. It fetches all refs, reads current PR state, and uses
`git:branch-hygiene` to report strong semantic proofs: the tip is an ancestor of
`main`, its exact tree exists in `main` history, its exact tip belongs to a
merged PR whose merge is in `main`, or every path changed by the branch has the
same final Git identity in `main`. Open-PR branches and unique-looking branches
never become cleanup candidates.

A branch gets seven days to acquire a PR or integration proof. After that, the
workflow updates one GitHub issue, uploads the complete audit as an expiring
artifact, and fails. The workflow has read-only repository contents permission;
candidate deletion remains a supervised operation. This is the deployment-loss
alarm: routine CI proves code on `main`, while branch hygiene proves that old
code is not silently living only on a forgotten ref.

```sh
node tool/git/branch_hygiene.mjs --base origin/main --remote origin --json
node tool/git/branch_hygiene.mjs --base origin/main --local --json
```

## GitHub Environments And Auth

Firebase deploy and data-validation workflows use GitHub OIDC rather than
long-lived service-account JSON secrets. Use GitHub Environments named `dev`,
`prod-hosting`, `prod-mobile`, `prod-mobile-release`, and `prod`. `prod-hosting` is
approval-free and limited to the automatic web Hosting workflows and the
main-only `Next Website Preview` and `Next Website Promotion` workflows. The preview builds a commit
of main (its `source_sha` input, or main's head) that is not older than live and
has its own successful CI and exact-source captures. It builds without cloud credentials,
and verifies the tested container archive before OIDC deployment to the fixed
preview service/channel. Its scale-to-zero runtime has a one-instance cap and
uses only the existing Firestore read-only web identity; it cannot publish the
live Hosting channel. The separate promotion workflow accepts only a successful
preview, releases that preview's own source, verifies the tested image and Hosting
bytes before OIDC, preserves the prior live version, tests an expiring production
channel and clones that exact Hosting version to live. It shares the marketing
Hosting lock; the legacy promoter checks actual live runtime ownership and
skips static mutation after Next takes over. See `docs/web_surface_architecture.md`
for the preview, production limits, rollback and acceptance contracts, and
[Website rollback to the static Vite build](#website-rollback-to-the-static-vite-build)
for the operator steps. `prod-mobile` is approval-free and `main`-only; it contains
only mobile signing, Maps, App Store Connect, and Play-publisher credentials, and
`Mobile Beta` checks the ref again before building. `prod-mobile-release` holds
the same store credentials for `Mobile Production` and requires a reviewer's
approval; see [Mobile releases](#mobile-releases). `Deploy backend` deploys
prod through `prod`. Nothing uses the retired `prod-backend` and
`backend-review` environments, the `prod-backend` OIDC provider or its
`1170579691:prod-backend` federation grant; the owner removes them by hand.
The deployment
identity's federation grant is restricted to the
`attribute.repository_environment` values `1170579691:prod` and
`1170579691:prod-hosting`. The older production
provider accepts only main jobs in `prod`, `prod-hosting`, or `prod-mobile` from
repository `1170579691`. Every provider and grant uses immutable IDs, so renaming
or transferring the repository or its owner cannot break deployment sign-in
(CAT-210).

Shared `prod` has no required reviewers. The owner removed them on 30 Oct 2026,
before launch, while all production data is synthetic: the approval only
delayed deploys. `Deploy backend` prod runs and `Website Release` promotions
now proceed automatically, as do manual dispatches that use `prod`. CI, the
merge queue, dev deploying first and the readiness preflight remain the
checks. To restore a human gate (for example at launch), add a required
reviewer to `prod` in the repository's environment settings; both workflows
then wait for approval again with no code change. `Mobile Production` keeps
its own reviewer on `prod-mobile-release`.

Functions pull requests complete Required CI after the selected automated
validation; CI no longer creates or requires the credential-free
`backend-review` job, and nothing uses that environment.

Dev and prod run independently, one deploy per environment at a time.

Reviewer-protected `prod` may still hold duplicate mobile secrets from the
GitHub iOS cutover. No mobile workflow reads them; the owner may delete them.

Each Firebase deployment environment must define these variables:

- `GCP_WORKLOAD_IDENTITY_PROVIDER`
- `GCP_SERVICE_ACCOUNT_EMAIL`

The corresponding Google Cloud service accounts are:

- `github-actions-deploy@catchdates-dev.iam.gserviceaccount.com`
- `github-actions-deploy@catch-dating-app-64e51.iam.gserviceaccount.com`

Do not add `FIREBASE_SERVICE_ACCOUNT_*` JSON secrets unless the OIDC setup is
intentionally retired.

### Dedicated form upload identity

`createOrganizerFormAssetIntent` runs as `catch-form-upload@` using Firebase's
project-relative service-account shorthand. Provision this account separately
in dev and prod before deploying the function. `getOrganizerFormResponseDetail` runs as the separate `catch-form-review@`
identity to sign private photo viewing links. Other functions keep the shared Compute
runtime identity, which cannot sign as itself and must never be allowed to. For
a private file link or upload form they ask `catch-form-review@` or
`catch-form-upload@` to sign, through
`functions/src/platform/privateFileLink.ts`. A test refuses any other way of
making one.

The dedicated account has `roles/datastore.user` to validate draft/version
records and transactionally record upload intents/rate limits; Firestore IAM
cannot scope this to individual collections. Existing callable authorization,
App Check, draft-token, question-type, size and MIME validation remain enforced.
Its Storage permission is only `roles/storage.objectCreator` on that environment's
default bucket: it cannot list, read, delete or overwrite existing objects.
The separate review identity gets `roles/storage.objectViewer` on that bucket
and `roles/datastore.user` for response ownership checks and rate-limit writes.
It can read/list objects but cannot create, overwrite or delete them; private
links are issued only after organizer-manager and asset ownership validation.
Each signed POST policy fixes the server-selected `organizerForms/` object key,
MIME type, size bound, metadata, and 15-minute expiry. The IAM create grant is
bucket-scoped, not folder-scoped: existing buckets use fine-grained ACLs, so this
repair does not enable uniform bucket access or change their existing policies.

Custom role `catchFormUploadSigner` contains only `iam.serviceAccounts.signBlob`
and is bound on each dedicated account to itself and to the shared Compute
runtime identity, and to nothing else. Signing can also produce tokens
as that same narrowly privileged account. The existing `github-actions-deploy`
identity gets `roles/iam.serviceAccountUser` on this account for deployment.
Custom role `catchFormUploadIamInspector` gives that deploy identity only
`iam.roles.get` and `iam.serviceAccounts.getIamPolicy` at project scope so the
readiness gate can verify the IAM setup. It grants metadata reads, not signing,
IAM mutation, secret access, or application-data access.
No keys or secrets are created, and no Editor/Owner/Token Creator grant is added.

The same prerequisite checks IAM Credentials API enablement and browser POST
CORS. Provisioning preserves unrelated CORS rules and adds only POST for
`https://catchdates.com` and `https://www.catchdates.com` in production, or the
selected project's `web.app` and `firebaseapp.com` origins in dev.
No wildcard or localhost origin is added. CORS permits the browser to read the
upload response; it does not replace the signed policy or make objects public.

```sh
node tool/firebase/form_upload_identity.mjs --env dev
node tool/firebase/form_upload_identity.mjs --env dev --apply
node tool/firebase/form_upload_identity.mjs --env dev --purpose review --apply
node tool/firebase/form_upload_identity.mjs --env prod
node tool/firebase/form_upload_identity.mjs --env prod --apply --allow-prod
node tool/firebase/form_upload_identity.mjs --env prod --purpose review --apply --allow-prod
```

Default mode reads metadata and prints exact missing grants. Apply mode adds
only those grants and verifies the result; unexpected extra roles or delegation
fail closed without removal. Provisioning requires explicit IAM authorization.
The existing environment-readiness gate checks this identity before deploying
any function that makes a private link or upload form
(including full Functions deployments), so a
missing account, signing grant, bucket access, database access, deployment
attachment permission, or unreadable policy blocks deployment. Provisioning
runs under an authorized operator; CI checks metadata and does not change IAM.

Rollback the function through the normal source delivery path before removing
its dedicated account grants. Removing the self-signing binding disables new
signed uploads; previously issued upload policies can remain valid until expiry.

### Read-only Marketing snapshot identity

Marketing production packaging reads two bounded organizer-listing JSON inputs
from production Firestore before the Vite build. That read is intentionally
separate from both the uncredentialed build job and the Hosting deploy identity.
Target state: the `prod-hosting` environment must define:

- `GCP_WEB_HOSTING_READONLY_WORKLOAD_IDENTITY_PROVIDER`
- `GCP_WEB_HOSTING_READONLY_SERVICE_ACCOUNT_EMAIL`

The production values are the existing provider
`projects/574779808785/locations/global/workloadIdentityPools/github-actions/providers/catch-dating-app`
and the dedicated service account
`github-actions-web-reader@catch-dating-app-64e51.iam.gserviceaccount.com`.
The service account's only project role must be `roles/datastore.viewer`; do not
grant it Hosting, Functions, Rules, Storage, Secret Manager, or Firestore write
authority. Its impersonation policy must be narrower than the shared provider:
only `principalSet://iam.googleapis.com/projects/574779808785/locations/global/workloadIdentityPools/github-actions/attribute.repository_environment/1170579691:prod-hosting`
(the immutable repository ID plus the `prod-hosting` environment) may use it.

Live state verified on 2026-08-08: the dedicated service account has only
`roles/datastore.viewer` and no user-managed keys. CAT-210 (2026-10-22) added
the ID-based `prod-hosting` binding above and retires the earlier name-based
subject after the organization transfer. Both GitHub
Environment variables are present with the expected provider and service
account values. The first main proof completed successfully in Marketing run
`31254427583`: the environment-scoped job authenticated, materialized the two
bounded Firestore listing inputs, removed its credentials, and handed only the
snapshot artifact to the uncredentialed build job.

Provision and reproduce that boundary with:

```sh
gcloud iam service-accounts create github-actions-web-reader \
  --project=catch-dating-app-64e51 \
  --display-name='GitHub Actions Web Hosting Read-Only Snapshot' \
  --description='Read-only Firestore materialization for prod-hosting web builds'

gcloud projects add-iam-policy-binding catch-dating-app-64e51 \
  --member='serviceAccount:github-actions-web-reader@catch-dating-app-64e51.iam.gserviceaccount.com' \
  --role='roles/datastore.viewer' \
  --condition=None

gcloud iam service-accounts add-iam-policy-binding \
  github-actions-web-reader@catch-dating-app-64e51.iam.gserviceaccount.com \
  --project=catch-dating-app-64e51 \
  --role='roles/iam.workloadIdentityUser' \
  --member='principalSet://iam.googleapis.com/projects/574779808785/locations/global/workloadIdentityPools/github-actions/attribute.repository_environment/1170579691:prod-hosting'

gh variable set GCP_WEB_HOSTING_READONLY_WORKLOAD_IDENTITY_PROVIDER \
  --env prod-hosting \
  --body 'projects/574779808785/locations/global/workloadIdentityPools/github-actions/providers/catch-dating-app'

gh variable set GCP_WEB_HOSTING_READONLY_SERVICE_ACCOUNT_EMAIL \
  --env prod-hosting \
  --body 'github-actions-web-reader@catch-dating-app-64e51.iam.gserviceaccount.com'
```

Before merging a workflow that requires this identity, verify the service
account's project roles, its exact impersonation principal, and both GitHub
environment variables. A repository-wide principal is not an acceptable
substitute for the environment-scoped attribute.

## Cloudflare edge

The website's domains keep their DNS on Cloudflare, with the apex and `www` records proxied. That puts the Cloudflare free plan in front of the site:

- Bot Fight Mode;
- Cloudflare's AI-crawler block;
- a managed challenge for scripted clients (curl, Python, headless Chrome and similar) on organizer, event and explore pages;
- one rate-limit rule: 40 requests per 10 seconds per IP on organizer, event and preview-card paths.

Verified search engines and link-preview fetchers pass. robots.txt stays ours (`website/app/robots.ts`), not Cloudflare's managed one.

`tool/cloudflare/edge_policy.json` is the desired state, and `tool/cloudflare/apply_edge_policy.mjs` applies it to every zone it covers: the brand domain (`web.domain` in `packages/brand/brand.json`) and each domain in `oldZones`, which redirect to the brand domain. Proxied names are written relative to the zone (`@`, `www`), so one list serves every zone. A run without `--apply` only reads and prints the plan, and `--apply` changes nothing while any zone has a blocker. Rules whose description lacks the `catch-edge: ` prefix are kept exactly as they are.

The policy's `declared` block records zone settings the owner sets in the dashboard rather than through this tool: today the "Add visitor location headers" managed transform (Rules → Settings → Managed Transforms), which the website's city guess reads. It must be on in every zone the policy covers. The tool checks their shape but never plans or writes them, so the token needs no extra permission. If the dashboard changes, update the block to match.

Token, created by the zone owner in the Cloudflare dashboard and stored as the `CLOUDFLARE_API_TOKEN` secret in Secret Manager (project `catch-dating-app-64e51`), which the script reads when the environment variable is unset:
- **Scope:** the zones the policy covers, and no others.
- **Permissions:** Zone Settings Edit, DNS Edit, Zone WAF Edit, Firewall Services Edit, Bot Management Edit, and Zone Read. Custom and rate-limit rules need Zone WAF; Firewall Services alone is refused.

```sh
node tool/cloudflare/apply_edge_policy.mjs           # plan every zone
node tool/cloudflare/apply_edge_policy.mjs --apply   # make it so
node tool/cloudflare/apply_edge_policy.mjs           # expect 0 changes in every zone
```

When the brand domain changes, add the old one to `oldZones`, add the new zone to the token's scope, and run the plan.

TLS goes to Full (strict) before any record is proxied. Firebase Hosting already holds a certificate for both names, and it renews through the HTTP challenge, which still reaches Firebase through the proxy.

After applying, verify:
1. `curl -sI https://<zone>` shows a `cf-ray` header for every zone, with a 200 on the brand domain.
2. A shared organizer link still previews in WhatsApp, Instagram, X and LinkedIn.
3. Google Search Console's URL inspection fetches an organizer page.
4. `curl -s -o /dev/null -w '%{http_code}' https://catchdates.com/organizers/` returns a challenge (403), while a browser loads the page.
5. Sign-in, checkout and the forms still work.

The production Firebase hosts (`catch-dating-app-64e51.web.app` and `.firebaseapp.com`) would otherwise bypass Cloudflare. The production website therefore answers them with a 301 to catchdates.com, except Firebase's `/__/` Auth handlers and `/api/`. Preview channels are not redirected.

**Rollback:** set the two records back to DNS-only in the dashboard (or `PATCH` `proxied: false`). The site then serves directly from Firebase Hosting again. The Bot Fight Mode and rule settings can stay; they only act on proxied traffic.

### Release and monitoring checks behind the edge

Bot Fight Mode answers GitHub-hosted runners with 403 on every catchdates.com path. Runners run on data-centre addresses, and on the free plan no WAF rule can let a request past Bot Fight Mode ([#1272](https://github.com/torana-labs/catch-dating-app/issues/1272)). Real visitors are not affected. So the automated checks don't read pages through the public domain. `website/scripts/next/liveOriginCheck.mjs` checks each leg of a visitor's path on its own:

- **Origin:** `https://catch-dating-app-64e51.web.app/api/public-catalog` must answer 200, uncached, with the expected `x-catch-release`. That host skips its canonical redirect only for `/api/` and `/__/`, so this reads what live Hosting serves without passing through Cloudflare.
- **Redirect:** every page on the Firebase host must still answer 301 to catchdates.com, so the host never becomes a way round Cloudflare.
- **Edge:** catchdates.com must answer through Cloudflare (`server: cloudflare` and a `cf-ray`). A 200 must carry the same release; a Cloudflare 403 counts as "edge up".

`Next Website Promotion` runs this check after cloning to live, with up to 18 attempts for the new release to reach the origin. It runs main's copy of the script, not the release's. The pages themselves are proven before that, on the `next-release` channel with the same Hosting version. `Website Production Observability` runs the same check every 15 minutes, accepting any release.

These checks don't prove that a visitor at catchdates.com sees correct page content. Cloudflare passes HTML through uncached (`cf-cache-status: DYNAMIC`), so the origin and the edge serve the same pages, but nothing automated checks that end to end. To check it by hand, from a machine Cloudflare lets through, run `node website/scripts/probeProduction.mjs --json`.

**The Meta Pixel.** Neither check above sees whether ad tags fire. The Pixel has two of its own checks ([#2980](https://github.com/torana-labs/catch-dating-app/issues/2980)):

- **Meta's side:** `Website Production Observability` also runs `website/scripts/next/metaTrafficAlert.mjs`, as its own step after the live check. Through `metaTrafficCheck.mjs`, it requests the configuration `fbevents.js` gets for the site's pixel on each brand host. While Meta marks the pixel prohibited on a host, it keeps one open issue titled *Meta Pixel blocked on a brand host*. The issue is opened once through `openIssueOnce` (`tool/lib/github_issues.mjs`), and later runs neither comment nor open another; a change in which hosts are blocked rewrites its body. The issue names the cause: `Meta traffic permissions block <host>: add it in Events Manager → dataset → Settings → Traffic permissions`. When Meta allows every host, the next run closes it with one comment. A run where Meta's configuration does not load only warns. The step fails only if the issue cannot be read or written, so a Meta setting pages nobody per run. It never runs in promotion, so it never blocks or rolls back a release. When the dataset's traffic permissions leave a host out, `fbevents.js` drops every event in the browser, even though consent, the tag and the PageView call all look right. The check sends no event and runs no browser.
- **The site's side:** `Next Website Preview` runs `website/scripts/next/containerTagCheck.mjs` against the built container, after the container smoke. Chromium asks for the brand origin, the container answers, and on `/` and `/host/` the check asserts two things: nothing loads before a choice, and *Allow analytics and marketing* loads `fbevents.js` and sends a PageView with an event id for the site's pixel. `fbevents.js` is a stand-in that turns the page's `init` and `trackSingle` calls into the `facebook.com/tr` request, and every outside request is refused, so no event leaves the runner. It runs main's copy of the check, with the brand, pixel and banner label read from the release source. The job installs the Playwright version pinned in `package-lock.json` for it.

**Long-term fix: Cloudflare Pro.** Pro's Super Bot Fight Mode, unlike the free Bot Fight Mode, can be skipped by a WAF custom rule. A rule that skips it for requests carrying a secret probe header, with the secret held in GitHub, would let promotion and monitoring check the real public pages again while the bot protection stays on for everyone else.

## Custom form domain onboarding

The trusted operator command is `node tool/firebase/form_domain_operator.mjs`.
It defaults to status and read-only plans. Form domains are `customDomains`
records with `target.kind: "form"` on the `firebaseHosting` provider, the same
registry as organiser page domains (#1110), so the same Public Suffix List,
blocklist and one-domain-per-organiser rules apply. A future client supplies a dedicated
subdomain and controls its DNS; no client domain is required to ship this tooling.
Source/CI acceptance does not establish a deployed website, provider readiness or
successful browser submission for a particular client.

Before onboarding, deploy the reviewed Functions and marketing website through
the normal release process. The selected environment must have exactly one
`.firebaserc` marketing Hosting target and matching Firebase web configuration.
There is no fallback to the production site when dev is unmapped.
Set the non-secret GitHub environment variable `FORM_DOMAIN_CNAME_TARGET` to
that site's `<site-id>.web.app` in every environment that promotes its backend
(`prod` for production). The promotion provenance and deploy
copy both receive this value; blank keeps manager-callable reservations disabled.
This command does not change GitHub variables or deploy anything.

Use operator Application Default Credentials with the selected project's
Firestore access, project/Hosting metadata and domain provisioning permissions,
Identity Platform configuration, App Check configuration read, Enterprise key
read/update, and upload-bucket CORS read/update permissions. Do not use a browser
session or place credentials in arguments. Build the Functions modules from the
reviewed checkout before running the CLI:

```sh
bash tool/git/bootstrap_worktree.sh --target functions
npm --prefix functions run build
node tool/firebase/form_domain_operator.mjs \
  --env prod --hostname forms.client.example
```

`forms.client.example` is a placeholder, not an activation target. Use the
client's exact lowercase ASCII subdomain. The command rejects reserved Catch and
provider domains. It verifies the configured live project number and marketing
site; inspect the deployed website release and its public Enterprise site key
separately. The key must match that web app's App Check binding. Never substitute
a debug token for `--site-key`.

Run each action as a read-only plan first. Every mutation needs `--apply`, and
production also needs `--allow-prod`. All actions except status require exact
`--organizer-id`, `--form-id`, and `--requested-by-manager` UID. This UID is the
current manager on whose behalf the operator acts; it does not authenticate the
operator. ADC authenticates the operator independently. Keep one operator and
console writer at a time for shared Auth/Enterprise configuration; those APIs
provide no compare-and-swap protection. Bucket CORS updates use metageneration.

1. `--action reserve` requires an owned, published form and a host the
   blocklist does not refuse; the plan prints the screening verdict, and a
   held host cannot activate until its review is approved. On apply, record the
   returned generation, TXT challenge and expected CNAME. Configure those DNS
   records through the client's DNS owner. Preserve the TXT proof after activation.
2. `--action verify --generation <generation>` reads public DNS itself. The
   pending reservation expires after 7 days; expired or removed reservations
   need a new reservation/challenge, never reuse an old generation.
3. `--action provision --generation <generation>` creates only the exact missing
   Hosting custom domain and, on apply, moves the record to `provisioning`
   with that exact Hosting resource. Existing domains are never repointed or
   deleted. Follow
   Hosting's `requiredDnsUpdates` from status, then rerun status until ownership,
   Hosting and the unexpired certificate are active. Operation completion alone
   does not prove TLS readiness. Catch's TXT and exact CNAME must also remain valid.
4. `--action prepare-origins --generation <generation> --site-key <public-key>`
   adds only this hostname to Auth and the bound Enterprise key, and its HTTPS
   origin to upload CORS. It preserves unrelated entries and refuses allow-all
   Enterprise keys. Capacity exhaustion requires a separate key/site decision.
5. `--action activate --generation <generation> --site-key <public-key>` rereads
   Hosting, DNS and origin configuration. One Firestore transaction checks the
   unchanged reservation, current manager and published form before enabling
   routing. A read-only plan does not claim activation.
6. Complete browser acceptance on the actual hostname: TLS, correct published
   tenant/form, anonymous Auth/App Check, file upload if configured, successful
   submission and expected confirmation. Check that an unrelated hostname and a
   revoked binding cannot resolve this tenant. This is a separate live check;
   local transport fixtures cannot establish it.

On a timeout or unknown provider response, read status before retrying; a failed
command may have changed one provider field. The adapters re-read and converge
on exact existing entries rather than clearing shared configuration. Never infer
success from a previous plan or a Hosting operation handle.

Rollback uses `--action revoke --generation <generation>` (a `removed`
transition in the registry) first, then
`--action remove-origins --generation <generation> --site-key <public-key>`.
Both retain the exact organizer/form and manager arguments and apply guards.
Revocation immediately disables registry routing even if the form is unpublished.
The CLI first verifies live project/Hosting metadata. If that API is unavailable,
stop and retry once it is back: the manager callable that could also revoke a
domain (`manageOrganizerFormDomain`) was retired on 16 Nov 2026. Do not bypass
authentication/App Check or claim a failed CLI command revoked routing.
Origin removal preserves unrelated entries and reports inherited parent-domain,
wildcard CORS and other same-host origins that can retain provider trust. Do not
claim all provider trust is removed when `providerTrustRemoved` is false. Hosting
resource deletion and client DNS removal are separate explicit operator actions;
this command never deletes the Hosting domain. Reassignment requires a fresh
reservation and DNS proof after coordinating remaining provider/DNS ownership.

### Folding the retired `organizerFormDomains` registry

Before the Functions release that ships the shared registry reaches an
environment, count the legacy collection there. The dry run is read-only and
prints the legacy count and each document's planned `customDomains` record:

```sh
bash tool/git/bootstrap_worktree.sh --target functions
npm --prefix functions run build
node tool/data/migrate_form_domains_to_custom_domains.mjs --env dev
node tool/data/migrate_form_domains_to_custom_domains.mjs --env prod
```

A legacy count of 0 needs nothing more. Otherwise resolve every `blocked` row
(a host the Public Suffix List policy refuses, an unready active record, or a
different `customDomains` record already on the host), then run `--apply` to
copy and, after checking the copies, `--apply --retire-legacy` to delete the
exactly copied legacy documents. Production writes also need `--allow-prod`.
Re-running either step is safe: copied records are recognised and never
overwritten. Record the per-environment counts in the release PR.

## Public Provider IDs and Server-Side Search Secrets

`ALGOLIA_APPLICATION_ID` and `RAZORPAY_PUBLIC_KEY_ID` identify the provider
account; they are plain Firebase `defineString` parameters. Store them as
GitHub environment variables for `dev` and `prod`. `Deploy backend` writes
validated values into the disposable Functions `.env.<project-id>` before
Firebase discovers its parameters. Missing or invalid IDs fail deployment.

The deploy materializer also writes `EVENT_ASSISTANCE_RCS_ENABLED`,
`EVENT_ASSISTANCE_RCS_WEBHOOK_ENABLED`, and
`EVENT_ASSISTANCE_SMS_REPORTS_ENABLED` from the selected GitHub environment's
variables, defaulting each to `false`. Source `default: false` declarations do
not satisfy non-interactive Firebase parameter discovery. These values neither
activate dormant exports nor establish messaging consent, sender authority, or
provider readiness. Enabling a channel remains a separate reviewed operation.

`firebase:params-coverage` parses every authored non-secret Functions parameter
and rejects declarations missing from the materializer. Functions CI runs this
check and its regression tests. Promotion additionally checks the exact approved
source against the generated deploy-copy dotenv file before the first ordered
mutation, including when draining historical immutable packages. SecretParams
remain in Secret Manager. Missing parameter or secret errors stop immediately;
only other Function batch failures retain the bounded retry policy.

The parameter names deliberately differ from the older `ALGOLIA_APP_ID` and
`RAZORPAY_KEY_ID` SecretParams, allowing historical immutable packages to run
without an environment-variable/secret-name collision. Keep those legacy
Secret Manager versions until the historical queue and replacement runtime
verification are complete; switching source declarations alone does not retire
live secret versions or their charges.

For an explicit local deployment, provide the same environment's public IDs
to `tool/firebase/prepare_functions_params_for_deploy.mjs --functions-dir
functions --project <project-id>`, then use the environment wrapper. Its output
file is ignored and permission-restricted. Never put a search, write, payment,
or webhook credential in this file.

Explore search keeps `ALGOLIA_SEARCH_API_KEY` and `ALGOLIA_WRITE_API_KEY` in
Firebase Secret Manager. Use one Algolia application per Firebase environment
so data, analytics, write keys, and emergency rotations stay isolated:

| Firebase project | Algolia app |
|---|---|
| `catchdates-dev` | `Catch Dev` |
| `catch-dating-app-64e51` | `Catch Prod` |

Use a search-only key for runtime search and a write-capable key for index
triggers and backfills. Rotate one environment at a time, selecting that
project's matching keys. Do not loop over all projects with one account's key
material:

```sh
search_project=catchdates-dev
printf "Algolia search-only API key: "
stty -echo
IFS= read -r ALGOLIA_SEARCH_API_KEY
stty echo
printf "\nAlgolia write API key: "
stty -echo
IFS= read -r ALGOLIA_WRITE_API_KEY
stty echo
printf "\n"
printf "%s" "$ALGOLIA_SEARCH_API_KEY" |
  firebase functions:secrets:set ALGOLIA_SEARCH_API_KEY \
    --project "$search_project" --data-file -
printf "%s" "$ALGOLIA_WRITE_API_KEY" |
  firebase functions:secrets:set ALGOLIA_WRITE_API_KEY \
    --project "$search_project" --data-file -
unset ALGOLIA_SEARCH_API_KEY ALGOLIA_WRITE_API_KEY
firebase functions:secrets:get ALGOLIA_SEARCH_API_KEY --project "$search_project"
firebase functions:secrets:get ALGOLIA_WRITE_API_KEY --project "$search_project"
```

Index names default to `organizers` and `events`. Only override them with
`ALGOLIA_ORGANIZERS_INDEX` or `ALGOLIA_EVENTS_INDEX` if an environment needs
different index names. `ALGOLIA_ORGANIZERS_INDEX` is a temporary compatibility
fallback and must not be used in new environment configuration. These are not
secrets.

Backfill after first setup or after changing searchable data shape:

```sh
ALGOLIA_APP_ID="<env app id>" \
ALGOLIA_WRITE_API_KEY="<env write key>" \
node tool/data/backfill_algolia_explore_search.mjs \
  --env prod \
  --apply \
  --allow-prod
```

For dev, change `--env` and omit `--allow-prod`.

Algolia index settings must allow the function filters:

- Organizers index: make `location` filterable/facetable.
- Events index: make `discoveryCityName` filterable/facetable and store
  `startTimeEpoch` as a numeric attribute.

## Cross Paths Suggestion Signing And Expiry

The server-owned `getCrossPathsSuggestions` callable binds one environment-
specific Firebase Secret Manager value:

- `CROSS_PATHS_SUGGESTION_SIGNING_KEY`

Use at least 32 random bytes, encoded as a secret string, and use different
material in dev and prod. Rotating it intentionally invalidates every
outstanding ten-minute suggestion token. Never place the value in Remote
Config, a client build, repository files, or CI logs. Verify secret metadata
without printing the value before deploying the callable. The source-intended
runtime service account must hold `roles/secretmanager.secretAccessor` on the
individual secret. Readiness verifies the selected numeric version and that
explicit secret-level grant before deployment, then compares the observed runtime
identity/binding. It does not assume the default compute identity or prove
absence of inherited access.

Configure a Firestore TTL policy on
`crossPathsSuggestionExposures.expiresAt` in every environment. The callable
writes a 30-day expiry, but the field does not delete
documents by itself until that environment policy exists. Account deletion
independently deletes exposure receipts involving the member.

### Mumbai selected-event pilot

Cross Paths is a shipped client capability. Its temporary Remote Config
rollout switches were retired after the production QA activation on
2026-08-10 so an environment fetch failure or forgotten template cannot hide
the feature. Every real event must have Admin-owned
`crossPathsDiscoveryEnabled: true`, and the backend accepts
that switch only for an active event at least six hours away in canonical
market `in-mh-mumbai`. At most three upcoming events may be selected. Pair
inventory additionally requires an organizer-authored admission policy and
server-owned capacity validation.

Use this rollout order:

1. Keep the published privacy policy and per-event consent copy aligned with
   the exact product behavior; obtain independent legal review before selecting
   the first real-member event.
2. Select 2–3 eligible upcoming Mumbai events in Admin with an audit note.
3. Onboard 20–50 real members through the normal user-controlled global and
   per-event consent actions; never seed or backfill affirmative consent.
4. Curate the Mumbai showcase queue through the score-free human checklist.
5. Prove eligible-supply, exposure, invitation-abuse, cancellation, safety,
   and support monitoring.
6. Monitor the live client surfaces and enable real discovery only by
   selecting an eligible event after consent/supply evidence is sufficient.
7. Enable pair inventory per event only when that organizer deliberately
   reserves capacity and the event remains eligible.

Rollback is additive and fail-closed: disable selected event switches if
necessary. Turning off an event switch
invalidates pending invitations but preserves an explicitly accepted plan.
Consent controls remain available so members and support can revoke or inspect
consent; never use rollback to rewrite consent history.

Production QA was activated on 2026-08-10 with one hidden, synthetic Mumbai
event, one fictional test-phone viewer, two synthetic opted-in showcase
profiles, and exact read-back of all eleven fixture documents. No real event
or real member was opted in or exposed. The client surfaces are live; real
discovery remains empty until Admin selects an eligible real Mumbai event and
real members make both consent choices themselves.

## Event Venue Session Signing And Expiry

The live Host check-in QR binds one environment-specific Firebase Secret
Manager value:

- `EVENT_VENUE_SESSION_SIGNING_KEY`

Use at least 32 random bytes and different material in dev and prod.
Rotation intentionally invalidates every outstanding live QR. Never expose the
value to Remote Config, clients, repository files, or CI logs. The Functions
runtime service account needs `roles/secretmanager.secretAccessor` on this
individual secret.

The reviewed defaults are a 90-second lifetime and refresh after 60 seconds.
Deployments may set `EVENT_VENUE_SESSION_TTL_SECONDS` from 30 through 300 and
`EVENT_VENUE_SESSION_REFRESH_SECONDS` from 10 through 240; refresh must remain
strictly less than lifetime or both values fall back to the reviewed defaults.
Firestore TTL must be enabled on `expiresAt` for `eventVenueSessions` and
`eventVenueSessionRedemptions`.

## Required Secrets

Build workflows need environment-specific Google Maps SDK secrets. Do not rely
on a generic fallback secret, because that can silently mix project keys across
flavors:

- `GOOGLE_MAPS_ANDROID_API_KEY_DEV`
- `GOOGLE_MAPS_ANDROID_API_KEY_PROD`
- `GOOGLE_MAPS_IOS_API_KEY_DEV`
- `GOOGLE_MAPS_IOS_API_KEY_PROD`

`Mobile Beta` needs these `prod-mobile` environment secrets for iOS (`Mobile
Production` needs only the three App Store Connect secrets):

- `APP_STORE_CONNECT_API_KEY_ID`
- `APP_STORE_CONNECT_API_ISSUER_ID`
- `APP_STORE_CONNECT_API_KEY_BASE64`
- `IOS_CI_DEVELOPMENT_CERTIFICATE_P12_BASE64`
- `IOS_CI_DEVELOPMENT_CERTIFICATE_PASSWORD`
- `GOOGLE_MAPS_IOS_API_KEY_PROD`

`APP_STORE_CONNECT_API_KEY_BASE64` is the base64-encoded contents of the
downloaded `AuthKey_<key-id>.p8` file. Keep the raw `.p8` out of git; it is
ignored by `.gitignore` and should live only in secure local storage and GitHub
Actions secrets.

The reusable iOS archive identity is a dedicated Apple Development certificate,
not a personal signing identity. Store its encrypted PKCS#12 payload and
password in the two `IOS_CI_DEVELOPMENT_CERTIFICATE_*` secrets. No workflow
reads the older `IOS_CI_DEVELOPMENT_CERTIFICATE_ID`, `_SHA256` and `_EXPIRES_AT`
variables any more.

The iOS beta lane imports that identity into fastlane's temporary CI keychain
(`setup_ci` and `import_certificate`) and deletes the decoded PKCS#12 and the
materialized App Store Connect key when the lane ends. Keep Xcode archive
signing automatic and keep `-allowProvisioningUpdates`; the persistent private
key prevents a clean runner from asking Apple to create another development
certificate, while Xcode can still create or repair role-specific profiles.
fastlane does not check the certificate's expiry, so track it in the Apple
Developer portal.

Rotate the CI identity before it expires by creating one replacement
certificate/private-key pair, importing the replacement PKCS#12 locally to
prove it is a usable code-signing identity, updating both secrets, and running
`Mobile Beta` for iOS for both apps. Re-query Apple certificates and
profile relationships after the run. Revoke the old CI certificate only after
both roles process successfully with the replacement and no new certificate id
appears. Never auto-revoke the active CI certificate at job teardown.

The `Mobile Beta` Android job requires these `prod-mobile` environment secrets:

- `ANDROID_UPLOAD_KEYSTORE_BASE64`
- `ANDROID_UPLOAD_STORE_PASSWORD`
- `ANDROID_UPLOAD_KEY_ALIAS`
- `ANDROID_UPLOAD_KEY_PASSWORD`
- `GOOGLE_MAPS_ANDROID_API_KEY_PROD`

Play publishing in `Mobile Beta` and `Mobile Production` uses the existing
GitHub OIDC provider plus the environment variables
`GCP_WORKLOAD_IDENTITY_PROVIDER` and `GOOGLE_PLAY_SERVICE_ACCOUNT_EMAIL`;
`google-github-actions/auth` writes the short-lived credentials file fastlane
`supply` reads. Play App Signing enrollment remains an owner-controlled Play
Console prerequisite because the Publisher API cannot prove it before the first
bundle exists. Do not add a long-lived Google Play JSON key.

As of 2026-07-11, `androidpublisher.googleapis.com` is enabled and
`github-actions-play-publisher@catch-dating-app-64e51.iam.gserviceaccount.com`
exists with zero project roles. Its only IAM binding is
`roles/iam.workloadIdentityUser` for
`principalSet://iam.googleapis.com/projects/574779808785/locations/global/workloadIdentityPools/github-actions/attribute.repository_environment/1170579691:prod-mobile`
(CAT-210 replaced the earlier name-based subject). On 2026-10-29 a second
member was added for the `prod-mobile-release` environment that
`Mobile Production` uses; see [Mobile releases](#mobile-releases). Play Console must
still invite that identity separately, scoped to the two app records and only
read-app plus testing-track release permissions.

Testers for each app belong on its Play `internal` track. The retired `qa`
closed-testing track is no longer used.

## Deploy Backend

`Deploy backend` (`.github/workflows/backend-deploy.yml`) is the one path from
`main` to each environment's Firebase backend: Firestore indexes, Functions,
Firestore rules and Storage rules. Hosting and app releases stay separate.

How a run works:

- Each environment records what it last received as successful GitHub
  deployments, under two tasks. Both payloads hold each codebase's content
  hash.
  - `deploy:backend-functions` is written as soon as the Functions are
    deployed and pass the parity check, before the rules.
  - `deploy:backend` is written at the end, once the rules are deployed and
    verified too. It means the environment has everything in that commit.

  To see the newest of either, run
  `gh api 'repos/torana-labs/catch-dating-app/deployments?environment=prod&task=deploy:backend&per_page=1' -q '.[0].sha'`
  (or `task=deploy:backend-functions`). A failed step leaves every later
  record unchanged. A run whose rules fail after its Functions deployed
  still moves the Functions record, so the next run has no Functions left to
  redeploy and retries the rules. GitHub marks a record `inactive` seconds
  after its `success` status, so a record counts as delivered when any of its
  statuses is `success`. Which record each consumer reads:
  - **Daily pick** (`Deploy backend`, `pick` job): prod's `deploy:backend`.
    It skips when prod already has the newest green commit, so a run whose
    rules failed is retried the next day.
  - **Older-commit guard** (`Skip a commit older than the deployed one`):
    both records. A run whose commit doesn't contain the newest delivered
    record of either task deploys nothing, so a re-run of an older commit
    never replaces a newer one.
  - **Functions change report** (`Report what this deploy changes`, and the
    per-Function planner that replaces it): `deploy:backend-functions`, or
    `deploy:backend` when the environment has no Functions record yet.
- A run deploys its own exact commit. The job builds Functions, materializes
  non-secret parameters from the environment's GitHub variables, and packages
  Functions as Firebase codebases with
  `functions/scripts/build-deploy-codebases.cjs`. It splits the exports of
  `functions/src/index.ts` by top-level source folder into the codebases listed
  in `functions/deploy-codebases.json`. Each codebase holds:
  - the setup statements of `index.ts` (global options, Admin SDK start-up);
  - an entry whose exports each load their module on first read, so a cold
    instance loads only the Function Cloud Run calls;
  - only the compiled files its Functions load, traced by esbuild, plus the
    Operations runtime when one of them reads files beside itself;
  - `package.json` and `package-lock.json` cut down to the packages that code
    imports and their dependencies;
  - only the `.env` lines whose keys that code names.

  Every exported folder must belong to exactly one codebase; the script fails
  on a new or stale folder, or on code that reads `process.env[...]` by a
  computed name. Dormant Functions are left out.
- The Firebase CLI hashes each codebase's files, its parameters and each
  Function's secret versions, stores the hash on the Function, and skips every
  Function whose hash matches. So a change redeploys only the codebases whose
  files changed. A change to shared code redeploys every codebase that loads
  it. A dependency bump redeploys the codebases that import the package. A
  changed variable redeploys the codebases that read it. The CLI runs up to 40
  updates at once and retries Google's rate limits itself.
- **Each Function deploys only when its own inputs changed.** A codebase holds
  about 80 Functions, so one shared module change used to redeploy almost all
  of them. On 15 Nov 2026 one store link in the generated brand module updated
  785 of 824 Functions.
  - The packaging script also hashes each Function on its own: the setup, its
    export, the compiled files its module loads (and the Operations workflow
    files those read), the packages they import, the `.env` lines they read
    and the shared Functions config.
  - `Read the declared secrets' newest versions` reads, for each secret a
    Function declares with `defineSecret`, `versions/latest` (metadata only,
    the same read the CLI makes). So rotating a secret still redeploys exactly
    the Functions that declare it.
  - `Plan the Functions to deploy` (`tool/firebase/plan_function_deploy.mjs`)
    compares those hashes with the delivered Functions record and deploys
    `functions:<codebase>:<name>` for each Function that changed or is new.
    The run summary lists every Function it deploys and why. On the
    15 Nov delta it plans 399 Functions instead of 785.
  - When nothing changed, the Functions deploy step is skipped; parity and
    both records still run.
  - It falls back to plain `--only functions` (the CLI's codebase skip) when
    it cannot prove a Function unchanged: no delivered record, a record from
    before per-Function hashes (payload version 1), another Firebase CLI or
    Node version, a Function that moved codebase, a secret whose newest
    version could not be read, or a recorded Function that is gone from the
    code but not in `functions/retired-functions.json`. That last fallback
    keeps the CLI's stop on a Function missing from source, which an
    exact-name deploy would never reach, so a removed Function cannot
    silently stay live. An unread secret is named in a warning and in
    the summary, so a missing permission cannot quietly make every run full.
    A Function whose module loads a computed path that is not an Operations
    workflow follows its codebase's hash.
  - `full` still redeploys every codebase. Named Functions are unchanged.
- Order: readiness check, Firestore indexes (then wait until `READY`),
  Functions, callable-invoker sync and the parity check
  (`tool/deploy_firebase_targets.sh --functions-postconditions-only`),
  Firestore and Storage rules, then the rules drift check. Indexes and rules
  deploy every run; the CLI leaves them unchanged when they match.
- If the Functions deploy fails, the job tries up to three times, 60 seconds
  apart. When the CLI lists the Functions that failed (an update, or setting
  the invoker), the next attempt deploys exactly those, by name. The CLI never
  skips a Function named in `--only`, so a failed invoker is set again. On
  16 Nov 2026 Cloud Run read-quota 429s failed three invoker sets that the CLI
  itself does not retry. The retry narrows only when every Function named in
  the CLI's final error is on its list; any other failure keeps it broad,
  because the parity check confirms only that each Function exists, not
  which code it runs. Without such a list, a planned or named run repeats
  its targets, and a fallback run deploys plain `functions`, whose unchanged
  codebases are skipped. After the third attempt the run fails and names what
  still fails.
- The run summary gives each Functions attempt's cost: HTTP 429 responses,
  updates, creates, exit code and seconds.
- Functions deploy in one CLI call. The Firebase CLI's own concurrency is fixed
  at 40, and it waits out the Cloud Run read-quota 429s that a full-size deploy
  draws. Splitting the deploy into sequential groups was measured on dev on
  16 Nov 2026 (full deploy, 832 Functions, same commit) and rejected:

  | Pacing | CLI calls | 429s | Deploy Functions | Codebase builds |
  |---|---:|---:|---:|---:|
  | One call | 1 | 223 | 19 min | 12 |
  | Groups of 80 | 11 | 25 | 30 min | 22 |
  | Groups of 40 | 21 | 1 | 37 min | 32 |

  Each call uploads and builds every codebase it touches again. The only 429
  that failed a deploy was the invoker IAM read, which the CLI does not retry;
  the exact-name retry above covers it.
- The indexes and rules deploys (including the CLI's rules compile check,
  firebaserules `:test`) retry a temporary Google API error up to three times,
  30 then 60 seconds apart, with a warning per retry
  (`tool/firebase/retry_transient.mjs`). Temporary means HTTP 429, 500, 502,
  503 or 504, or a dropped connection. Any other 4xx, a rules compilation
  error, a refused Function deletion and a readiness failure are never retried.
  Both deploys are idempotent, so a retry after a part-way failure applies the
  same result. On 14 Nov 2026 one 503 from `:test` failed prod run
  43617790051 after its Functions had deployed, so it never recorded the commit.
- Firebase predeploy test hooks are skipped because required CI already ran
  them on that commit.
- Functions CI publishes the build its tests ran: after "Functions tests"
  passes on main or main's merge queue (a push, merge_group, schedule or
  dispatch run, never a pull request or another branch), it uploads
  `functions/lib` with `build.json` and a per-file `lib-digest.json` as
  `functions-build-<hash>`, kept 14 days (about 7 MB). The hash covers what
  `tsc` reads: `functions/src` (generated contracts included), the package
  files, the tsconfigs and the Node and TypeScript versions
  (`tool/firebase/functions_build_hash.mjs`), so any commit with the same
  inputs finds it.
- The deploy ships that build instead of compiling: after `npm ci` and
  `prebuild` it computes the same hash, takes the newest matching artifact from
  a successful CI run of main or main's merge queue in this repository (never a
  pull request or a dispatch on another branch), verifies every `lib` file
  against the digest, and installs it. The run summary names the CI run and
  commit. Anything else (no build, expired, untrusted run, a file that does not
  match) prints a warning and compiles as before, so the build can never fail a
  deploy (`tool/firebase/select_functions_build.mjs`).
- Before any change, the run summary lists the codebases whose hash changed
  against the recorded hashes, with the number of Functions in each (what the
  CLI rebuilds when the plan falls back), then the per-Function plan. Nothing
  is refused for size.
- Both deploy records hold the plan's payload (version 2): each codebase's
  hash, each Function's hash with its secret versions, and the Firebase CLI
  and Node versions. A temporary GitHub API error while writing a record
  retries up to three times.

What a deploy costs (measured 13 Nov 2026):

- Google builds once per changed codebase: the first Function of a codebase
  runs a Cloud Build and the rest reuse its image. The full redeploy of 7 Nov
  2026 (about 800 Functions per environment) ran 18 builds in prod and 22 in
  dev. Before 2 Nov 2026 every Function had its own build, which is what made
  October's frequent deploys expensive.
- Updating a Function (a new Cloud Run revision) costs nothing. A build is
  about a build-minute. So a deploy costs at most one build per codebase in
  `functions/deploy-codebases.json`, about a dozen, whatever it updates.
- More, smaller codebases would update fewer Functions per change but run more
  builds. Replaying 30 Oct–12 Nov 2026 against the current packaging, a daily
  deploy ran a median of 11 builds; 80 grouped codebases would have run 36, and
  one codebase per Function module 95. Keep the codebase count low.

When it runs:

- **Daily, dev then prod:** at 02:43 IST (21:13 UTC; GitHub can start a
  scheduled run hours late) the workflow deploys the newest `main`
  commit whose CI run succeeded (not `main`'s head, which may still be under
  test) to dev, then to prod once dev succeeds. It skips when prod already has
  that commit. It also skips until prod's last delivered deploy recorded
  codebase hashes: records written before 14 Nov 2026 have none, so the first
  deploy after that must be a manual `full` run, dev then prod.
- **A merge deploys nothing by itself.** It ships in the next daily run, or
  sooner by a manual run.
- **One deploy per environment at a time.** Newer runs wait, and GitHub keeps
  only the newest waiting run. Skipping intermediate commits loses nothing,
  because the CLI compares against what is live.
- **Manual runs:** use Actions → Deploy backend → Run workflow for `prod` or
  `dev`. A manual run deploys only the environment it names, from the
  commit it starts on; run dev first, then prod. Tick `full` to redeploy every
  Function even when unchanged, for example after a manual deploy you are
  unsure about or when the record has no codebase hashes. It names every
  codebase, which turns off the CLI's skip.
- **Configuration changes:** a changed GitHub variable reaches the codebases
  that read it on the next run. To apply it now without deploying the rest of
  the commit, run the workflow with `functions` set to the comma-separated
  Functions that read the parameter (`grep` its `define*` name and the exports
  that import it). Only those deploy, each from the run's commit, with the
  environment's current variables. Indexes and rules are skipped and the
  record does not move, so the next normal run still deploys everything changed
  since the recorded commit.

Secrets:

- Rotating a secret a Function declares with `defineSecret` takes effect at the
  next deploy: the CLI reads the newest version and rebuilds only the Functions
  that declare it.
- Secrets a Function reads itself at runtime, such as the Razorpay partner
  config, need no deploy.

When the CLI refuses:

- **A Function removed from source.** The deploy stops and lists it, because a
  broad deploy never deletes. In the pull request that removes a Function, add
  its name to `functions/retired-functions.json`. Every deploy run, in every
  environment, then deletes exactly the listed names that are live there, before
  it deploys Functions, and no one deletes by hand. A listed name this commit
  still deploys stops the run before any deletion. Names can stay in the list:
  one already gone is skipped.
- **A Function that newly retries on failure.** Firebase deploys it only with
  `--force`, and refuses a broad deploy before changing anything, listing
  those Functions. The run then deploys exactly them with `--force` and
  retries the rest, so no one has to act. A broad selector never takes
  `--force`, because that would also delete Functions missing from source.
- **A new Functions folder.** Packaging fails until the folder is added to a
  codebase in `functions/deploy-codebases.json`. Keep codebases grouped by
  shared code: a codebase redeploys whenever any file it loads changes.

A manual `./tool/deploy_firebase_targets.sh` deploy leaves the record
unchanged. Recovery is fix-forward: merge the fix or re-run the workflow.
Rollback follows the target-specific steps in this document; the job never
reverses remote state.

Index deploys never receive `--force`, so live composite indexes that are not in
`firestore.indexes.json` are never deleted. Prod keeps 28 such earlier indexes.
Out-of-band drift is repaired with a manual `full` run, not assumed fixed by an
incremental one.

Functions drift check: per-Function deploys skip a Function until its own
hash changes, so they trust the delivered `deploy:backend-functions` record.
Every Monday at 05:11 IST the `Functions drift` workflow
(`tool/ci/functions_drift_report.mjs`) compares dev's live Functions with
dev's newest delivered record. It is report-only and read-only: it lists
Function metadata with dev's existing workload identity, creates no
deployment and changes nothing on dev. Drift is a recorded Function missing
on dev, or one updated more than 10 minutes after the record (a named
Functions run or a manual deploy). Live Functions the record does not list
are not drift. It keeps one issue, "Dev Functions drift from the deploy
record": opened on the first drift, commented on while drift remains, and
closed when dev matches again. A record from before per-Function hashes
reports nothing. To resync, run Deploy backend for dev with `full`. Run it
on demand from Actions → Functions drift → Run workflow.

`Deploy backend` replaced several older paths, which were deleted on
2026-10-24 after its first successful prod run (`deployed/prod` at `bd52e13cd`):
- the artifact-cursor `Delivery` pipeline;
- `Backend Rebaseline`;
- the one-off backend release workflows: selective release, Host acquisition,
  Host deletion and its indexes, Host store rules, wedding phone import, website
  review index, and the CAT151 receipt release.

Their source and runbook sections remain in Git history before that deletion.


### Platform unavailable: deploys and releases defer

A closed or disabled billing account stops Cloud Run from serving every
2nd-gen Function (each callable answers Google's HTML "500 Server Error", not
a callable JSON error) and refuses every image push and deploy with "requires
billing to be enabled". None of that is the commit's fault, so the main-branch
deploy and release runs defer instead of failing (added 4 Nov 2026 during the
"Firebase Payment" billing outage):

- `tool/firebase/check_platform_availability.mjs` probes one callable with an
  unauthenticated POST and, where asked, lists Cloud Run services with a
  metadata-only `gcloud` call. A JSON answer of any status means serving; an
  HTML 5xx or a billing refusal means not serving; anything uncertain counts as
  serving, so the real deploy fails on its own evidence. It writes
  `available` and `reason` to the step outputs, a warning annotation and a
  step-summary heading, and optionally a `deferred.json` marker. It never fails
  the job.
- `_backend-deploy.yml` runs it after choosing the Functions and before the
  readiness check; every later step, including "Record the deployed commit",
  is skipped while `available` is `false`, so the next run after the project
  serves again deploys the whole delta from the last recorded commit.
- `_web-hosting-build.yml` runs it before the Admin callable verification,
  which cannot tell a missing callable from a dead platform; the verification
  is skipped and the Admin bytes still build and publish.
- `website-next-preview.yml` runs it before pushing the image; while deferred
  it writes `build/next-preview/deferred.json` into the serving artifact, and
  `releaseTrain.mjs preview` reads that marker, reports the deferral, sets
  `deferred=true`, and the approval and promotion jobs skip. The next train
  retries; a manual re-run of Website Release releases it sooner.

What to do when it fires: restore billing (reopen the account or link a new one
to both projects), then re-run the deferred `Deploy backend`, `Admin Website`
and `Website Release` runs, or wait for the next merge to main.

## CD Policy

Backend promotion follows [Deploy Backend](#deploy-backend). Store, Hosting
and app releases keep their own owners and workflows.

### WhatsApp provider activation

The disabled discovery profile is not a production readiness
receipt. Organizer WhatsApp may be enabled in an environment only after an
operator verifies the following against the live target rather than a checked-in
description:

- `META_WHATSAPP_ENABLED=true` is an intentional environment approval, and the
  Meta app id, Embedded Signup configuration id and supported Graph version are
  non-placeholder values for that same app;
- the app secret and organizer access-token vault secrets exist in Secret
  Manager, the Functions runtime has only the required access, and no token or
  secret is stored in Firestore, logs, CI artifacts or client configuration;
- the public webhook challenge and raw-body signature path are reachable, the
  correct WABA is subscribed, and duplicate/out-of-order status and inbound
  webhook tests pass;
- one organizer-owned number completes onboarding, identity/quality inspection,
  template sync, test delivery and status receipt in the target environment;
- exact organizer-scoped WhatsApp permission, STOP/admin suppression, frequency
  caps, service-window rules, retention, cost/quality monitoring and support
  escalation have named owners; and
- the released Host clients expose provider unavailability and setup blockers
  rather than enabling a campaign composer optimistically.

#### Before switching WhatsApp replies on for another number or project

Each of these is checked by a person, apart from the setup scripts:

1. Audit the saved message history and where it came from for every STOP.
2. Verify the deployed function that records STOP in one step, and the exact
   time it took over.
3. Verify the current staff member, recipient, preferences and permanent STOP
   state.
4. Approve how readiness is granted, when it expires and how it is revoked.
5. Approve the exact deployment change and the settings it needs.
6. Verify the pinned sender credential's metadata and that few can read it.
7. Review one inbound message and its exact reply through the signed-in App
   Check path.
8. After an unknown outcome keep the consumed claim; never reset it to retry.

#### Follower updates

Follower updates on WhatsApp (route `organizerFollowerWhatsapp`) need one more
step per organiser, after their number is connected and its test message is
delivered: the organiser submits the `organizer_follower_update` template on
their own WhatsApp Business account and Meta approves it. Catch only syncs it
(`syncOrganizerWhatsappTemplates`); nothing provisions it. The template must
have exactly one named body variable, no media header and no URL parameters.
Submit it as Marketing, language English, with this body (the variable name
may differ):

```text
New from us:

{{update_text}}

Reply STOP to stop these updates.
```

The spec lives in `organizerFollowerUpdateTemplateSpec`
(`functions/src/organizers/organizerFollowerWhatsapp.ts`). Until the template
is approved, Host and the website owner view keep the WhatsApp choice off and
`createOrganizerPost` refuses `channels: ["app", "whatsapp"]`. Followers are
reached only when they ticked WhatsApp updates on follow-by-phone (consent
purpose `followerUpdates`, bound to their verified phone); Meta bills the
organiser's WABA per message.

Catch-owned WhatsApp is a separate activation. It requires a separate Catch
WABA/number, credentials, templates, consent/suppression ledger, webhook/thread
authority, retention policy and support owner. Enabling organizer WhatsApp must
not make the Catch route active. Personal `wa.me` handoff requires no backend
provider activation and generates no Catch delivery receipt.

### Instagram claim verification activation

Organisers prove a claim by sending a code from the listing's Instagram
account to @catch_dates. `instagramClaimWebhook` uses the Instagram API with
Instagram Login (`graph.instagram.com`) and deploys everywhere. Only prod
names Catch's account, so only prod answers Meta. Dev returns 503.
A Meta app has one callback URL, so @catch_dates's messages go to prod.

Fixed values:

- Meta app: Catch, `1596668525274018`, in the Torana business portfolio
  (`290587228549920`).
- Instagram account: @catch_dates, id `17841476918450741`. This is the
  `entry.id` in webhooks. The "Catch-IG" id `1404389366089349` is the
  Instagram app id, not the account id.
- GitHub variables in `prod`:
  `CATCH_INSTAGRAM_ACCOUNT_ID=17841476918450741` and
  `CATCH_INSTAGRAM_HANDLE=catch_dates`. Leave them unset in dev.
  `CATCH_INSTAGRAM_GRAPH_VERSION` is optional; the default is `v26.0`.

Secrets in prod Secret Manager (`catch-dating-app-64e51`). Dev keeps its
existing versions so readiness passes; those values are unused.

- `CATCH_INSTAGRAM_ACCESS_TOKEN`: in the Meta app, Instagram, API setup with
  Instagram login, Generate access tokens, Generate token on the @catch_dates
  row. It is long-lived and lasts 60 days; `refreshInstagramAccessToken` renews
  it without a deploy (Instagram access token renewal, below).
- `CATCH_INSTAGRAM_APP_SECRET`: on the same page, Set up Instagram business
  login, Business login settings, Instagram app secret.
- `CATCH_INSTAGRAM_WEBHOOK_VERIFY_TOKEN`: `openssl rand -hex 32`.

After a prod deploy that includes the webhook:

1. In the Meta app, Instagram, API setup with Instagram login, Configure
   webhooks: callback URL
   `https://asia-south1-catch-dating-app-64e51.cloudfunctions.net/instagramClaimWebhook`
   and the verify token, then Verify and save.
2. Subscribe the `messages` field.
3. On the @catch_dates row, turn on Webhook subscription.
4. In the Instagram app as @catch_dates: Settings and activity, Messages and
   story replies, Message controls, Connected tools, Allow access to messages.
5. From an Instagram account with a role on the Meta app, send a message to
   @catch_dates. The webhook acknowledges it and logs nothing on success.
6. Set `CATCH_INSTAGRAM_CLAIMS_ENABLED=true` in `prod`,
   then run Deploy backend for `prod` with `functions` set to
   `instagramClaimWebhook,getOrganizerClaimVerificationOptions,startOrganizerClaimVerification,confirmOrganizerClaimVerification`.

Access level. Meta's App Review table says an app serving only a business you
own needs Standard Access. Its webhook setup page lists Advanced Access for
Instagram Login webhooks, and its messaging guide says testers need a role on
the app. Test a message from an account without a role. If no webhook
arrives, submit App Review for `instagram_business_basic` and
`instagram_business_manage_messages` from Complete app review on the same
page.

With the method switched off, the webhook still answers the handshake and
acknowledges signed deliveries.

#### Instagram access token renewal

A token from Generate token lasts 60 days. Meta's
[refresh endpoint](https://developers.facebook.com/docs/instagram-platform/reference/refresh_access_token)
extends a valid token that is at least 24 hours old. A token nobody refreshes
expires for good, and the webhook can no longer read usernames or reply.

`refreshInstagramAccessToken` renews it. It runs daily at 05:30 IST:

1. It reads `instagramAccessTokens/<account id>`. With more than 30 days
   left it stops.
2. It refreshes the recorded token, or the version pinned at deploy when
   there is no record or Meta rejects the recorded one.
3. It checks with `/me?fields=user_id` that the new token still acts for
   `CATCH_INSTAGRAM_ACCOUNT_ID`.
4. It adds the token as a new version of `CATCH_INSTAGRAM_ACCESS_TOKEN` and
   records that exact version and its expiry. The token never enters
   Firestore or logs.

The webhook reads the recorded version, cached for five minutes, while it has
more than an hour left. Otherwise it uses the version pinned at deploy, so no
redeploy is needed after a renewal. The next deploy pins the newest version
anyway.

A failed run records `lastErrorCode` and tries again the next day, so a
renewal has 30 daily attempts before the token lapses. Once two weeks or less
remain, a failure logs the error `Instagram access token renewal failed`.
Codes:

- `refreshFailed`: Meta or the network failed. It retries.
- `refreshRejected`: Meta says the token is invalid or expired. If the
  recorded token was rejected, the record is cleared and the webhook falls
  back to the pinned version. Replace the token by hand (below).
- `accountMismatch`: the token acts for another account. Replace it by hand
  with a token generated on the @catch_dates row.
- `secretWriteFailed`: the runtime service account cannot add secret
  versions. Grant Secret Version Adder (below).

Dev sets no account id, so the function does nothing there.

Permissions. The function runs as the default Functions runtime account. It
needs `secretmanager.versions.add` on `CATCH_INSTAGRAM_ACCESS_TOKEN`. In prod
that account has project Editor today, which includes it. So that renewal
does not depend on Editor, grant the narrow role once:

1. Open
   [CATCH_INSTAGRAM_ACCESS_TOKEN in prod Secret Manager](https://console.cloud.google.com/security/secret-manager/secret/CATCH_INSTAGRAM_ACCESS_TOKEN/versions?project=catch-dating-app-64e51).
2. Open the Permissions tab and click Grant access.
3. New principals: `574779808785-compute@developer.gserviceaccount.com`.
4. Role: Secret Manager Secret Version Adder. Save.

Readiness checks this secret's accessor grant before deploys. It does not
check the adder grant, and it does not flag it.

Check a renewal:

1. The first run needs a token at least 24 hours old. After the prod deploy
   that adds the function, open
   [Cloud Scheduler](https://console.cloud.google.com/cloudscheduler?project=catch-dating-app-64e51),
   find `firebase-schedule-refreshInstagramAccessToken-asia-south1` and click
   Force run.
2. Open
   [the record](https://console.firebase.google.com/project/catch-dating-app-64e51/firestore/databases/-default-/data/~2FinstagramAccessTokens~2F17841476918450741).
   `expiresAt` should be about 60 days away and `lastErrorCode` null.
3. If not, read
   [the function's logs](https://console.cloud.google.com/run/detail/asia-south1/refreshinstagramaccesstoken/logs?project=catch-dating-app-64e51)
   and the record's `lastErrorCode`.

Replace the token by hand only after `refreshRejected` or `accountMismatch`,
or after a password change on @catch_dates:

1. Generate a token on the @catch_dates row, as when the webhook was set up.
2. Add it as a new version of `CATCH_INSTAGRAM_ACCESS_TOKEN` in prod.
3. Approve a prod `Deploy backend` run, which pins the new version.
4. Wait a day, then Force run the job. It refreshes the pinned token and
   records it.

### Protected Catch WhatsApp operator CLI

The CLI composes the merged operator planner, protected sources, Firestore
journal and existing authority store. It is not exported from Functions or
invoked by deployment. Source publication and backend deployment do not approve
operator execution, Auth grants, history publication, provider activation or
sending. Before a separately authorized production bootstrap, review the exact
plan/source/executable artifact, fixed identity/sender, current guards and the
concrete external Auth race. This source task uses synthetic tests only.

The executable sequence after authorization is:

```sh
npm --prefix functions run build
node functions/scripts/operations/setup-catch-whatsapp-reply.cjs fingerprint
node functions/scripts/operations/setup-catch-whatsapp-reply.cjs plan
node functions/scripts/operations/setup-catch-whatsapp-reply.cjs apply --plan-id <id>
node functions/scripts/operations/setup-catch-whatsapp-reply.cjs reconcile --plan-id <id>
```

`fingerprint` is offline and requires clean tracked source at the reviewed Git
HEAD. Other commands require `CATCH_WHATSAPP_OPERATOR_HOME` to select a private
non-symlink directory outside the checkout, owned by the explicitly delegated
policy/configuration writer with mode 0700. Regular bounded files must be
owner-only mode 0600, single-link, opened with `O_NOFOLLOW` and checked after open.
JSON records use compact `JSON.stringify` encoding; duplicate keys and ambiguous
encodings are rejected. Private subdirectories are also mode 0700. This POSIX
trust root does not certify independent human review or protect against a hostile
same-UID process. Do not create it from public request facts, commit it, or publish
its contents. Existing ADC and existing IAM are reused; no executor credentials,
users, secrets or IAM grants are created by this runner.

Required private inputs:

- `profile.json`: exact keys `schemaVersion` (1), `scope` (existing
  `OperatorSetupScope`), `sourceSha`, `executionSha256`,
  `credentialVersionName`, `runtimePrincipal`. The credential is the existing
  numeric `CATCH_WHATSAPP_ACCESS_TOKEN` version in the scope's project;
  `scope.credentialVersionSha256` is SHA-256 of its UTF-8 resource name. The
  principal is the existing deployed runtime service account, not CLI ADC.
  Source/execution fields match `fingerprint`; never update an approved digest
  automatically after changing source or compiled files.
- `actor-id-token.txt`: the existing Google actor's current Firebase ID token,
  provided through the protected session path, never argv, logs or token-valued
  environment variables. Current signature, project and revocation are verified.

Planning reads current state and creates only `pending-plans/<id>.json`
(`plan`, `executionSha256`) and `requests/<id>.json` (existing strict request with
a stable private replay key). It never creates approval. The separately
authorized policy writer reviews that envelope and the account consequences,
then writes only the plan to `reviewed-plans/<id>.json`, and writes
`approvals/<id>.json` with exact keys `schemaVersion` (1), `action`
(`bootstrap-apply`), `planSha256`, `scopeSha256`, `sourceSha`, `executionSha256`,
`replaySha256`, `expiresAtMillis`. Scope, plan and replay hashes use `setupHash`;
the execution hash comes from `fingerprint`. Approval cannot outlive the plan's
15-minute expiry. There is no `--yes`, approval command, Remote Config approval
or automatic promotion. Missing/mismatched approval fails before SDK/ADC access;
policy is checked again at each mutation admission, including after OAuth header
waits immediately before the single Auth request. A runtime instance retains one
exact plan/request binding; concurrent different-plan apply cannot replace it.
Preserve the exact request.

**Account consequence:** bootstrap adds project-wide `adminOwner=true` and the
canonical `adminRoleAssignments` projection to the existing Google UID,
preserving other claims. This grants broad existing Admin access, including role
management; it is not a WhatsApp-only role. Separately, Catch root revision 2 has
only `review`/`reply`, and the pinned recipient gets only endpoint-bound `receive`.
The operator must accept the broader Admin grant before live approval. Readiness
revoke does not remove that Admin claim or undo a send. There is no second user,
Google identity, new IAM role or global Auth mutex.

The existing recipient's exact `{admin: true}` claim may be preserved by the
reviewed plan. Its exact UID and full claim hash remain bound to source and
approval and are rechecked before bootstrap mutations and during reconciliation. The CLI never writes recipient
claims or strips existing general Admin access; that legacy claim supplies no
Catch review/reply authority. Receive still requires its separate endpoint-bound
Catch authority. Any claim drift or broader privileged recipient shape fails
closed. The Google actor's broad `adminOwner` grant remains part of the exact reviewed
bootstrap approval.

A consolidated Google-and-phone Admin may be both actor and recipient. Use that
single verified UID in both profile fields; do not create another account for
testing. This mode requires exact existing `{admin: true}` claims and an active,
enabled `admin`-only role assignment. Planning binds the entire assignment hash;
concurrent changes reject dispatch or seed. Bootstrap preserves profile/history
and assignment metadata, adds `adminOwner` alongside `admin`, and creates one
endpoint-bound authority with `review`, `reply`, and `receive`. The broader role
consequence still applies. A fresh Google sign-in after seed is required. The
normal readiness/history/publication and send approvals remain mandatory; a
consolidated profile or successful login does not activate production messaging.

After the seed receipt, `fresh-sign-in-required` means a new Google sign-in after
the seed's next-second cutoff; refreshing the old token is insufficient. Replace
only the private session token through the existing protected path and resume the
same approved `apply` request before expiry. The guarded claim setter uses a
single authenticated REST request; the Admin SDK's automatic mutation retry is
not used. Connection reset, lost committed response and 503 remain unknown
without another dispatch. Unknown effects use read-only `reconcile`; it never
dispatches another setter, advances a phase, resumes revoke or renews readiness.
Expired plans remain readable. Never reset/delete the
permanent project slot or change the replay key to retry. Unsupported
inherited/group/conditional Secret Manager access is unproven by the direct-IAM
adapter, not evidence of missing IAM or a request to expand it.

`complete` establishes bootstrap only. Readiness uses the same immutable plan,
request and permanent project slot, with separate short-lived stage approvals.
It can follow bootstrap plan expiry without modifying that expiry. It cannot
reactivate or renew existing readiness.

Before readiness planning, the separately authorized audit custodian supplies
these fixed private files keyed by the original plan's `createReviewRef` (`ref`).
They must contain actual owner-audited sources. A JSON shape, digest, file mode or
source publication does not establish provenance or delegate live authority.

| Private input | Required binding |
|---|---|
| `readiness-audit-delegation.json` | Schema 1, `authorityRef`, `delegationRef`, `ingressOwnerRef`, `historyOwnerRef`; the separately authorized custody delegation, with no default owner. |
| `audit-admissions/<ref>.json` | Custodian/delegation, full original operator scope, `ingressAuditSha256`, `historyAuditSha256`, `archiveSha256`, bounded `admittedAtMillis`/`expiresAtMillis`. Record hashes use `setupHash`; archive hash uses exact raw bytes. |
| `ingress-audits/<ref>.json` | Schema 1, full scope, canonical active ingress `document`, actual authenticated deployment `sourceAudit`; sender, revision, cutover, verified time and document evidence hash must agree. |
| `history-audits/<ref>.json` | Schema 1, full scope, existing `trustedPin`, actual authenticated `sourceAudit` for archive path/generation/bytes, epoch-to-exact-cutover coverage and independent source authenticity, retention, normalization and late-arrival audit bodies. |
| `archives/<ref>.json` | Exact authorized custody copy of the audited generation, at most 512 KiB. Nonempty supported untruncated text, complete epoch-to-cutover segments and STOP absence remain enforced by the existing verifier; no retained-receipt query substitutes for it. |

The executable stage sequence after those inputs and separate execution
authorization is:

```sh
node functions/scripts/operations/setup-catch-whatsapp-reply.cjs readiness-plan --plan-id <id>
# Custodian reviews the private pending candidate and writes exact review/action approval.
node functions/scripts/operations/setup-catch-whatsapp-reply.cjs readiness-ingress --plan-id <id>
node functions/scripts/operations/setup-catch-whatsapp-reply.cjs readiness-publish --plan-id <id>
node functions/scripts/operations/setup-catch-whatsapp-reply.cjs readiness-review --plan-id <id>
# Independent publication admission and exact readiness-apply approval are required.
node functions/scripts/operations/setup-catch-whatsapp-reply.cjs readiness-apply --plan-id <id>
node functions/scripts/operations/setup-catch-whatsapp-reply.cjs reconcile --plan-id <id>
```

`readiness-plan` reads live current authority and derives a receipt-backed Google
review session. It creates only `authentication-audits/<ref>.json` and
`pending-readiness/<ref>.json`. The receipt binds actual verified Auth/session,
roles, decision and authority observations without retaining a token. The pending
candidate is **not approved**. The authorized custodian independently reviews it
and writes the exact candidate to `reviewed-readiness/<ref>.json`. No command
copies, approves or refreshes it automatically; approval lifetime is at most ten
minutes and is bounded by the current token and evidence admission.

For each mutating stage, the policy writer supplies
`approvals/<id>.<action>.json`, where action is `readiness-ingress`,
`readiness-publish` or `readiness-apply`. It has the bootstrap approval's exact
keys and original plan/scope/source/execution/replay bindings, its own bounded
expiry, plus `readinessSha256` (hash of the reviewed candidate) and
`auditBindingSha256` (hash of the exact delegation/admission/ingress/history
bundle). Apply also requires `publicationAuditSha256`. All action approvals fail
before SDK/ADC initialization when missing or mismatched. Each invocation pins
its first admitted full approval/evidence binding and rereads it before commit;
changes during Auth waits fail closed.

Only the bootstrap-complete phase admits ingress. It creates the exact audited
canonical record or observes that same record; a conflicting or revoked record is never reset. Publication
uses the existing publisher and permanent phase receipts. Its actual transaction
captures `pending-publications/<ref>.json` before the create, binding the exact
publication digest including `authorityFenceSha256`. A lost response is reconciled
against the committed publication without republishing. A witness alone cannot
approve apply, even if it was created before a transaction failed.

`readiness-review` uses a read-only current-authority transaction to verify the
actual publication, full archive, pin and witness at a published-or-later phase.
It returns `approved=false` and opaque publication/witness hashes. The independent
custodian then supplies `publication-audits/<ref>.json`: schema 1, custodian and
delegation refs, approval ID, original plan/scope/source/execution bindings,
publication/witness hashes and fresh bounded review/expiry times. This audit must
come from a separately authorized independent review; the CLI never authors it.
The exact audit hash is bound by the readiness-apply action approval. Existing
provisioning then rechecks current authority, recipient, transactional STOP,
preferences, deletion and active ingress before create-only readiness. The CLI
has no revoke command; the merged root-only revoke model remains unchanged.

Read-only reconciliation never dispatches effects. It reports
`readinessVerified=true` only after proving a current unexpired, unsuppressed
ready record, consumed approval/audit, actual publication and current authorities.
Historical publication inspection can outlive stage or bootstrap expiry; it cannot
approve or renew anything. Unknown outcomes retain the exact slot and request.

The production Admin overview reuses its existing human inbound/reply review and
one-shot send flow. Google sign-in is added to existing Firebase Auth so the
configured Google operator can meet the required post-seed sign-in cutoff; phone
sign-in remains available. Normal existing Admin roles, App Check and backend
Catch capabilities still authorize access. This source adds no role writer or
auth framework. Standard Firebase Google sign-in may create an unclaimed account
for a previously unknown identity; that account receives no Admin grant here.
Use the existing configured operator for authorized setup.

The panel uses the initialized Firebase project's regional callable endpoint
(`asia-south1`) for `adminReviewCatchWhatsappInbound` and
`adminSendCatchWhatsappReply`. There is no DEV prerequisite or trial build flag.
Availability requires successful remote-origin `true` for the canonical
`catch_whatsapp_support_enabled` Remote Config key, plus live Auth, App Check and
current session in the initialized project. The client and checked-in Remote
Config template declare `false` defaults; no build-time key-name input is required.
Absent, local/default or remote-false values, failed fetch or retired session
keep it closed.
This source declaration does not prove the live parameter exists, create it or
enable it. Availability cannot approve bootstrap or a reply; exact human
confirmation, pre-resolved one-use
tokens, synchronous final dispatch guard and no automatic send retry remain.

Live custody delegation, actual audited history/cutover/publication, private
profile/session/approvals, live canonical Remote Config availability and deployed
atomic ingress must be supplied or verified by their authorized owners before
live execution. Missing input is not evidence of missing IAM or grounds to
recreate the existing token. Source/tests/PR publication do not authorize live
execution, provider activation, flags, deployment or sends. See
[First Catch WhatsApp operator source boundary](data_contracts.md#first-catch-whatsapp-operator-source-boundary).

Backend webhook, receipt, reply and atomic-ingress switches remain Firebase
Functions `defineBoolean` deployment parameters. This Admin availability contract
does not migrate their activation mechanism; any backend switch migration or
live activation requires its own authorized source and release work.

Mobile builds stay separate from backend deployment. `Mobile Beta` builds,
verifies and uploads each selected app and platform in one job, so the signed
bytes never leave the runner that built them before upload; `Mobile
Production` promotes a build already in the store and rebuilds nothing. See
[Mobile releases](#mobile-releases).

The mobile package receipt intentionally reports two repository-controlled
measurements: compressed bytes in the signed IPA/AAB and the sum of raw archive
member lengths. `tool/platform/mobile_package_policy.json` records the signed
integration baseline for each role/platform and permits at most 20% budget
headroom. Reports also expose remaining bytes and the remaining fraction of
each budget, including negative values on overruns. App Store Connect and Play report processed download/install
estimates; those values are not compared to either archive metric. Similar
store-displayed sizes do not imply identical applications: the release gate
also requires different compiled binaries and entry sets, and rejects Health
or Razorpay native payloads in Host.

Marketing and admin Hosting deploys require explicit Vite Firebase/App Check
environment variables. The exact Hosting build job runs
`tool/env/check_web_hosting_env.mjs` before producing the bundle, so packaging
fails if the site would fall back to dev Firebase config, sample admin mode, or
missing App Check. The packaged Firebase config contains one production target,
binds the known production Firebase project and surface-specific Hosting site,
points at the packaged site bytes, and has no `predeploy` or `postdeploy`
lifecycle hook. Store links are not build configuration: the website reads
them from `packages/brand/brand.json`, whose schema validates the App Store and
Google Play URL shapes, and a store without a link shows a "Coming soon" chip.
The brand launch gate (`packages/brand/launch_gate.mjs`) reports a live market
city without both Consumer links. The former `VITE_STORE_LINKS_MODE` and
`VITE_*_STORE_URL` GitHub variables are retired and no workflow reads them.

All three Hosting workflows use the approval-free `prod-hosting` GitHub
Environment and deploy automatically after their validation job succeeds on a
matching `main` push. Each deployable output is built once: React source
validation skips its redundant production bundle, while the Host workflow
validates without building; `_web-hosting-build.yml` then produces and packages
the exact production bytes, and `_web-hosting-promote.yml` downloads that
artifact by id and digest without rebuilding it. Keep only Hosting/OIDC
variables in that environment; App Store
Connect and mobile signing secrets are owned by `prod-mobile`; backend
production deploys through `prod`.
Temporary mobile
rollback duplicates in `prod` follow the cutover cleanup above.

The production admin Hosting target has its own `Admin Website` workflow. It
validates Admin source, checks live prod Vite Firebase/App Check env, builds the
production bundle once, probes every callable declared in
`contracts/admin/admin_live_data_sources.json`, then deploys only
`hosting:admin` after matching changes land on `main`. A missing production
callable therefore blocks Hosting before a frontend can ship a dead Admin
route.
The same validation runs the admin unit suite, including the phone-only
guard in `admin/src/app/App.test.tsx` and
`admin/src/shared/api/firebase.test.ts`; a refactor that removes phone OTP or
reintroduces Google sign-in must fail before Hosting deploys.

That local environment check cannot prove Firebase console state. After admin
Auth, Hosting-domain, provider, reCAPTCHA-key, or App Check changes, record live
evidence that `admin.catchdates.com` and `catchdates-admin.web.app` are
authorized Auth domains, the Phone provider is enabled, the Google provider is
disabled, the deployed web app's reCAPTCHA v3 key has a matching Firebase App
Check server secret, and the live page completes App Check token exchange
before sign-in.

The standalone Host target is the Firebase Hosting site `catchdates-host`
(`https://catchdates-host.web.app`) and is mapped as `hosting:host` in
`.firebaserc`. Before making `hosts.catchdates.com` the advertised entrypoint,
attach that custom domain to the site, complete the Firebase DNS verification,
add both domains to Firebase Auth's authorized domains, and verify phone OTP and
App Check in the deployed Host Flutter shell. Public OTP registration on
`catchdates.com` uses the same production Firebase project but a separate
event-scoped registration callable; verify its reCAPTCHA/App Check exchange and
phone-provider state independently. Creating the Hosting site does not prove
any of these console or DNS gates.

`Deploy backend` never deploys Hosting or forwards Vite variables. The
marketing, Host, and admin workflows own their production Hosting builds and the
`prod-hosting` environment described above. The marketing build takes no tag
manager container id; paid-acquisition tags follow
[`ads_conversion_spec.md`](ads_conversion_spec.md). Marketing store links
go live through a `brand.json` edit and a normal website release, not a GitHub
Environment variable.

Hosting retry is resume, not generic rollback. An empty manual dispatch remains
validation-only. Exact recovery requires the failed producing run id/attempt,
source SHA, artifact id, GitHub digest, and a non-empty operator reason; only a
terminal non-success attempt is eligible. Both automatic promotion and recovery
recheck same-surface freshness immediately before Firebase mutation. Recovery
also requires its source SHA to remain the current `main` head and rejects an
older package attempt at the same SHA, so a historical artifact cannot overwrite
newer Hosting bytes. Packages retain for 90 days.

If a `main` CI attempt reuses successful jobs from an older attempt, Required CI
fails unless that exact current attempt owns its planner artifact and, when
applicable, backend package. Use **Re-run all jobs** so the successful attempt
publishes a complete immutable artifact set.

If a `Deploy backend` run fails, fix forward: merge the fix or re-run the
workflow. The `deploy:backend` record only moves after success, so the next run
redeploys everything since the last successful deploy.

### Main CI alert

A red main is noticed within one run (owner decision, 12 Nov 2026: alert,
no auto-revert). `Main CI alert` (`.github/workflows/main-red-alert.yml`,
driven by `tool/ci/main_red_alert.mjs`) runs when main's push or nightly CI
completes. The nightly is dispatched with `GITHUB_TOKEN`, so its completion
wakes no workflow: the Scheduled run watchdog dispatches `Main CI alert` with
that run's `run_id` instead (owner decision, 26 Nov 2026). Its `resolve` job
reads the CI run either way, refuses a dispatched `run_id` that is not a
completed CI nightly of main, and skips a run an earlier successful alert run
already handled. Each alert run is titled `Main CI alert for run <id>`, which
records the CI run it handled. It keeps one open issue titled "Main CI is red": opened on the
first failure, naming the failed gating jobs (Required CI) and reporting
jobs separately; commented on each further failure; closed with a comment on
the next green run that ran every job main still owes. Each alert post records
those jobs: the run's failures plus earlier failed jobs it did not pass. A green
main push that skipped any of them (the lane was not selected) comments once
naming them and leaves the issue open; a green nightly, which runs every lane,
always closes it. An issue with no such record waits for a green nightly. While
the issue is open the sprint floor's 7-day exit does not fire (15 Nov 2026:
#1929 had closed on a push that never re-ran the failing Tools jobs). A failed
nightly also names its commit window: the range
from the last green nightly's commit, with a compare link, or "unknown" when
none of the last 30 nightly runs was green. Opening the issue notifies repository watchers. Cancelled
runs change nothing. Fix forward on main; never close the issue by hand
while main is still red.

Alert runs never replace each other: each has its own concurrency group,
`main-red-alert-<CI run id>`, with cancel-in-progress off. A single group used
to keep one pending run and cancel an older pending one, which lost a push
alert and a nightly follow-up on 26 Nov 2026. Alert runs for different CI runs
therefore run in parallel, and `tool/lib/github_issues.mjs` guards their
issue writes:

- An issue is opened only if none with its title is open. After opening, the
  run lists again; if more than one is open, it keeps the lowest-numbered,
  closes each other one as a duplicate and moves its body and comments into a
  comment on the issue it keeps. Every reader acts on the lowest-numbered open
  issue. This covers "Main CI is red", the floor-exit issue, the golden failure
  and drift issues, the semantic budget issue and the selection miss issue.
- A close racing an open settles to the latest head run. After writing, an
  alert run looks for a newer completed main push or nightly run. Once that
  run's own alert run has finished (waiting up to 3 minutes while it runs), it
  applies that run's decision too, but only an open or a close, so the head's
  comments are never repeated. A head alert run still queued reads the issue
  after this write and needs nothing. The golden drift issue is only ever
  closed this way, since opening it dispatches baseline workflows, which the
  head run's own alert already did.

After each main push run, the alert also reports a commit main CI has not
validated and will not until the next push (22 Nov 2026). GitHub can create a
queue batch's push runs out of order, so an earlier commit's run can replace a
later commit's pending run; that later commit's changes are then in no run's
window. A main push run that was cancelled and whose commit no other main push
run (finished other than cancelled, running or queued, created no more than 10
minutes before it) has as an ancestor is reported once on the "Main CI is red"
issue, with a hidden marker. A commit is reported at most twice across the
open issue and those closed in the last 3 days: once, and once more if a green
run of an earlier commit closed the issue before the commit was covered. When
the issue is not open, it is opened owing
`Required CI`, so the next green main push, whose run plans from the nearest
earlier run that ran and so covers the commit, closes it. Runs older than 26
hours are left to the nightly, and a commit whose ancestry the compare API
cannot answer is logged, not reported. The report triggers nothing.

The macOS goldens and the capture render no longer run in the merge queue, so
main pushes and the nightly are where they fail. The alert workflow's
`golden-policy` job (`tool/ci/golden_policy.mjs`, owner decision, 22 Nov 2026)
keeps two more issues in step with those two jobs, beside "Main CI is red":

- **"Golden or capture failure"**, labelled `release-block:mobile`, opens when
  `visual-integration / macOS goldens & Widgetbook determinism` or
  `capture-freshness / Render and validate canonical iPhone captures` fails on a
  main push or the nightly: a render error, an assertion, stale generated code
  or a failed capture render. Release Readiness fails while it is open, for
  every app role (`tool/ci/release_block.mjs`, its first check, which also fails
  when the issue list cannot be read). A baseline refresh is the wrong fix for a
  failure, so nothing is dispatched. It closes itself on the next main run that
  passes every job it still owes; a capture is also settled by a reuse of a
  validated render of the same inputs. A skipped job settles nothing.
- **"Golden baselines drifted"**, unlabelled and report only, opens when the
  goldens job passes but some goldens differ from their baselines. Each suite
  writes its own report (app, `catch_ui` package, Widgetbook), and the job
  uploads them as the `golden-drift-<run>-<attempt>` artifact. Opening the
  issue, and a suite that newly drifts, dispatches that suite's baseline
  workflow (`package-golden-baselines.yml` or `widgetbook-golden-baselines.yml`)
  from main with `ref` set to the drifted commit and `name_pattern` `.`; the
  issue links the run. Those workflows only upload the changed baselines:
  review the artifact and commit it. The app goldens (`test/goldens`) have no
  baseline workflow; refresh them on macOS with `flutter test --concurrency=1
  --update-goldens test/goldens`. The issue closes on the next main run whose
  goldens pass with no drift. Drift blocks neither merges nor releases.

Nothing is reverted automatically. The job needs `actions: write` only to
dispatch those two dispatch-only workflows; the alert and selection-miss jobs
keep their permissions.

### Scheduled run watchdog

GitHub drops or delays scheduled runs under load: the :30 Deploy backend
schedule started 5-7 hours late on 17 and 18 Nov 2026, and a nightly that never
ran looked the same as a quiet one. `Scheduled run watchdog`
(`.github/workflows/cron-watchdog.yml`, driven by `tool/ci/cron_watchdog.mjs`)
runs hourly at :47 (owner decision, 22 Nov 2026: "dev runs automatically, prod
asks first"), and also after each push or nightly CI run of main itself
completes (`workflow_run`; never a pull-request run). The
hourly schedule depends on the scheduler it watches: no slot from 01:47 to 04:47
UTC started on 23 Nov 2026, while main pushes kept running. For each watched
schedule it takes the latest daily run whose grace period has passed (3 hours
by default) and checks that a scheduled or dispatched run started after its
cron time. A run from before the workflow reached main is not owed: if no
commit on main touched the workflow file by that cron time, the check reads
`not_scheduled_yet` and nothing is reported.

Since 14 Dec 2026 (#2651) a Cloudflare Worker dispatches the time-sensitive
workflows at their cron times, because GitHub starts this repository's
scheduled runs 12-14 hours late; `infra/cron-dispatcher/README.md` lists what
it dispatches and how each late schedule skips. For Data Validation, Deploy
backend and Mobile Beta, only a scheduled run or the on-time dispatch titled
"<name> (scheduled)" (for example "Deploy backend (scheduled)") counts, from
10 minutes before the cron. Another dispatch, such as the watchdog's own dev
deploy or a run by hand, no longer stands in for it.

The Worker itself can go quiet: from 14 to 21 Dec 2026 it dispatched nothing,
and each late night looked like a GitHub delay. So the watchdog's last step
(`tool/ci/cron_dispatcher_alert.mjs`) checks the Worker's own hourly dispatch
of the watchdog. A watchdog dispatch with `dry_run` off is titled "Scheduled run
watchdog (scheduled)". While no such run was created in the last 2 hours, the
step keeps one open issue, *On-time cron dispatcher is silent*, opened through
`openIssueOnce` (`tool/lib/github_issues.mjs`) and naming the Cloudflare fix
from `infra/cron-dispatcher/README.md`. Later silent runs neither comment nor
open another. The first run that sees the dispatch closes it with one comment.
A runs listing that fails only warns, and a silent Worker never fails the
watchdog run; only an issue the step cannot read or write does. The step runs
even when the check before it failed. A watchdog dispatched by hand with
`dry_run` off carries the same title and stands in for the Worker for those 2
hours.

| Workflow | Cron (UTC) | If no run started | Reported on |
|---|---|---|---|
| Firestore Data Validation (`data-validation.yml`) | 20:13 | Not dispatched: it uses prod, though read-only; the command includes `-f scheduled=true` | "Scheduled run missed" |
| Deploy backend (`backend-deploy.yml`) | 21:13 | Dispatched once for dev; prod is never dispatched | "Scheduled run missed" |
| Mobile Beta (`mobile-beta.yml`) | 21:37 | Not dispatched: it uploads to TestFlight and Play with the prod-mobile credentials; the command sets `-f scheduled=true` | "Scheduled run missed" |
| CI nightly (`ci.yml`, started by `ci-nightly.yml`) | 02:23 (also after main push CI, once a day from 02:00); only a run titled "CI nightly" counts | Backfilled once with a `full` dispatch; the night counts as unknown | "Main CI is red" |
| Test read map (`test-read-map.yml`) | 03:41 (also after main push CI, once a day from 00:00) | Not dispatched: report-only shadow job | "Scheduled run missed" |
| Proof reuse daily (`proof-reuse-daily.yml`) | 05:17 (also after main push CI, once a day from 02:00) | Not dispatched: report-only; dispatch it with that day's `date` | "Scheduled run missed" |

Each missed run gets one comment on its issue (opened if none is open) naming
the run, what was dispatched and, for a prod run, the command to run it, for
example `gh workflow run backend-deploy.yml --repo <owner>/<repo> --ref main -f
environment=prod`. Data Validation's command also sets `-f scheduled=true`, so
a run started from it is titled "Firestore Data Validation (scheduled)" and the
late fallback skips. Run a prod deploy only after checking the dev deploy
succeeded. The comment carries a hidden marker. The watchdog reads markers from
both issues, closed ones included, updated in the last 3 days, and never
dispatches or reports a run that already has one, so each expected run is
handled at most once, however many times the watchdog runs. Its concurrency
group runs one check at a time, so two runs never read the markers before
either writes.

A nightly that never started counts as **unknown**, never green, and is
reported on "Main CI is red" because it is about CI health. The recovery run
the watchdog dispatches is a `workflow_dispatch` run, so the Main CI alert and
the sprint floor's seven-day count still treat that night as missing.

The watchdog also follows up each CI nightly dispatched in the last 48 hours.
Once one has completed, and no `Main CI alert` run titled for it exists, it
dispatches `main-red-alert.yml` with `run_id` set to that nightly. That run's
title is the record: a later wake skips the nightly while that alert run is
queued, running or has succeeded. The runs listing can lag a dispatch, so each
dispatch also uploads a `nightly-alert-dispatched-<run id>` artifact; a wake
that finds more of these markers than listed alert runs, the newest under 2
hours old, counts the nightly as handled, and after 2 hours the usual retry
applies. A wake dispatches at most one follow-up. If it fails, the next wake
dispatches it once more. After a second failure the watchdog stops and posts "nightly <id>
follow-up failed twice: <link>" to "Scheduled run missed", once (a marker
records it), so a red nightly is never left silently unalerted. A nightly still
running is left for a later wake.
`main-red-alert.yml` is the only workflow besides the dev-only targets that the
watchdog may dispatch. Missed
deploy and validation runs go to their own issue so they never keep "Main CI is
red" open. The watchdog has `contents: read`, `actions: write` and
`issues: write`.

To check it by hand, dispatch the workflow with `dry_run` on (the default): it
prints what it would dispatch and post, and writes nothing. `assume_missing`
treats one target's runs as absent and `now` evaluates as of a given time, both
in dry runs only. `grace_hours` changes the grace period for one run; change the
default in `tool/ci/cron_watchdog.mjs`. To watch another schedule, add it to
`TARGETS` there; a test requires each entry's cron to match its workflow's own
`schedule` and its dispatch inputs to exist.

### Weekly CI metrics

CI efficiency is measured every week instead of reconstructed by hand (owner
decision, 15 Nov 2026). `CI metrics` (`.github/workflows/ci-metrics.yml`,
driven by `tool/ci/ci_metrics.mjs`) runs on Mondays at 03:17 UTC and on
dispatch. It reads the last seven days of main CI runs and writes one report
to the run's step summary:

- minutes from run start to the Required CI result (p50, p90) and job minutes
  per run (Linux and macOS, each job rounded up as GitHub bills), for pull
  requests, the merge queue, main pushes and the nightly run;
- merge-queue runs per merged pull request, and how many main push runs
  reused the merge queue's result;
- peak concurrent Linux and macOS jobs, and the Required CI failure rate;
- flaky jobs: a job that failed and then passed on a re-run of the same run.

Open the latest `CI metrics` run to read it. The run also keeps the report, as
Markdown and JSON, in its `ci-metrics` artifact for 90 days; the next run reads
the newest earlier artifact, so each report shows the change against the
previous one. Docs hold information and Issues hold to-dos, so the report is
not posted to an issue. It is report-only and needs only `actions: read`,
`contents: read` and `pull-requests: read` (the merged pull request count reads
the pull request list). To preview locally, which prints the report and writes
`build/ci/ci-metrics/`:
`GITHUB_REPOSITORY=torana-labs/catch-dating-app node tool/ci/ci_metrics.mjs`.

### Test selection miss report

Pull requests run only the Functions unit and emulator tests their change can
reach; the nightly runs them all. The `selection-miss` job of `Main CI alert`
(`.github/workflows/main-red-alert.yml`, driven by
`tool/ci/selection_miss_report.mjs`) runs after a failed nightly. It reads the
nightly's failing Functions test files from its reports: the unit lane's JUnit
report (`functions-unit-junit-*`, kept only on nightly runs through
`CATCH_UNIT_TEST_JUNIT_PATH`) and the emulator shards' execution evidence
(`backend-integration-execution-*`). For each failure it asks whether the pull
request selection of any first-parent commit since the last green nightly
(at most 150) would have run that test, using today's module graph. A test
none of them selected is listed in one open issue, "Test selection missed a
failing test": opened on the first miss, commented on after that. Nobody
closes it automatically; close it once each listed test is explained.

The merge queue still runs every test, so a miss is either a selector gap (a
pull request that broke the test got no warning before it queued) or a flake
or drift outside the repository. Rerun the test first. For a gap, `--explain`
on `tool/impact/functions_unit_test_selection.mjs` for the suspect commit lists
what it selected and why; the missing test's tree did not read the change, so
fix the selector or add a `// test-selection-reads:` declaration. The report is report-only: it runs in
a separate workflow after the nightly, so it never changes the nightly's result,
and it checks only test selection within the Functions lanes, not whether CI
planned those lanes at all.

### Test read map

`Test read map` (`.github/workflows/test-read-map.yml`, driven by
`tool/ci/test_read_map.mjs`) runs once a day and on dispatch, in
shadow (RE decision, 22 Nov 2026). Each root or app-package Flutter test file
that imports `dart:io` or `repoFile()` (`packages/catch_test_support`) runs in
its own `flutter test`, from its package directory, under `strace -f` on
Linux, four shards, read-only. A test that reads only through a helper it
imports is not traced. The log is reduced to the repository paths each kind
of process touched and deleted before the next test. The test runtime
(`flutter_tester`) is where a test's own `dart:io` reads happen; its opened,
listed (directory), probed (stat) and missing paths are kept in full. The
compiler's reads (the import closure) are kept separately, and the flutter
tool's only as a count. Golden-tagged tests are excluded as in the CI shards,
so a file with only golden tests exits 79 and still has a map. The run
uploads one sorted JSONL artifact, `test-read-map-<run id>`, kept 30 days,
and the Scheduled run watchdog reports a night it never started (report-only),
and summarises files, failures, tests whose runtime reads only fonts, shaders
and the native assets manifest, and tests that list directories. Nothing
consumes the map: it selects no tests and blocks nothing. Removing a test
from the selector's always-run set needs a clean shadow week, the release
engineer's sign-off and then the owner's.

#### Read-map selection shadow

Each trace shard first lists the selector's always-run set
(`flutter_test_selection.dart --probes-only`) and traces those tests too, so a
test that reads only through a helper it imports still gets a map. The combine
job then runs `tool/ci/read_map_selection_shadow.mjs` (report-only, RE
decision, 24 Nov 2026). For each always-run test it splits the runtime reads
into font, asset and engine files (fonts, shaders, `NativeAssetsManifest.json`,
asset folders), fixture and data files, and directory listings. The engine's
`icudtl.dat` lookup, which every test makes, is ignored. A test is
**enumerable** when it lists no directory and probes no missing path: it could
be selected on exactly what it read. **Assets only** marks the enumerable tests
that read nothing but font, asset and engine files. With the previous day's
marker (`test-read-map-day-<day>`) as the base and the run's commit as the
head, it also says whether reads alone would have selected each test for
main's changes in between: a changed named or missing path, or a path under a
listed directory. The step summary has the table, and
`read-map-selection-shadow.json` and the always-run list ride in the
`test-read-map-<run id>` artifact. Nothing selects on it.

#### Once-a-day reports

This repository's scheduled runs start 7.5-10.6 hours late, whatever the hour
(RE, 24 Nov 2026), so the two report-only dailies, Test read map and Proof
reuse daily, no longer depend on the scheduler. Each also runs on
`workflow_run` when CI completes on main, for main's own push runs only (same
repository, branch `main`), and keeps its cron (03:41 and 05:17 UTC) as a
fallback. A gate job (`tool/ci/daily_once_gate.mjs`, reading the Actions
artifacts API) lets a wake work only when the day's artifact does not exist
yet:

- Test read map: `test-read-map-day-<today>`, a marker holding the summary
  that the combine job uploads (kept 3 days). It still traces current main.
- Proof reuse daily: `proof-reuse-daily-<yesterday>`, and only from 02:00 UTC
  (`--not-before-hour 2`), so the day it rolls up has finished its last queue
  runs.

The on-time dispatcher (#2651, `infra/cron-dispatcher/README.md`) also
dispatches both at their cron times with `scheduled: true`. The workflow
passes that to the gate as `SCHEDULED_DISPATCH=true` (from
`inputs.scheduled`), and the gate treats
that wake like the cron: it works only when the day's artifact does not exist
yet (and, for Proof reuse daily, only from 02:00 UTC).

A dispatch by hand, without `scheduled`, always runs. Every other wake that day finds the artifact and skips,
and each workflow's concurrency group keeps two wakes from working at once.
The Scheduled run watchdog counts a run of either workflow from that first
working hour of the day, so a wake before the cron time is not a miss.

The CI nightly works the same way (owner decision, 26 Nov 2026), except that
the day's work is a dispatch. `ci.yml` has no cron of its own any more.
`.github/workflows/ci-nightly.yml` wakes after main's push CI, on a
`workflow_dispatch` (no inputs) that the on-time dispatcher sends at 02:23 UTC,
and on its fallback cron (02:23 UTC). Its gate (`tool/ci/ci_nightly.mjs`)
passes every wake through the same once-a-day decision as above
(`decideDailyRun` in `daily_once_gate.mjs`, as a scheduled dispatch), so the
dispatch is gated like the cron, and lets the first wake from 02:00 UTC
dispatch `ci.yml` on `main` with `nightly: true`. A nightly by hand is still
dispatched on `ci.yml` itself.
That run is titled "CI nightly" and runs every lane in full. The dispatch job
then uploads the marker `ci-nightly-<today>` (kept 3 days). A later wake that
day skips when it finds the marker or a "CI nightly" run created today, so the
nightly runs at most once per UTC day even if a marker upload fails.

- Only the dispatch job holds `actions: write`, and its command is fixed:
  `gh workflow run ci.yml --ref main -f nightly=true`. No other workflow may
  dispatch the nightly. To run one by hand, dispatch `ci.yml` with `nightly`.
- Everything nightly-only keys on that, not on a schedule event: the visual
  reports, the full plan, the semantic gates' blocking and timings, the capture
  native probe, and, through `isNightlyRun` (a dispatch titled "CI nightly", or
  a scheduled run from before 26 Nov 2026), the Main CI alert, the golden
  policy, the selection miss report, the semantic budget and CI metrics.
- The nightly's completion wakes no workflow, because `GITHUB_TOKEN`
  dispatched it. The Scheduled run watchdog dispatches the Main CI alert for it
  once it completes (see "Scheduled run watchdog").
- The Scheduled run watchdog counts only a "CI nightly" run from 02:00. A
  missed night is still backfilled with one `full` dispatch, which is not
  titled "CI nightly".

### Semantic check replay

Whole-repo semantic checks may block in the merge queue only after a clean
replay (owner decision, 22 Nov 2026). `tool/ci/semantic_check_replay.mjs`
produces that evidence; it is run by hand and changes no gating.

- `inventory` lists the whole-repo checks. A check qualifies when it is an
  active, local, non-generator tool whose manifest command runs a repository
  script, not a unit-test file, and needs neither Flutter nor a browser.
  `EXCLUDED` and `INCLUDED` in the script name the exceptions, each with a
  reason. For each check it shows where a merge-queue CI run executes it: always
  in the tools lane when affected-tools selects it, plus any lane workflow
  step that runs its script. A check gates only when that lane is in
  `Required CI`'s needs and the step does not continue on error.
- `run --out <results.jsonl>` replays every check against the newest
  `--commits` (default 200) first-parent commits of `--ref`, in scratch
  worktrees under `--workdir` (never the caller's checkout). Each commit runs
  with its own locked dependencies, its own schema contracts and Admin build
  modules, and its own manifest command for each check. A failed check runs
  again up to `--reruns` times, so a commit whose attempts disagree is a flake.
  The run also records whether the queue's affected-tools selection, as of that
  commit, would have run the check. Results append as JSON lines, so a stopped
  run resumes where it left off.
- `report --results <results.jsonl>` summarises each check: pass rate,
  flakes, p50/p95 runtime, and failure incidents (consecutive failing commits,
  with the commit that introduced each one and the one that fixed it). It also
  counts the merges the queue would have blocked. Its verdict is `clean`,
  `failing` (a person decides whether each failure was real), `flaky`, `slow`
  (p95 over two minutes) or `insufficient` (fewer than 50 commits). Moving a
  check into a gating lane is a separate, owner-approved change.

### Website release train

`Website Release` (`.github/workflows/website-release.yml`, driven by
`website/scripts/next/releaseTrain.mjs`) releases main to `catchdates.com`
after main CI completes, with an hourly fallback. It plans the newest commit
of main newer than live whose own CI passed with website validation, not
main's head (owner decision, 12 Nov 2026): on a busy day the head's CI has
rarely finished. When no such commit exists but the website changed since
live, it first runs CI on main's head planned over every commit since live. It then previews the planned commit, passes the `prod` gate
and promotes that exact preview. Trains queue and never cancel each other.
`docs/web_surface_architecture.md` ("Release train") describes each step.

The train releases the commit it planned, even when main has moved on since.
It passes that commit to `Next Website Preview` as `source_sha`. The preview
runs main's release scripts and gates, but builds, smoke-tests and deploys a
detached worktree of the source. Everything it names — artifact, image tag,
runtime label and `CATCH_RELEASE_SHA` — carries the source commit. Promotion
reads the source from the preview's artifact name. Before 1 Nov 2026 only
main's current head could be previewed, so a train whose validation main moved
past released nothing. With the merge queue busy, no train released for hours.

The preview builds the source with the configuration the source declares:
`website/scripts/next/previewBuildConfig.mjs` passes only the `ARG`s in the
source's own `website/Dockerfile` that have values, and first runs the
source's own production-eligibility check (`tool/env/check_web_hosting_env.mjs`,
as its `next.config.mjs` does) with the environment the build will see. A
rejected configuration stops the build step with the source's reasons instead
of producing an image whose production stage answers 503 on every public page
(18 Nov 2026: a source older than a retired build variable did exactly that).

These gates stay. The preview and the promotion each require the source's
own successful CI with Marketing validation and captures. The source must be
on main and not older than the live release (`deployed/prod-website`). Both
recheck this right before they sign in, and promotion rechecks it before
every production step. A train's commit that a newer release has overtaken is
refused, so live only moves forward.

**Sprint floor (owner decision, 11 Nov 2026).** While Required CI leaves the
tools, operations, docs-policy and app-builds lanes out of its needs, a failure
in one of those lanes fails the whole CI run even though Required CI passed.
The source's CI therefore counts as successful when the run succeeded, or when
its `Required CI` job succeeded and every job that did not succeed belongs to
one of those reporting lanes (`tool/ci/required_ci_floor.mjs`). Marketing
validation, exact-source captures, the main lineage and the live-release order
are checked exactly as before.

The floor ends once main stays green for a week (owner decision, 14 Nov 2026):
every completed main push and nightly CI run for 7 days concluded success,
reporting lanes included, with at least 6 nightly runs in that window. A run
whose only failures were the macOS goldens or the capture render, with the
`Required CI` job that fails because of them, does not restart the week, and a
"Main CI is red" issue that owes only those jobs does not hold it (owner
decision, 22 Nov 2026): those failures block mobile releases instead, through
the "Golden or capture failure" issue. The
Main CI alert workflow checks this after each green main run
(`decideFloorExit` in `tool/ci/main_red_alert.mjs`) and opens one issue,
"Main CI green for 7 days: reporting lanes can block again", listing the
restore steps: put the lanes back in `Required CI`'s needs, empty its
`$reporting` list and `REPORTING_LANES`, and update this paragraph.

Recovery:

- **A train failed in validation.** Later trains skip that head
  (`website_validation_failed`) until main moves on or someone re-runs that CI
  run.
- **A preview or promotion failed.** Fix forward. The next train plans main's
  head again. To release a specific commit by hand, dispatch
  `Next Website Preview` with `source_sha`. Then dispatch
  `Next Website Promotion` with that preview's run id.
- **A release failed its post-deploy checks.** See the next section. The
  promotion opens or comments on the issue "Website release failed its
  post-deploy checks", which says whether live was rolled back.
- **Hold releases.** Add a required reviewer to the `prod` environment. Trains
  then wait at the gate.

#### Post-deploy checks and automatic rollback

Owner decision, 15 Nov 2026 (audit recommendation 8, website half).

`Next Website Promotion` preserves the live Hosting version before it changes
anything (`hostingState.mjs snapshot`, `rollback.json`). It then clones the
tested version to live and runs two checks:

- **The expected release is served.** `liveOriginCheck.mjs --release` requires
  the Firebase origin's `/api/public-catalog` to answer 200, uncached, with
  `X-Catch-Release` naming the released commit. It also requires the origin's
  `/` to redirect to the public domain, and the edge to answer.
- **The key pages render.** `rollbackDecision.mjs pages` reads `/`, `/explore/`,
  `/host/`, `/privacy/` and `/api/public-catalog` from the Cloud Run revision
  live Hosting pins. Each must answer 200 as the released commit; pages need a
  heading and the catalog needs a listings array. It checks no copy, so it
  works for any release. Runners can't read live pages any other way:
  Cloudflare answers them with 403 (#1272), and the Firebase host redirects
  every page except `/api/`. The runtime serves public pages only for Catch
  hosts, so the check sends the `X-Forwarded-Host` form Hosting uses for a
  production preview channel, which gets no canonical redirect.

`deployed/prod-website` moves only after both checks pass.

If either check fails, or the clone step fails after it started, the
promotion decides what to do (`decideRollback` in
`website/scripts/next/rollbackDecision.mjs`). It rolls back only when every
guard holds:

- Live serves this promotion's candidate. If live still serves the previous
  version, nothing changed. If it serves anything else, the promotion leaves
  it alone and reports.
- The target is exactly the version preserved before this promotion, and the
  Cloud Run revision it pins is still tagged.
- That revision serves the commit `deployed/prod-website` names. The tag moves
  only after a release passes its live checks, so a release that failed them
  is never a rollback target.
- The repository variable `WEBSITE_AUTO_ROLLBACK` is `on`.

The rollback re-clones the preserved version to live, inside the promotion
run that is already releasing. It is not a new release decision and needs no
separate approval. It runs at most once per run. It checks again that live
still serves the failed candidate, clones once, then verifies that live serves
the restored commit (the same two checks). A failed verification is never
retried: the run fails and the issue says manual action is needed. A manual
re-run of the promotion is a new attempt by a person.

The promotion run fails whenever the checks fail, rolled back or not, so the
train run fails too. The issue gives the failing check's output, the failed
and previous releases (commit and Hosting version), and whether live was
rolled back, would have been, or why not. It stays open for a person to close.

**The switch is the owner's call.** `WEBSITE_AUTO_ROLLBACK` ships unset, which
means report only: the checks and the decision run, the run fails, and the
issue names the release it would have restored, but live keeps the failed
release. To turn rollback on, set the repository variable
`WEBSITE_AUTO_ROLLBACK` to `on` (Settings → Secrets and variables → Actions →
Variables). Any other value reports only. There is no dev train:
the train releases only production, so the switch guards production directly.
This adds no environment protection, reviewer or ruleset.

**Known limitation: a rolled-back site starts cold.** The rollback restores
Hosting only. The restored release's tagged revision serves again, but the
service's one warm instance (`--min 1`) stays on the newer revision, which
still receives the service's own traffic. The first visits after a rollback
wait for a cold start until the next promotion. Shifting service traffic back
too is a possible follow-up for the owner to decide.

### Website rollback to the static Vite build

`catchdates.com` has served the Next runtime since 20 October 2026. Fix forward
through the release train when you can. Roll back to the static Vite build only
when the Next runtime is failing and a fix cannot be released quickly. The owner
decides; it changes production traffic. Run it from a shell signed in to
`firebase` and `gcloud` with production Hosting rights.

1. Find the newest static version that live Hosting has served. This lists
   only finalized versions without the `catch-website-next` catch-all; on
   25 October 2026 it was `95ea758d07cb4ac2`, released 20 October:

   ```sh
   curl -s -H "Authorization: Bearer $(gcloud auth print-access-token)" \
     -H "x-goog-user-project: catch-dating-app-64e51" \
     "https://firebasehosting.googleapis.com/v1beta1/sites/catch-dating-app-64e51/channels/live/releases?pageSize=100" |
     jq -r '[.releases[] | select(.version.status == "FINALIZED" and all(.version.config.rewrites[]?; .run.serviceId != "catch-website-next"))][0] | "\(.version.name | split("/") | last) \(.releaseTime)"'
   ```

   That version carries its own build-time organiser and event snapshot. A
   listing withdrawn after its release date reappears on the static pages, so
   check withdrawals since then before choosing it.
2. Clone it to live:
   `firebase hosting:clone catch-dating-app-64e51@<version> catch-dating-app-64e51:live --project catch-dating-app-64e51`.
3. Verify: `curl -sI https://catchdates.com/` has no `x-catch-release` header,
   the page source has no `/_next/static/`, and
   `node website/scripts/probeProduction.mjs --json` passes when run from your
   own machine. `Website Production Observability` fails while the site is
   rolled back, because the static site carries no release header.
4. Hold the train. Add a required reviewer to the `prod` environment and
   reject `Website Release` approvals while rolled back, because a promotion
   moves live back to Next.
5. Refresh the static build. The `Marketing Website` promoter only skips
   while Next owns live, so the next website-relevant merge deploys a current
   Vite build. It needs a green package build; check the latest run first.
6. Stop paying for the idle warm instance:
   `gcloud run services update catch-website-next --project catch-dating-app-64e51 --region asia-south1 --min default`.
   The next promotion sets it back to one.

To return to Next, remove that reviewer (or approve the next `Website Release`
train) once the fix is on main. To roll back to the previous Next release instead, clone the version in
that promotion run's `rollback.json` artifact the same way (step 2). The warm
instance stays with the newest Cloud Run revision, not the older pinned one.

## Exact-Artifact Promotion And Resume

Validation and deployment are separate trust decisions. A green CI run proves
the source and checks that ran in that job; it does not prove that bytes rebuilt
later by a deployment job are identical. Delivery paths should therefore build
once and promote the producing run's verified artifact whenever the target
supports artifact promotion.

The reusable delivery contract binds:

- the full 40-character source commit SHA;
- the producing CI run identifier and attempt;
- artifact basename, byte length, and SHA-256 digest; and
- the ordered stages permitted for that artifact.

Before using deployment credentials or mutating remote state, a consuming job
must receive the expected source SHA, run id, and run attempt from trusted queue
selection or explicit recovery input, download the artifact plus provenance
manifest, and verify every binding. A source mismatch, run mismatch, attempt
mismatch, changed size, or digest mismatch fails closed. A successful upstream
run by itself is not artifact identity.

Multi-stage delivery uses an ephemeral checkpoint bound to the provenance
manifest digest, source SHA, source run and attempt, artifact digest, and an
immutable target scope, which includes the environment, so a dev checkpoint
cannot authorize production. Checkpoints form an
ordered prefix of the manifest's stages. A stage is complete only after its
documented remote postcondition passes. On retry, the consumer verifies the
same artifact and checkpoint binding, identifies the first incomplete stage,
and resumes there. It cannot skip ahead; replay of an already-passed stage is
idempotent and does not rewrite prior proof.

Provenance, checkpoints and recovery authorizations are CI or bounded recovery
artifacts, not tracked repository state. Writes must be atomic so interruption
cannot publish partial proof.

Resume is not rollback. Resume continues promotion of the same verified bytes.
Rollback follows the target-specific instructions in this runbook and may use
a prior verified artifact, a compensating configuration change, or a
roll-forward. Partial remote state must be reported explicitly; no generic
delivery helper may claim it reversed a deployment merely because a command
failed.

The shared delivery primitive verifies identity, integrity, order, and resume
state. Each release owner still supplies environment readiness, credentials,
approval, concurrency, stage postconditions, smoke tests, and mutation policy.
Production permission is never inferred from a valid digest. The Firebase
backend no longer uses this contract: `Deploy backend` deploys an exact
commit (see Deploy Backend). Admin and Marketing Hosting consume it through
`_web-hosting-build.yml` and `_web-hosting-promote.yml`. Mobile releases do not
use it either: `Mobile Beta` builds and uploads in one job and records a GitHub
build attestation (see [Mobile releases](#mobile-releases)).

## Release Setup Evidence Snapshot

Current setup/build/signing/distribution verdict: local builds and the native
signing contract are healthy. On 2026-07-15 ephemeral runners without a
reusable development private key had accumulated one unusable API-created
Apple certificate per run; nineteen verified-unused development certificates
were revoked, the three working human Development/Distribution/Developer ID
identities were preserved, and dedicated CI certificate `7P698XNLRP` was
installed in `prod-mobile`. `Mobile Beta` imports that identity: run
`40975670519` uploaded both iOS apps to TestFlight, and run `40943509998`
uploaded Host Android to Play internal. Mobile store distribution still needs
external product-release evidence: install proof for both roles, the Consumer
Play app record, and Play signing-fingerprint, install, and launch proof.

Verified setup state:

- Web builds, Android signed APK/AAB creation, iOS App Store IPA export, and
  macOS release builds have passed in the current release setup evidence.
- Android upload-key SHA-1/SHA-256 fingerprints are registered on Firebase for
  the currently verified consumer and host upload artifacts.
- Firebase App Check provider configs and enforcement are verified for the
  consumer Android, iOS/macOS, and web registrations plus the 2026-06-10 host
  Android, iOS, and web registrations. Host Android uses Play Integrity, host
  iOS uses App Attest, and host web uses reCAPTCHA Enterprise across dev
  and prod.
- Apple Developer App ID `Catch Host` / `com.catchdates.host` is registered
  under team `2HQBK4UMUT` with App Attest, Associated Domains, HealthKit, and
  Push Notifications enabled. App Store Connect app `Catch Host` exists as app
  id `6778927317`, SKU `catch-host-ios`, primary language English (U.S.), iOS
  platform, and Full Access user access. The native Host product deliberately
  signs without HealthKit and Associated Domains even if those capabilities
  remain enabled on the Developer portal record.
- Direct macOS distribution is Developer ID signed, timestamped, notarized,
  stapled, and Gatekeeper accepted.
- Consumer TestFlight upload/install/launch and iOS Maps behavior have legacy
  Xcode Cloud proof. `Mobile Beta` now uploads both roles; install/launch proof
  of those builds remains pending for each role.

Still outside this setup verdict:

- Android real-device smoke testing remains hardware-gated until an authorized
  Android phone is connected.
- macOS phone-auth runtime behavior is intentionally deferred because Firebase
  Auth `verifyPhoneNumber()` is unavailable on macOS.
- Play internal testing, store metadata, privacy/data-safety forms,
  screenshots, legal/support URLs, and production Crashlytics/Analytics
  dashboard validation remain release-management/product tasks.
- App Store Connect currently displays an updated Apple Developer Program
  License Agreement notice. The Account Holder should accept it before treating
  host TestFlight uploads or store submissions as release-ready if Apple blocks
  either action.
- Play app-signing certificate fingerprints still need to be added to Firebase
  after Play Console enrollment. Local upload-key fingerprints are already
  registered.
- Mac App Store distribution has not been validated. Direct Developer ID
  distribution is validated.

## App Version And Force-Update Gate

Every store release candidate that may be enforced through Remote Config must
increment the `pubspec.yaml` build number. The marketing version can stay stable
when the release is compatibility or migration focused, but the build number
must still move so Firebase Remote Config can target old binaries precisely.

Current release candidate:

```text
version: 1.0.1+3
```

Flutter maps this to:

- Android `versionCode`: `3`
- iOS `CFBundleVersion`: `3`
- macOS `CFBundleVersion`: `3`

After the compatible binary is available to users, raise only the platform keys
for platforms included in that release:

```text
min_build_ios = 2
min_build_android = 2
min_build_macos = 2
```

### Marketing version on iOS betas

The pubspec marketing version is a floor for iOS betas, not a promise.
TestFlight refuses a build whose marketing version Apple has already approved,
or that is no higher than the last approved one ("must contain a higher
version than that of the previously approved version", "Invalid Pre-Release
Train"). Before building, the iOS beta lane reads every iOS version of the app
in App Store Connect. When one is waiting for or in review, approved, pending
release or live (including replaced and removed ones) at or above the pubspec
version, the lane builds the next patch version after the highest of them:
pubspec `1.0.7` with `1.0.7` live builds `1.0.8`; with `1.0.8` also in review
it builds `1.0.9`. Rejected and in-preparation versions stay open and do not
count. The job summary's "Marketing version" line says which version the
build used and why. Logic and tests: `fastlane/lib/beta_version.rb`,
`ruby fastlane/test/beta_version_test.rb` (part of `platform:app-targets`).

The iOS release lane submits the version the TestFlight build carries, read
from App Store Connect, so a build that moved past the pubspec still releases
under its own version; the lane logs when that differs from the pubspec.

When a beta moved past the pubspec, `Mobile Beta` opens (or updates) one
issue per app, "Mobile Beta: <app> pubspec version is behind App Store
Connect", asking for a PR that sets the app's `pubspec.yaml` to the version
the beta used and updates its `release_notes.txt`. Until that merges, Android
builds keep the old versionName and the store listing lanes default to the old
version. The issue closes on the first iOS beta whose pubspec version is ahead
of App Store Connect again. The workflow cannot open the PR itself: the
repository does not let Actions create pull requests, and a pull request made
with the Actions token would start no CI. Host failed every nightly for days
after 1.0.6 and again after 1.0.7 were approved, until #2549 and #2914 bumped
the pubspec by hand (17 Dec 2026).

Keep `min_version` broad unless the release intentionally changes the public
marketing version. Use the platform build gates for schema/API compatibility
work because they are less ambiguous than semantic version strings.

For storage/API migrations:

1. Deploy backend support that can tolerate both old and new clients.
2. Ship the client release with dual-read/dual-write support.
3. Wait until the released build is actually available through the relevant
   store or distribution channel.
4. Raise the Remote Config `min_build_*` value for released platforms.
5. Rerun the migration-specific parity gate and record the prod evidence before
   cleanup.
6. Cut over backend triggers or remove legacy write support only after the
   parity gate passes with the force-update gate in place.

Remote Config shortens the compatibility window, but it does not eliminate it
at release time. A client can start offline, fetch can fail, and store rollout
timing can lag. Keep legacy-compatible reads/writes until the explicit parity
and force-update cutover step is complete.

The `swipes` to `profileDecisions` migration is already complete: dev and prod
cleanup finished on 2026-05-26, and the one-time migration tools were
retired on 2026-06-02.

The checked-in baseline template is `firebase/remote_config.template.json`.
Its default values are deliberately non-blocking. Use it to seed a project or
recover missing parameters, then raise `min_build_*` only as a deliberate
release action after the compatible binary is available.

### Retired Host release gates: live hold

Current Host builds no longer read `host_private_event_setup_enabled`,
`host_progressive_event_defaults_enabled` or `host_wedding_phone_import_enabled`.
Host builds released before their removal, including Host 1.0.1 (build
202610200000357901), still read them with a bundled default of `false`.

- Prod's live Remote Config keeps all three at `true` until every Catch Host
  build that predates the removal is retired: no longer distributed and blocked
  by the `host_min_build_*` force-update floors.
- Until then, nobody deletes these keys by hand or publishes the checked-in
  template to prod. A template publish replaces the whole live template, so it
  would remove them and switch the features off for those installs. It would
  also reset any raised `min_build_*` floors.
- `tool/firebase/environment_difference_policy.json` records the hold.
  `node tool/firebase/report_environment_parity.mjs --surfaces remote-config`
  lists the keys as retired gates still live for old builds and reports
  `RETIRED-HOLD-BROKEN` if one is changed or removed.
- The server-only `CATCH_*_READY` keys need no client hold: no app build reads
  them. Delete them only after the Functions build that stopped reading them is
  live in prod.

Production release builds throttle Remote Config fetches to a one-hour minimum
interval. Debug builds, emulator builds, and non-production environments keep a
zero interval so config changes are easy to validate during QA.

## Pre-Deploy Checklist

- Review `git diff --stat` and confirm the dirty tree is the intended release
  candidate.
- Run code generation if generated Dart or Firestore TS types are stale.
- Run `./tool/check_data_contract.sh`.
- Run focused Flutter analysis/tests for touched surfaces.
- Run `npm --prefix functions run lint`.
- Run `npm --prefix functions test`.
- Run Firestore rules tests through the emulator:
  `firebase emulators:exec --project demo-catch-rules --only firestore,storage "npm --prefix functions run test:rules"`.
- Make the beta data strategy explicit: reset demo data or validate migration
  tooling before production users depend on the new schema.
- Confirm Remote Config force-update values are planned but not raised until a
  compatible app build is available.

## One-Time Environment Setup

Before rules or Functions depend on them, each Firebase/GCP environment needs:

- Cloud Vision API enabled for photo moderation.
- `config/cities` Firestore document with `cityNames` and full city objects.
- Firestore TTL policies on `rateLimits.expiresAt` and, before enabling Cross
  Paths, `crossPathsSuggestionExposures.expiresAt`.
- Firebase Functions secrets for payment, maps/places, and any other
  environment-owned provider keys.
- Google Maps SDK/Places APIs enabled and key restrictions configured as
  described in `docs/location_stack_plan.md`.
- Firestore BigQuery export extensions installed where marketplace/event-success
  metrics should be queryable.
- Firebase Analytics linked to the intended Google Analytics property, web
  measurement IDs refreshed, GA4 BigQuery export enabled where needed, and
  DebugView evidence captured for the target app id.

### Payment Provider Setup TODO

Do not treat international paid events as launch-ready until these items are
complete for each target environment (`dev` and `prod`):

- [ ] Create environment-owned Stripe platform credentials. Keep test and live
  mode keys separate, and do not reuse another environment's secret key.
- [ ] Set the Stripe Functions secrets in each Firebase project:
  `STRIPE_SECRET_KEY` and `STRIPE_WEBHOOK_SECRET`.
  As of 2026-05-28, `dev` and `prod` have non-real placeholder
  values for both secrets so unrelated Functions deploys are not blocked by
  missing Stripe bindings. Replace those Secret Manager values with
  environment-owned Stripe credentials before enabling Stripe onboarding,
  checkout, or webhooks.
- [ ] Configure Stripe webhook endpoints per environment for the exported
  `stripeWebhook` HTTPS Function. Subscribe at minimum to Checkout Session
  completion and expiration events used by the backend booking flow, then copy
  the endpoint signing secret into `STRIPE_WEBHOOK_SECRET`.
- [ ] Confirm the Stripe Connect platform responsibilities before enabling
  host onboarding. The current backend creates Accounts v2 connected accounts,
  requests merchant card-payment capability, and uses destination Checkout
  Sessions with `transfer_data.destination` and `on_behalf_of`.
- [ ] Decide and configure the platform fee policy through
  `STRIPE_APPLICATION_FEE_BPS` per environment. Leave it at `0` only when
  Catch is intentionally not taking an application fee.
- [ ] Set production-safe redirect URLs for Stripe onboarding and checkout:
  `STRIPE_CONNECT_RETURN_URL`, `STRIPE_CONNECT_REFRESH_URL`,
  `STRIPE_CHECKOUT_SUCCESS_URL`, and `STRIPE_CHECKOUT_CANCEL_URL`. The checked-in
  code defaults point at `catchdates.com` and exist only so noninteractive
  Functions deploys keep working before Stripe launch. Review and override them
  before prod payment rollout.
- [ ] Create environment-owned Razorpay credentials before live INR payments.
  Current non-prod/prod state has reused test-mode Razorpay secrets; replace
  them with the intended `RAZORPAY_PUBLIC_KEY_ID` parameter and
  `RAZORPAY_KEY_SECRET` secret per
  Firebase project.
- [ ] Verify paid INR bookings, on the website and in the Consumer app, go
  through `managePublicEventCheckout` on the organizer's own connected
  Razorpay account when `eventAdmission` is `razorpayOAuth`. The checkout key
  is that connection's OAuth public token, never a Catch key. Catch's own
  native checkout (`createRazorpayOrder`, `verifyRazorpayPayment`) is retired;
  only refunds of old native payments remain. `RAZORPAY_KEY_SECRET` remains
  server-only and must never enter a client contract or artifact.
- [ ] Verify an organizer with no ready connection sees paid booking refused
  with the organizer-payments-not-ready message, and that Host Payouts shows
  Reconnect for a connection that cannot take payments.
- [ ] Only where a routing policy selects `razorpayRoute`: enable Razorpay Route
  for each target account and verify linked-account, stakeholder, Route
  product, bank settlement, and activation-status APIs with that
  environment's credentials. Host Payouts shows the Route payout form only
  then. A deployed callable and enabled secrets do not prove Route account
  approval.
- [ ] Smoke test India host setup with an organizer owner: verify Razorpay is
  recommended while Stripe remains available, KYC and bank fields are absent
  from Firestore, a failed retry continues the same linked account/product, and
  refresh moves pending/clarification/activated states into the matching Host UI.
- [x] Replace the temporary `RAZORPAY_WEBHOOK_SECRET` values before enabling
  real Razorpay webhooks. Done 2026-11-20: each project's single version is the
  secret its Catch-account webhook signs with (store it without a trailing
  newline; the Function signs the exact bytes).
- [ ] Merge the backend change and let `Deploy backend` deploy it, approving
  the prod run; do not use a local deploy for the normal rollout.
- [ ] Confirm packaged indexes reached `READY`, then confirm the Functions phase
  and its automatic callable-invoker sync passed before Firestore or Storage
  rules advanced.
- [ ] Smoke test the full paid-event matrix in the target environment:
  free booking, INR Razorpay checkout success/cancel/refund, non-INR Stripe host
  onboarding, non-INR Stripe checkout success/cancel/expiration webhook, payment
  history, booking count projections, waitlist/race-loss refund behavior, and
  host cancellation refund behavior.
- [ ] Record the smoke evidence in the release notes before enabling production
  host-created international paid events.

## Host Self-Serve Billing Go-Live

Every production step the owner must take before a new host can onboard, run
the free trial, connect Razorpay, sell paid events, and pay Catch, with nothing
bought inside the Host app. The code is in the self-serve billing PRs
(trial status, rolling cycles, tools-only, bill delivery, revoked Razorpay
access, store-safe Host app, web billing portal). None of these steps can be
done by code or an agent: each changes deployed configuration, a secret or a
provider account. Do them per environment, `dev` before `prod`, and record
the evidence in the release ticket.

### 1. Razorpay partner application (OAuth: hosts collect ticket money)

- [ ] In Razorpay → Partners → Applications → the Catch application, switch
  to **live** credentials once Razorpay approves the Technology Partnership
  (#1039, #1125).
- [ ] On the same application, "Manage Live Webhook" ("Manage Test Webhook"
  for dev): URL
  `https://asia-south1-<project>.cloudfunctions.net/organizerRazorpayPartnerWebhook`,
  event `account.app.authorization_revoked`, and a webhook secret (#1255).
  Enter the secret only in Razorpay and the script below, never in chat or a
  ticket.
- [ ] Store a new `FORM_RAZORPAY_PARTNER_CONFIG` version with
  `bash infra/scripts/store_razorpay_partner_secret.sh prod --live` (`dev`
  without `--live`). It asks for the client ID, client secret and the webhook
  secret above with hidden input and writes schema
  `catch.form-razorpay-partner/v2`
  (`docs/infrastructure_as_code.md#forms-payment-secrets`). The newest version
  is read at runtime (60 s cache); no deploy is needed. A v1 version (no
  `webhookSecret`) still works for OAuth and checkout, but the revocation
  webhook then answers 503.
- [ ] Confirm the OAuth redirect URI registered on the application is
  `https://asia-south1-<project>.cloudfunctions.net/organizerFormPaymentOauthCallback`.

### 2. Payment routing policy

- [ ] Admin → Settings → Payments → routing: set `eventAdmission`, `formFee`
  and `hostMembership` to `razorpayOAuth` in **live** mode, with a reason.
  Route (`razorpayRoute`) is not pursued (#1125); leave it unselected.
- [ ] Verify with a test organizer: Host app → Organizer → Payments → Connect
  Razorpay completes, the tile shows Connected, and a paid event's checkout key
  is the organizer's OAuth public token.

### 3. Commercial terms

- [ ] Admin → Settings → Payments → commercial terms: review the preview of the
  owner's 30 Oct decision (5% net of refunds, ₹10,000 cap per 30-day cycle
  before GST, 30-day trial from the first event, ₹5,000 tools-only fee, host
  bears gateway fees, `cycleAnchor: trialEnd`) and **save** it with a reason,
  creating `commercialTerms/platform`. Until then payments carry no terms
  snapshot, the trial reads "unconfigured" and cycle bills are not made.
- [ ] Check `moneySettings/platform` (Admin → Settings → Payments → money):
  `gstRegistered` stays **off** until Torana holds a GSTIN (#1088). Turning it
  on adds GST to new bills only; Razorpay Invoices then need tax lines before
  they are issued (a follow-up).

### 4. Catch's own Razorpay account (Catch is paid)

- [x] Catch's own keys per project, done 2026-11-20: `prod` uses Catch's
  **live** key and `dev` Catch's test-mode key (`RAZORPAY_PUBLIC_KEY_ID`
  parameter plus `RAZORPAY_KEY_SECRET`). Rotating a key means a new secret
  version, the parameter update, and a named redeploy of every Function that
  mounts the secret.
- [x] Invoices and Payment Links answer in live mode on Catch's account. Bills
  are Razorpay Invoices (payment link as fallback); tools-only purchases are
  payment links.
- [x] Webhooks on Catch's account, done 2026-11-20: live mode to the `prod`
  `razorpayWebhook` and test mode to the `dev` one, each with only
  `invoice.paid` and `payment_link.paid` (other events are acknowledged and
  ignored) and signed with that project's `RAZORPAY_WEBHOOK_SECRET`. A dev test
  payment link delivered `payment_link.paid` and the Function answered 200.
- [ ] Before real bills: the checkout brand name must read Catch. Razorpay's
  dashboard offers only the registered business or domain names, so this needs
  a Razorpay support request.
- [ ] Test mode first: send one bill, pay its invoice with a Razorpay test card,
  and confirm Admin → Money shows it paid; buy tools-only on the billing
  website, pay the link, and confirm the plan reads active.

### 5. Getting bills to hosts

- [ ] Create a Resend (or existing transactional email) API key for the bills
  sender, store it as a Secret Manager secret in the
  `catch.transactional-email-credential/v1` shape (`schema`, `provider:
  "resend"`, `accountId`, `apiKey`), and note its exact version resource.
- [ ] Write `billingNoticeSettings/platform`:
  `{schemaVersion: 1, email: {provider: "resend", accountId, from:
  "billing@notify.catchdates.com", credentialVersion: "projects/<project>/secrets/<name>/versions/<n>"},
  updatedAtMillis}`. Without it, bill emails are recorded `notConfigured` and
  only the push goes out.
- [ ] Verify the sender domain in Resend. Send one test bill to a test
  organizer whose owner has a verified email, and confirm the email (invoice
  link, amount, "No GST is charged"), the Host app push ("Catch bill issued",
  no amount) and `organizerBillNotices/{billId}_issued` reading `accepted` and
  `sent`.
- [ ] Owner decision: Catch→host WhatsApp is not active (`docs/host_product.md`);
  bills do not go by WhatsApp until its first purpose, sender and consent scope
  are decided.

### 6. Billing cycles and the switch from monthly bills

- [ ] Before the deploy that removes `generateOrganizerBillsMonthly`, confirm
  October 2026's calendar-month bills exist (Admin → Money → Bills → October).
  Cycle bills never count a payment before the end of an organizer's last month
  bill or 1 Nov 2026 IST, so nothing is billed twice.
- [ ] After deploy, confirm `generateOrganizerCycleBillsDaily` runs at 06:15
  IST and that the first cycle bills appear as "To send" under the month their
  cycle ends. Review and send them in Admin → Money; sending issues the invoice
  and the email.
- [ ] Each host's first two cycle bills that staff send are reviewed by hand
  ("Waits for staff" on the bill). From the third, a bill reads "Sends
  automatically {date}" and the next daily run issues and sends it. To stop
  that, hold the bill (Money → the bill → "Hold from sending automatically")
  or the organizer (its Money tab → "Hold bills from sending automatically").
  The deploy binds `RAZORPAY_KEY_SECRET` to `generateOrganizerCycleBillsDaily`,
  which now issues invoices.

### 7. Store-safe Host app

- [ ] Release a Host app build from a commit that includes the store-safe
  Payments screen (no prices, no Pay, no "Compare plans"). Keep the review
  notes in `docs/store/catch_host/review_notes.md` in step with App Store
  Connect.

### 8. Acceptance runs still missing (#1125)

These need real devices and test-mode merchants; record each with build,
environment and outcome:

- [ ] Host onboarding on iOS and Android: sign up, create the organizer,
  connect Razorpay (test), first event, trial status reads "Free trial · 30 days
  left" after the first event.
- [ ] Guest paid booking on iOS, Android and the website against a test
  organizer: success, cancel, refund; Razorpay dashboard shows the organizer as
  merchant.
- [ ] Revocation: in the test merchant's Razorpay dashboard, revoke the Catch
  app; the connection reads "Needs reconnecting" in the Host app, the owner gets
  the push, and a guest checkout says paid booking is unavailable with nothing
  charged. Reconnect restores checkout.
- [ ] Billing: a test organizer past its trial gets a cycle bill, the email and
  push, pays the invoice, and the bill reads Paid in Admin and the Host app.
- [ ] Tools-only: buy on the billing website, pay, confirm the next cycle bills
  ₹5,000 and no commission; cancel and confirm the following cycle is ticketing.
- [ ] Refund credit: after a test organizer's cycle bill is sent, refund part
  of one of its bookings in Razorpay test mode; the next cycle bill shows the
  refund credit in Admin, on the billing website and in the bill email, and
  the Host app says only "includes a refund credit".

## Firebase Backend Delivery Order

For backend/schema-affecting releases, deploy in this order per environment:

1. Firestore indexes, followed by an explicit wait until every packaged index is
   `READY`.
2. Functions, including callable-invoker synchronization.
3. Firestore rules.
4. Storage rules.

The impact plan may omit unaffected stages but cannot reorder the stages it
selects. Hosting and app releases are separate workflows, not a fifth backend
stage. Keep Functions ahead of tighter rules when a release moves writes behind
new callables, and keep indexes ahead of Functions that may immediately depend
on new queries. Do not use Remote Config as a schema migration tool; use it only
to block older app builds after the compatible build is available.

Wedding phone import remains held in production by
`canImportWeddingPhoneContacts`: both the work-page entry and direct route
access use this gate. Dev retains the native review flow for
validation. Remove the production hold only in a reviewed follow-on after:

1. `Deploy backend` proves the merged membership, guest-source authority and
   manifest-import Functions and Firestore rules in dev and production.
2. A synthetic wedding proves current work access, native-selected contact
   preview and request-bound commit/replay against the deployed contract,
   including the new source revision/hash fields and revoked-grant rejection.
3. The release owner accepts that exact backend compatibility evidence before
   enabling phone import in a production Host binary.

Production full backend deploys, data migrations or resets, provider
activation, and real contact/message operations require their own approval;
merging the held client does not authorize those actions. Callable reachability
alone does not prove the manifest-import wire contract is compatible.

The 2026-07-10 event-scoped Host inquiry change is a concrete two-phase case:
deploy the updated `startOrganizerHostConversation` Function and generated payload
contract before distributing the new client. The client contains a narrow
compatibility retry that removes `eventId` only when the older callable returns
the exact `eventId ... additional properties` validation diagnostic. That
fallback prevents a premature TestFlight build from breaking Message Host, but
it creates a General inquiry and therefore is rollout safety—not event-provenance
closure. Wrong-club and other new-backend validation failures are never retried.

Host event broadcasts completed their backend-first rollout in August 2026:

1. Merge and deploy `sendEventBroadcast`, its receipt schema, TTL field policy,
   indexes/rules, and callable IAM while
   the Host client affordance was still hidden.
2. Exercise dev and then production callable reachability. Confirm a
   missing-auth request reaches the Firebase callable adapter and returns a
   callable JSON rejection rather than 404, redirect, HTML/GFE, IAM denial, or
   5xx.
3. After that proof passed in production, the temporary client flag was
   removed. The Host beta lane in `fastlane/Fastfile` still runs the
manifest-driven live dependency check before Flutter/Xcode work and refuses
to build if the callable is not reachable. Broadcast visibility is now a
product capability, not a rollout flag.

Organizer follower-update delivery uses the same backend-first boundary, but
its durable retry scheduler is new and must be proved explicitly:

1. Deploy the follower-delivery schemas, TTL policy, index, Firestore rules,
   `createOrganizerPost`, the `hostSendSummaries` triggers, and
   `dispatchPendingOrganizerFollowerUpdates` before releasing the matching Host
   client.
2. In dev, then production, confirm the callable is reachable and
   the scheduler is `ACTIVE`; create one request-id-bound update against a test
   organizer with more than one follower page and prove the operation reaches a
   terminal state without duplicate Activity or push attempts.
3. Release the Host client only after the production callable and scheduler
   postconditions pass. The request id is intentionally required; there is no
   legacy-client fallback or duplicate compatibility path.

`./tool/deploy_firebase_targets.sh` deploys indexes and rules for
`Deploy backend` and runs its Functions postconditions; `Deploy backend`
deploys Functions itself, as codebases. For Functions the script is an
operator-only recovery helper. It plans selected targets in the
same index → Functions → Firestore-rules → Storage-rules order regardless of
the caller's CSV order. The logical `functions` target expands
deployment-eligible exports from `functions/src/index.ts` into explicit
`functions:<name>` targets. The executor promotes those exact targets in
sequential batches of ten with a short cooldown because Firebase CLI otherwise
fans out up to forty mutations,
which can exceed regional Cloud Functions mutation and temporary Cloud Run CPU
quotas for this repository's large function inventory. This
keeps legacy live Functions, such as old run/run-club callables, deployed until
a deliberate cleanup plan removes them. Exact `functions:<name>` requests use
the same Functions phase. Planner errors and empty or malformed target sets fail
before any deploy begins. After the Functions phase, packaged callable-invoker
helpers advertising scope protocol 1 receive the exact selected Function targets
via `--targets`. They filter the live v2 Function inventory to those targets and
synchronize `roles/run.invoker` only on their callable Cloud Run services before
continuing to rules. Historical packages without that protocol retain their
original full callable reconciliation; invoking the callable-invoker helper
directly without `--targets` also retains full reconciliation. The deploy
identity therefore needs permission to list Cloud Functions and get/set Cloud
Run IAM policies. `Deploy backend` additionally owns the deployed-commit
tag and the index-`READY` wait; invoking this helper directly is not normal
promotion.
Do not use a broad `firebase deploy --only functions --force` unless deleting
legacy Functions is the intended release action.
The helper passes extra Firebase arguments to every phase except `--force`
(or `-f`), which reaches only the exact `functions:<name>` batches. Firebase
needs it there when a target newly enables retry on failure; on
`firestore:indexes` the same flag would delete every live index missing from
`firestore.indexes.json`, so index, rules and Storage phases always deploy
without it. With `--force`, a non-exact Function batch is refused before any
mutation. When a batch fails because it lacks that acknowledgement, the helper
stops after the first attempt and asks for a re-run with `--force` instead of
spending its retries.

Typical commands:

```bash
./tool/deploy_firebase_targets.sh dev firestore:indexes,functions,firestore:rules,storage
./tool/deploy_firebase_targets.sh prod firestore:indexes,functions,firestore:rules,storage
```

Remote Config is intentionally separate from the standard backend deploy. Do
not publish to prod while the retired Host release gates are on hold; see
[Retired Host release gates: live hold](#retired-host-release-gates-live-hold).

```bash
./tool/firebase_with_env.sh dev deploy --only remoteconfig
./tool/firebase_with_env.sh prod deploy --only remoteconfig
```

Firebase Extensions (`firestore-bigquery-export` instances in `firebase.json`)
are separate from standard backend delivery. A source merge does not update an
installed instance. Review and apply only the intended instance's configuration;
then compare live parameters and version against the reviewed source. A blanket
Extensions deployment is not the organizer analytics migration procedure.

Firebase's [Extensions deprecation guidance](https://firebase.google.com/docs/extensions/faq-and-troubleshooting)
sets March 31, 2027 as the end of managed installation, reconfiguration,
upgrades and removal. Existing resources continue running, subject to their
underlying runtime support. The September 1, 2026 guidance still describes
installed-user migration tools as forthcoming. Keep active exports and their
history in place; assess the official self-managed replacement when its
installed-instance migration procedure is available. Before switching ownership,
verify trigger delivery, historical/latest-row parity, parameters, IAM and
rollback against the existing instances. Publisher SDK instructions alone do
not establish a safe migration for Catch's installed exports.

Host analytics uses BigQuery as its reporting source. Run the existing source
check before deployment or refresh:

```bash
node tool/run.mjs check analytics:check-host-bigquery
```

`analytics/sql/README.md` owns installation, refresh, explicit import and the
organizer column migration. Run the migration in each environment right after
the Deploy backend run that ships it, in the README's order: each deploy helper
with `--skip-refresh`, dry run first; then `--refresh-only --create-schedule`
so the existing schedule runs the organizer SQL; then install
`bq-host-organizers` before uninstalling `bq-host-clubs`. A view's existence
alone does not prove backfill. Preserve the existing schedule identities.
Deleting retired export tables or views is the owner's to run.

Use `--dry-run` when checking the deploy helpers. Their `--create-schedule`
option updates one existing display-name match, creates a schedule when no match
exists, and fails on duplicates. The migration instead requires updating the
known existing resource; an unexpected missing schedule needs investigation.

Verify current runtime state with:

```bash
node tool/analytics/host_analytics_live_status.mjs --env prod
```

This compares required tables/views, exact extension configuration, reviewed
scheduled SQL and callable Functions. Checked-in configuration and historical
installation notes cannot establish current runtime completion.

The required IAM is not optional. The Functions runtime service account needs
`roles/bigquery.jobUser` at project scope plus access to `catch_analytics`
because the public analytics callable inserts into
`catch_analytics.host_analytics_events` and the host/admin callables read
`catch_analytics.mart_host_event_daily` and `catch_analytics.mart_host_link_daily`.
The deployer or scheduled-query
identity needs `roles/bigquery.jobUser`, write access to `catch_analytics`, and
read access to `catch_marketplace_metrics` for Event Success scorecard joins.
The `bq-host-*` extension service accounts must retain write access to their
own export tables. `EXCLUDE_OLD_DATA=no` permits the export schema to retain
old record data; it does not backfill documents that existed before installation.
Use the explicit official importer after the relevant trigger and table family
are ready, then compare the latest export with fresh Firestore source. Follow
`analytics/sql/README.md` for the organizer column migration; it deploys only
`extensions:bq-host-organizers`, not every extension.

The standard deploy helper performs this sync automatically. Use the direct
command only for IAM recovery or auditing a previously deployed environment:

```bash
npm --prefix functions run sync:callable-invokers -- \
  catchdates-dev catch-dating-app-64e51
```

### Explore Event Discovery Rollout

When a release depends on direct event discovery, do the safe checks before any
write:

```bash
node tool/data/backfill_event_discovery_fields.mjs --env dev --summary-only
node tool/data/backfill_event_discovery_fields.mjs --env prod --summary-only
firebase firestore:indexes --project catchdates-dev --pretty
firebase firestore:indexes --project catch-dating-app-64e51 --pretty
```

Read-only index listings on 2026-05-26 showed dev and prod still had
only the legacy `events` indexes (`status/startTime` and `organizerId/startTime`).
Deploy `firestore:indexes` and wait for every discovery index to become
`READY` before enabling an app build that relies on the direct event query.

Let `Deploy backend` deploy indexes and then Functions before applying any
backfill. Apply the backfill only after the index stage reports `READY`, the
Functions stage passes, and the dry-run counts for that environment are
reviewed. The direct helper below is for bounded operator recovery only:

```bash
./tool/deploy_firebase_targets.sh dev firestore:indexes,functions
node tool/data/backfill_event_discovery_fields.mjs --env dev --apply
```

Repeat for prod. Production backfill requires `--allow-prod`.
After each environment, smoke test Explore with city, time, activity, distance,
map pin, saved-event, signed-up-event, hosted-event, and club-metadata cases.
In a release-like build with observability enabled, verify
`explore_event_opened` and `explore_map_event_selected` in Analytics DebugView.

When the admin Organizers and Events canonical directories depend on
token-backed search, dry-run and then apply the admin-search projection repairs
after Functions have been built from the matching code:

```bash
npm --prefix functions run build
node tool/data/backfill_organizer_admin_search.mjs --env dev --summary-only
node tool/data/backfill_organizer_admin_search.mjs --env prod --summary-only
node tool/data/backfill_organizer_admin_search.mjs --env dev --apply
node tool/data/backfill_event_admin_search.mjs --env dev --summary-only
node tool/data/backfill_event_admin_search.mjs --env prod --summary-only
node tool/data/backfill_event_admin_search.mjs --env dev --apply
```

Repeat for prod. Production apply requires `--allow-prod`.

Organizer supply capabilities are a callable-owned product-policy projection.
Its one-off legacy repair ran in production on 2026-07-27 and is retired;
wipe-and-reseed makes it moot. Deploy matching Functions before relying on the
projection. External-event publication/takedown must be smoke-tested through
the Admin dry-run-then-apply actions so the immutable receipt, organizer
ceiling, and outbound-only behavior are verified together.

### Retired swipe deck purge (one-off)

The owner decided in November 2026 to purge everything the retired swipe deck
stored. `tool/data/purge_deck_era_records.mjs` is the one-off tool, and it
runs through the `Deck-era purge` workflow described below. The deck-era rule lives in
`functions/src/matching/deckEraDecision.ts` and the tool loads it from the
Functions build. A `profileDecisions` document is deck-era when any of these
holds:

- it is a pass;
- it has any reaction field or a comment;
- it was created before 2026-11-12T12:50:04Z, when the deck was retired
  (`ec12ccadb`) and the first pick writer merged.

Only a like that matches none of these is a current Stay in touch pick.

The tool deletes the following, in this order, so a failed run finishes when
it runs again:

1. **Chats made by deck likes.** These are `matches` with conversationType
   `match` (or none) where both people liked each other and at least one of
   the likes is deck-era. For each one it deletes:
   - the chat's `participantSignalFacts` (matched by `matchId`);
   - both `notifications/{uid}/items/match_{matchId}` items;
   - every message in the chat;
   - the chat document.

   It keeps a chat when both likes are current picks. It keeps blocked chats
   untouched for safety review. It never deletes Cross Paths plans or Host
   inquiries.
2. **Deck-era like facts.** These are `outgoing_like`, `incoming_like` and
   `private_interest_*` facts in `participantSignalFacts`.
3. **`profileReaction_*` messages** left in chats it kept.
4. **The deck-era `profileDecisions` documents**, which takes every like
   comment with them.

Before applying anywhere:

- The owner confirmed in November 2026 that no data hold covers these
  collections, and that chats made by one deck like plus one current pick are
  deleted.
- The tool keeps no backup of deleted content, on purpose, so nothing deleted
  survives it. Firestore point-in-time recovery, where enabled, still keeps
  the old versions for its retention window.

**Run it through the workflow.** `.github/workflows/deck-era-purge.yml`
(Actions, "Deck-era purge") is the only way to run the purge against a real
environment. It is dispatch only, from main only, with two inputs:

- `environment`: `dev` or `prod`, default `dev`;
- `mode`: `dry-run` or `apply`, default `dry-run`.

The workflow runs in the chosen GitHub environment, so a prod run waits for
the `prod` environment approval. It signs in with that environment's deploy
identity through Workload Identity, with no key. It builds Functions so the
tool can load the deck-era rule, and runs the tool with `--summary-only`, so
the job summary holds counts only: no match ids, document paths or contacts.
On a prod apply it adds `--allow-prod`. On apply it uploads the deleted
`participantSignalFacts` and `matches` ids as the artifact
`deck-era-purge-manifest-<env>`, kept for one day, for the Storage and
BigQuery steps below.

```bash
gh workflow run deck-era-purge.yml --ref main -f environment=dev -f mode=dry-run
gh workflow run deck-era-purge.yml --ref main -f environment=dev -f mode=apply
gh workflow run deck-era-purge.yml --ref main -f environment=prod -f mode=dry-run
gh workflow run deck-era-purge.yml --ref main -f environment=prod -f mode=apply
```

The local CLI (`node tool/data/purge_deck_era_records.mjs --emulator`) is for
the emulator and fixtures only.

**Order: purge first, then the live-code change.** The change that makes
`onSwipeCreated` and `fetchSwipeCandidates` ignore deck-era decisions shipped
in a separate PR, after the prod purge.

- **Status.** The prod purge ran on 17 Nov 2026. It deleted 38 deck-era like
  facts and adjusted 16 counters, and found 0 deck-era decisions and 0 chats
  to delete. A re-check afterwards found 0 deck-era decisions, facts or
  chats. The live-code change then shipped in its own PR, after #1944.
- Purging first was safe with the Functions of the time. Once the deck
  documents are gone, nothing deck-era is left for them to count.
- Shipping the live change first would not have been safe. The new
  `fetchSwipeCandidates` stops hiding people a guest liked or passed in the
  deck. If that guest picks one of them before the purge, the pick fails: the
  old document still exists, and the rules allow create only.
- Old app builds can still write deck-shaped decisions until the follow-ups
  below land. So dispatch a dry run again after the live change deploys, and
  apply again if it finds anything. The tool is idempotent.

**Check the dry-run counts before applying:**

- `plain likes caught only by the timestamp` are plain likes that only the
  cutoff marks as deck-era. Expect them to be dated before the deck had
  reactions.
- Check the warning count. Unresolved facts and chats of unknown origin are
  kept and reported, never guessed at. The warnings themselves contain
  document paths, so they never go in the job summary; the counts are what the
  owner reviews.
- Note the chat counts. Deleting a chat ends the conversation for both
  people.

**Apply** dev first, then prod. After an apply, the tool plans again and
prints the result in the same summary. Expect zero deck-era decisions, zero
deck-era like facts and zero chats left to delete.

**Delete chat images from Storage.** Download the apply run's manifest
artifact within a day:

```bash
gh run download <run-id> -n deck-era-purge-manifest-<env> -D build/deck-purge/<env>
```

Each `{"collection":"matches","document_id":"<matchId>"}` line is a deleted
chat whose images live under `matches/<matchId>/images/`. The bucket is the
`storageBucket` in `lib/firebase_options_<env>.dart`. For prod:

```bash
jq -r 'select(.collection == "matches") | .document_id' build/deck-purge/prod/manifest.ndjson |
  while read -r id; do
    gcloud storage rm --recursive "gs://catch-dating-app-64e51.firebasestorage.app/matches/$id/images/" || true
  done
```

A chat with no images returns "No URLs matched"; that is not an error here.

**Remove the BigQuery rows (ops SQL).** The Firestore export extensions keep
every past version of `participantSignalFacts` and `matches` in their
`_raw_changelog` tables. Those versions include `peerUid`, and for chats, both
participants. The repo's BigQuery tooling is `bq` scripts, and the extension
owns these tables. So this is reviewed SQL, run by hand, not part of the
tool.

Run it at least 90 minutes after the Firestore apply. Until then the delete
rows the extension streams sit in the streaming buffer, and DML that touches
them fails. Use the manifest artifact from the apply run, with `PROJECT` set
to the environment's project id and `--location=asia-south1`.

```bash
bq --project_id="$PROJECT" --location=asia-south1 load --replace \
  --source_format=NEWLINE_DELIMITED_JSON \
  catch_marketplace_metrics.deck_era_purge_manifest \
  build/deck-purge/prod/manifest.ndjson collection:STRING,document_id:STRING
```

Dry run. Expect the row counts to cover every manifest id that was ever
exported:

```sql
SELECT 'participant_signal_facts' AS source, COUNT(*) AS changelog_rows,
  COUNT(DISTINCT document_id) AS documents
FROM `PROJECT.catch_marketplace_metrics.participant_signal_facts_raw_changelog`
WHERE document_id IN (
  SELECT document_id FROM `PROJECT.catch_marketplace_metrics.deck_era_purge_manifest`
  WHERE collection = 'participantSignalFacts')
UNION ALL
SELECT 'matches', COUNT(*), COUNT(DISTINCT document_id)
FROM `PROJECT.catch_analytics.matches_raw_changelog`
WHERE document_id IN (
  SELECT document_id FROM `PROJECT.catch_marketplace_metrics.deck_era_purge_manifest`
  WHERE collection = 'matches');
```

Validate the deletes with `bq query --dry_run --use_legacy_sql=false`, then
run them:

```sql
DELETE FROM `PROJECT.catch_marketplace_metrics.participant_signal_facts_raw_changelog`
WHERE document_id IN (
  SELECT document_id FROM `PROJECT.catch_marketplace_metrics.deck_era_purge_manifest`
  WHERE collection = 'participantSignalFacts');

DELETE FROM `PROJECT.catch_analytics.matches_raw_changelog`
WHERE document_id IN (
  SELECT document_id FROM `PROJECT.catch_marketplace_metrics.deck_era_purge_manifest`
  WHERE collection = 'matches');
```

Rerun the count query and expect zero. Then drop
`catch_marketplace_metrics.deck_era_purge_manifest`, and refresh the marts so
the daily aggregates drop the deck likes and chats:

```bash
tool/analytics/deploy_user_analytics_bigquery.sh <env> --refresh-only
tool/analytics/deploy_host_analytics_bigquery.sh <env> --refresh-only
```

BigQuery keeps deleted rows for its time-travel and fail-safe windows (7 days
each by default) before they are gone for good.

Firestore `eventSuccessScorecards` for past events keep aggregate counts until
they are next refreshed.

The `matches` and `participantMetricCounters` exports were removed because
nothing reads them (FIX-5, #2447); the `participantMetricCounters` collection
itself was removed later (FIX-14, #2450). Once the owner uninstalls `bq-host-matches`
and drops `catch_analytics.matches_raw_changelog`, every exported chat row is
gone, deck-era ones included, and the `matches` statements above no longer
apply. The `Deck-era purge` workflow's `bigquery` mode cleans only the signal
facts changelog; it accepts and ignores the manifest's `matches` ids.

**Follow-ups.** Today's rules still accept deck-shaped decisions (passes,
reaction fields, comments) from old app builds. Pick one of these:

- **Tighten the rules.** This is not a rules-only change, because
  `tool/contracts/check_firestore_rules_semantics.mjs` pins
  `hasValidSwipeCreate` to the stored `swipes.schema.json` fields. So it
  belongs in a change that also removes `pass` and the reaction fields from
  `contracts/firestore/swipes.schema.json`, the `profileDecisions` operation
  in `tool/contracts/firestore_contract/collections/`, the Dart `Swipe` model and the
  rules tests. Ship it after the prod purge, so stored documents still
  validate until then.
- **Raise `min_build_*`** in Remote Config to the first released build without
  the deck, the one carrying `ec12ccadb`. Follow the force-update steps above.

Until one of them lands, the Functions ignore new deck-shaped decisions, and
rerunning the dry run shows any that accumulate. Publish the privacy-policy
wording that says this data was deleted only after the prod purge, Storage and
BigQuery steps are all done.

### Organiser takedown

When an organiser asks to be removed (or a trademark, copyright, privacy,
court-order or impersonation request requires it), Catch preserves the
records, deletes them from every live store, and blocks re-listing. The tool
is `tool/data/organizer_takedown.mjs`; it runs through the dispatch-only
`Organiser takedown` workflow (`.github/workflows/organizer-takedown.yml`).
The registry it writes is described in
[data contracts](data_contracts.md#listing-suppressions); the bucket in
[infrastructure as code](infrastructure_as_code.md#takedown-preservation-bucket).

**Nothing about the organiser goes into GitHub.** This repository is public:
Actions inputs, logs, step summaries and artifacts are readable by anyone.
Never put an organiser name, handle, slug, URL or document id in a workflow
input, issue, PR, commit or chat that is pasted into one. Every case has an
opaque id, `TD-` and four digits (for example `TD-0001`), which is the only
thing the workflow takes. Organiser ids can contain the name (older slug-style
ids such as `<name>-run-club-<city>`), so they count as identifying too. The
tool prints counts only; manifests and snapshots go to the restricted bucket,
never to an artifact.

#### Before the first production run (one-time)

1. **Create the HMAC key** in dev and prod **before deploying the
   Functions that bind it** (the deploy parity check refuses a deploy whose
   bound secret does not exist). Generate the value on the owner's machine and
   never print it:

   ```bash
   for project in catchdates-dev catch-dating-app-64e51; do
     openssl rand -base64 48 | tr -d '\n' |
       gcloud secrets create LISTING_SUPPRESSION_HMAC_KEY --project="$project" \
         --replication-policy=automatic --data-file=-
   done
   ```

   The Functions deploy grants the runtime identity access to the version it
   binds. Do not rotate this key: every stored hash is computed under it, so a
   rotation must first rehash every case from its case file while the case
   files are still held. Keep a sealed offline copy with the owner.
2. **Rerun `infra/bootstrap/bootstrap.sh`** once so the Terraform plan and
   apply roles carry the bucket permissions, then let `infra-plan` and
   `infra-apply` create `catchdates-dev-takedown-preservation` and
   `catch-dating-app-64e51-takedown-preservation` with the deploy identity's
   object create and read grants.
3. **Grant the deploy identity what the tool needs.** Nothing in this
   repository grants these; an owner adds them, scoped as tightly as GCP
   allows, and may remove the BigQuery ones after the case:
   - `roles/secretmanager.secretAccessor` on `LISTING_SUPPRESSION_HMAC_KEY`
     only (suppress and verify hash with it), to
     `github-actions-deploy@<project>.iam.gserviceaccount.com`;
   - Firestore read, write and delete (`roles/datastore.user`), which the
     deploy identity already used for the deck-era purge;
   - on the app Storage bucket (`<project>.firebasestorage.app`): object list,
     get and delete (`roles/storage.objectAdmin` on that bucket, or a custom
     role with `storage.objects.list/get/delete`);
   - BigQuery: `roles/bigquery.jobUser` on the project, and
     `roles/bigquery.dataEditor` on exactly these tables:
     `catch_analytics.organizers_raw_changelog`, `events_raw_changelog`,
     `reviews_raw_changelog`, `saved_events_raw_changelog`,
     `event_bookings_raw_changelog`, `event_participations_raw_changelog`
     (rows written before the 22 Nov 2026 export move),
     `event_invite_links_raw_changelog`,
     `organizer_growth_events`, `host_analytics_events`, and
     `catch_marketplace_metrics.event_success_scorecards_raw_changelog`; plus
     what the host mart refresh
     (`tool/analytics/deploy_host_analytics_bigquery.sh --refresh-only`)
     already needs on the mart tables.
4. **Check the `prod-takedown` GitHub environment requires a reviewer** and
   allows only `main`. Every prod mode first waits there in a credential-free
   `approve` job; the takedown job then signs in through `prod`, which stays
   approval-free so releases and deploys are not held. GitHub creates an
   environment unprotected on first use, so create `prod-takedown` with its
   reviewer before any prod run, and confirm a run waits there before relying
   on it.

#### Writing the case file

The owner writes the case file from their own machine, never from CI, to
`gs://<project>-takedown-preservation/cases/<caseId>/case.json`. It is the
case record (what was requested, by whom, when, on what basis) and the list
of what the case covers. Example with fictional values:

```json
{
  "schemaVersion": 1,
  "caseId": "TD-0001",
  "requestType": "removeAndDoNotList",
  "receivedAt": "2026-11-01T09:00:00Z",
  "reviewAt": null,
  "record": {
    "requestedBy": "The organiser, by email to support",
    "requested": "Remove the listing, preserve then delete, do not list again",
    "legalBasis": "Organiser request; see the counsel file"
  },
  "targets": {
    "organizerIds": ["<organizer document id>"],
    "names": ["Example Trail Runners", "Example Runs"],
    "handles": ["@exampletrailrunners"],
    "domains": ["example-trail.example"],
    "urls": ["https://lu.ma/example-trail"],
    "slugs": ["example-trail-runners"],
    "supplyIntakeRequestIds": []
  }
}
```

```bash
gcloud storage cp case.json gs://catch-dating-app-64e51-takedown-preservation/cases/TD-0001/case.json
```

`requestType` is one of `removeAndDoNotList`, `trademark`, `copyright`,
`privacy`, `courtOrder` or `impersonation`; it becomes the suppression's
reason. `reviewAt` defaults to three years after the suppression is written.
`record` is free-form and never read by the tool. The bucket's retention
policy refuses overwrites, so a correction is a new file, `case-01.json`,
`case-02.json` and so on; the tool reads the highest number.

What the tool matches: organisers by the listed ids, exact Instagram handle
and slug lookups, and any organiser that shares a link, id or slug key with
the case (an organiser that shares only a name is counted, never included:
add its id if it belongs). Supply Intake requests approved as, or targeting,
a case organiser, or whose seed name, links or handles match the case.

#### Running it

Dispatch from `main`, one mode at a time, reading each summary before the
next. Dev first when the case exists there.

```bash
gh workflow run organizer-takedown.yml --ref main -f environment=prod -f mode=plan -f case_id=TD-0001
gh workflow run organizer-takedown.yml --ref main -f environment=prod -f mode=preserve -f case_id=TD-0001
gh workflow run organizer-takedown.yml --ref main -f environment=prod -f mode=suppress -f case_id=TD-0001
gh workflow run organizer-takedown.yml --ref main -f environment=prod -f mode=apply -f case_id=TD-0001
gh workflow run organizer-takedown.yml --ref main -f environment=prod -f mode=verify -f case_id=TD-0001
# At least 90 minutes after apply:
gh workflow run organizer-takedown.yml --ref main -f environment=prod -f mode=bigquery -f case_id=TD-0001
gh workflow run organizer-takedown.yml --ref main -f environment=prod -f mode=verify -f case_id=TD-0001
```

1. **plan** (dry run) prints counts per store and disposition: `delete`,
   `redact` (admin audit logs keep the action and lose the target), and
   `retain_*` (money records, safety reports, the support conversation that
   is the legal record of the request, and the Sales privacy fence). It also
   counts peers' recommendation rails, Storage objects, name-only organiser
   matches and stores it could not scan. Any scan error stops preserve and
   apply.
2. **preserve** copies every planned document with its subcollections, every
   peer page it will patch and every Storage object to
   `cases/<caseId>/preserve/<time>/` (`firestore.ndjson`, `storage/…`) with a
   `manifest.json` holding a SHA-256 for each record, object and file. Record
   the manifest's SHA-256 (from the bucket, not the log) on the case.
3. **suppress** writes `listingSuppressions/<caseId>` with keyed hashes of
   the case targets plus the names, handles, links and slugs preserve read
   from the organisers. From then on Supply Intake refuses the organiser and
   listing approval refuses its listings. Run it before apply so nothing can
   be re-nominated in between.
4. **apply** refuses unless the latest preserve covers every record it would
   delete or redact. It patches peers' rails, redacts audit logs, deletes
   children before parents and the organisers last, deletes the Storage
   snapshots and images, writes `cases/<caseId>/apply/<time>.json`, and plans
   again. The deletes fire the derived rebuilds: public pages, event pages and
   city plans (page triggers), `publicOrganizers` and Algolia (organizer
   triggers); matching admin inbox items are deleted directly, and the
   nightly reconcile settles the rest. A rerun is safe and finds nothing.
5. **verify** fails unless nothing is left to delete, redact or patch, no
   Storage object remains, no city plan names a case organiser, the
   suppression is active and covers every key, and (in prod) every preserved
   public path answers 404 or 410 and none is in the sitemap. It prints the
   backup expiry dates. If the page-build marker reappears (a trigger
   rewrote it after apply), run apply again. The website serves 404 for a
   removed page; a 410 needs a website change, not this tool. Cloudflare
   answers the runner's requests for organiser pages with a 403 bot
   challenge, which verify counts as still served: when every other count is
   clear, open each preserved organiser path in a browser and record on the
   case that it shows the not-found page.
6. **bigquery** waits until 90 minutes after apply and refuses tables whose
   streaming buffer may still hold the apply's rows. For each export
   changelog and streamed table above it counts the rows, exports them to
   `cases/<caseId>/bigquery/<time>/`, dry-runs and runs the fixed
   parameterised delete, recounts, and fails if any remain. The workflow then
   refreshes the host analytics marts.

Then, by hand: confirm in the Algolia console that the organiser and its
events are gone; request removal of the old URLs in Google Search Console;
check the admin inbox shows nothing for the case.

Not covered by the tool, review by hand: raw WhatsApp or Instagram nomination
messages (`catchWhatsappWebhookEvents`, `catchWhatsappIngressEvidence`,
`catchWhatsappClarifications`, `organizerClaimInstagramMessages`) if the
nomination came by message; `organizerPolicyGapReviewDecisions` and
`adminActionExecutions` (no organiser field to match on); retained money,
safety and support records; nested collections under parents the case does
not delete; Cloud Logging (Functions log organiser ids; default retention);
external caches; and git history, which is rewritten only after the hold ends
and counsel agrees.

#### Backups and the confirmation

Deleted Firestore data stays restorable for **7 days** (point-in-time
recovery) and in **daily backups for 14 days**
(`infra/firebase/firestore_recovery.tf`). BigQuery keeps deleted rows for its
7-day time travel and 7-day fail-safe windows. So the data is gone from every
backup 14 days after apply; verify prints the exact dates. State this in the
confirmation:

> We have removed every listing and record about [organisation] from Catch's
> live systems on [apply date]. Copies remain only in our encrypted, rotating
> backups, which expire automatically; the last of them expires on
> [apply date + 14 days], after which the data is gone from every backup. As
> you asked, we have kept a sealed, access-restricted copy of the records,
> held only for [the hold period: 180 days / until the matter is resolved]
> and then destroyed, and a minimal do-not-list entry (keyed hashes of your
> business names, handles and domains, no content) so that you are not listed
> again.

#### Ending the hold

At the end of the 180-day hold (or when counsel closes the matter), the owner
deletes `cases/<caseId>/` from the preservation bucket (the retention policy
allows it then; a temporary hold placed for a longer matter must be released
first with `gcloud storage objects update --no-temporary-hold`) and certifies
the destruction. The suppression entry stays, reviewed every three years; to
lift it (for example the organiser later claims its page on its own
instruction), an owner sets `active` to false on `listingSuppressions/<caseId>`.
Self-created organisers that matched a case are listed in its `reviewFlags`;
review them (they start private and unpublished).

### Listing cohort withdraw

When a whole programmatic listing cohort has to come down at once (a pilot
is stopped, or a problem is found with how a batch was sourced), the owner
withdraws it in one approved run. The tool is
`tool/data/listing_cohort_withdraw.mjs`; it runs through the dispatch-only
`Listing cohort withdraw` workflow
(`.github/workflows/listing-cohort-withdraw.yml`). It selects organisers whose
`listingProgram.cohortId` is the cohort (see
[data contracts](data_contracts.md#programmatic-listings)), optionally only
those whose page is in one city, and withdraws each one whose page is
`published` and that no owner has claimed. It writes the same fields as the
single-organiser suspend from a takedown request
(`publicPage.publishStatus: suppressed`, `indexStatus: noindex`,
`robots: noindex, follow`) and one `adminAuditLogs` row per organiser
(`action: listingCohortWithdraw`, actor `workflow:listing-cohort-withdraw`,
`after.cohortId`, `after.reason: cohortWithdrawal`, the manifest hash and the
run id). The organiser triggers then rebuild the public page, city plans,
`publicOrganizers` and search. A withdrawal deletes nothing; to stop new
listings as well, also pause the programme (`adminManageListingProgram`).

It skips, and counts: pages already `suppressed` or `removed`, pages not
`published` (`draft`, `qa` or none), and claimed organisers (an owner or host
user id, ownership `claimed` or `transferred`, or claim `claimed` or
`verified`). A page with a claim still pending is withdrawn with the rest and
counted on its own line.

**Nothing about an organiser goes into GitHub.** The inputs are the
environment, the mode, the cohort id (such as `pilot-indore-1`), an optional
city slug, and for apply the manifest SHA-256. The tool prints counts only.
Organiser ids can carry a name, so the manifest of ids is never printed or
uploaded as an artifact; apply instead re-reads the cohort and proves it is
the approved selection by recomputing the hash.

Before the first prod run, check that the `prod-takedown` environment requires
the owner as reviewer (see
[Organiser takedown](#before-the-first-production-run-one-time), step 4).
Only a prod apply waits there; prod plan and verify only read.

Dispatch from `main`, one mode at a time, reading each summary before the
next. Use the same `city` value (or none) for all three. Dev first when the
cohort exists there.

```bash
gh workflow run listing-cohort-withdraw.yml --ref main -f environment=prod -f mode=plan -f cohort_id=pilot-indore-1
gh workflow run listing-cohort-withdraw.yml --ref main -f environment=prod -f mode=apply -f cohort_id=pilot-indore-1 \
  -f manifest_sha256=<the SHA-256 the plan run printed>
gh workflow run listing-cohort-withdraw.yml --ref main -f environment=prod -f mode=verify -f cohort_id=pilot-indore-1
```

1. **plan** (the default, a dry run) prints: matched in the cohort, would
   withdraw (and how many of those have a claim pending), already withdrawn by
   this cohort withdrawal, skipped already suppressed or removed, skipped
   claimed, skipped not published, matched and would withdraw by city, and
   `Manifest: N organiser(s), SHA-256 <hash>`. The manifest is the cohort id,
   the city filter and the sorted ids it would withdraw plus those an earlier
   apply of this cohort already withdrew. Read the counts; if they are what
   you expect, copy the hash.
2. **apply** waits in `prod-takedown` until the owner approves the run. It
   then re-reads the cohort and refuses, writing nothing, unless the manifest
   hash equals `manifest_sha256`. If anything changed since the plan (a page
   was claimed, published or taken down), run plan again and approve the new
   hash; a refused apply never prints a hash to copy. It writes in
   transactions of 100 organisers, re-reading each one and skipping (and
   counting) any that is no longer in the cohort, no longer published or now
   claimed. It ends with a re-check that should show `would withdraw 0`.
   Re-running the same apply changes nothing: withdrawn pages stay in the
   manifest through their audit rows, so the hash still matches, and there is
   nothing left to write. An interrupted apply finishes the rest on a re-run.
3. **verify** passes when nothing in the cohort (and city) is left to
   withdraw.

A withdrawn page comes back one organiser at a time through the audited Admin
index review (`adminSetOrganizerIndexStatus`); there is no bulk undo. For a
local run against the emulator, `--manifest-out <file>` on plan writes the
manifest with its ids to a local file; never use it in CI.

## Smoke Tests

After a backend deploy, smoke test:

- Phone sign-in and onboarding continuation.
- Profile edit and public profile projection.
- Create/join/leave club.
- Create event, join free event, paid booking where enabled, waitlist, cancellation.
- Self check-in and host attendance.
- Swipe, match, chat message, unread count, block/report.
- Payment history, review prompt, notifications.
- Demo-data validation for the affected environment when demo tooling changed.

## Verifying Analytics, Crashlytics, And BigQuery

Observability collection is gated, so a normal debug `flutter run` deliberately
sends **nothing** — this is expected, not a bug.

### When collection is on

`AppConfig.shouldCollectObservability` (in `packages/platform/lib/app_config.dart`) controls
both Firebase Analytics and Crashlytics. It is true only when:

- the build is release mode **and** the environment is `prod`; or
- a release/profile build passes `--dart-define=ENABLE_OBSERVABILITY_COLLECTION=true`.

In a debug build it is always false: `AppAnalytics.initialize()` calls
`setAnalyticsCollectionEnabled(false)`, so even Firebase **DebugView shows
nothing** (DebugView requires collection to be enabled).

Do not use `GoogleService-Info.plist`'s legacy `IS_ANALYTICS_ENABLED` value as
standalone proof that collection is on or off, and do not hand-edit generated
Firebase config files to change it. The runtime gate above plus live DebugView
and release evidence are authoritative. Regenerate the environment/role plist
from Firebase only when the registered app configuration changes.

The Runner Crashlytics symbol-upload phase intentionally evaluates every
non-Debug build and declares no fake output artifact: release dSYM uploads must
not be skipped because Xcode cached a prior script result. The resulting
dependency-analysis warning is accepted build noise, not an open release
defect.

### How to verify Analytics events reach Firebase

1. Run with collection forced on (the env wrapper forwards the flag as a
   dart-define):

   ```bash
   ENABLE_OBSERVABILITY_COLLECTION=true ./tool/flutter_with_env.sh dev run
   ```

2. For iOS DebugView also add the launch argument `-FIRDebugEnabled`
   (Xcode scheme → Run → Arguments), or `adb shell setprop debug.firebase.analytics.app <applicationId>` on Android.
3. Exercise flows that call `AppAnalytics.logEvent` (auth, club view, booking,
   swipe, chat).
4. Confirm the events in Firebase Console → Analytics → **DebugView** for the
   matching environment's project.
5. Record the proof through the `observability-evidence.yml` workflow.

A smoke build can also emit a single canary event with
`--dart-define=EMIT_OBSERVABILITY_SMOKE_EVENT=true` (event name
`observability_smoke`).

### BigQuery — two separate exports, do not conflate them

- **Firestore → BigQuery**: configured in-repo. `firebase.json` declares the
  export instances that something reads: `bq-event-success-scorecards` (host
  mart), `bq-participant-signal-facts` (user mart) and the `bq-host-*`
  instances (host mart and Admin marketplace). An export with no SQL or code
  reader is removed (FIX-5, #2447): `bq-event-success-feedback`,
  `bq-participant-metric-counters` and `bq-host-matches`. Removing an instance
  from source does not uninstall it; the owner runs `firebase ext:uninstall`
  and drops its tables. Newly declared `bq-host-*` instances must be deployed
  explicitly before host analytics marts can refresh from live data.
  Extension parameter changes are **not** part of the normal
  `deploy_firebase_targets.sh` target set — push them with an explicit
  `firebase deploy --only extensions` when changed.
- **GA4 → BigQuery**: a Google Analytics Admin product link, not repo config.
  Production is linked as of 2026-05-23: GA4 property `catch-dating-app-64e51`
  (`p526484083`) exports daily event data to BigQuery project
  `catch-dating-app-64e51` (`catch-dating-app`, project number
  `574779808785`) in `Mumbai (asia-south1)`. The expected dataset is
  `analytics_526484083`. All 6 streams are included, no events are excluded,
  and streaming export, mobile advertising identifiers, and daily user-data
  export are disabled. GA4→BigQuery only exports from the day it is enabled.
  Capture the dataset link/table proof in the `ga4_bigquery_evidence` input of
  `observability-evidence.yml` after the first daily table lands.
- **Host analytics marts**: source-controlled DDL and refresh SQL live under
  `analytics/sql/**`. `getHostAnalytics` and `adminGetHostAnalytics` read
  `catch_analytics.mart_host_event_daily`, and the owner link roll-up reads
  `catch_analytics.mart_host_link_daily`; `recordOrganizerAnalyticsEvent`
  writes aggregate-safe discovery events, including owner `linkClick`s, to
  `catch_analytics.host_analytics_events`. Apply the DDL before deploying
  Functions that read the link mart; until then the roll-up reports a missing
  `owner-link-clicks` data-quality row instead of failing. The mart also reads
  `analytics_526484083.events_*` for `organizer_<eventName>` GA4 exports when
  the dataset/tables exist, using the larger direct-vs-GA4 daily count per
  organizer/event/event-name key to avoid double-counting mirrored browser events.
  Apply the warehouse layer with
  `tool/analytics/deploy_host_analytics_bigquery.sh <env>` after deploying the
  `bq-host-*` extension instances.

## Automated Integration Test Backlog

Feature-flow integration tests should cover the same user journeys as the
manual smoke checklist, with Firebase, payment, notification, location, and
image-picker side effects replaced unless the test is explicitly device or
emulator backed.

- Auth and onboarding: phone entry, OTP continuation, profile-step resume,
  required-field validation, photo/running preference completion, and redirect
  to the authenticated shell.
- Routing and app shell: unauthenticated redirects, authenticated redirects,
  five-tab navigation, top-level route back behavior, FCM/deep-link chat routes,
  and inactive-tab stream gating.
- Dashboard: empty state, booked-event state, activity tab, next-event CTA,
  swipe-window CTA, and recommended-event navigation.
- Clubs: city selection, search, joined/discover partitioning, club detail,
  create club, edit club, join, leave, and host-only affordances.
- Events: create event, event detail, free booking, paid booking handoff, waitlist,
  cancellation, self check-in, host attendance, map view, and location picker.
- Catches and swipes: eligible attended-event list, swipe deck, empty candidate
  states, like/pass decisions, match creation result, and event recap.
- Chats: matches list, search, chat route hydration, message send, unread reset,
  block/report, and push/FCM route handling.
- Payments and reviews: payment confirmation, payment history, review prompt,
  create/update/delete review, and post-event review visibility.
- Profile and settings: inline profile edits, photo upload replacement,
  public-profile projection, notification preferences, sign out, and account
  deletion/anonymization entry points.
- Platform/device flows: App Check, real phone auth, push permission/token
  registration, image upload, real map rendering, Razorpay checkout, analytics
  DebugView, and Crashlytics visibility.

### Current Pending Integration Tests

Last updated: 2026-06-04.

The deterministic app-shell integration architecture is folded into this
release runbook. Run the split local suite with:

```bash
node tool/run.mjs run test:app-shell-integration
```

Pull requests that touch Flutter integration or golden surfaces select
`.github/workflows/visual-integration-ci.yml`. Its three independent jobs run
Ubuntu headless journeys, macOS desktop/Widgetbook goldens (including the second
determinism pass), and native macOS app-shell smoke. Goldens and native smoke
use separate pinned macOS runners at the same workflow source; neither job
waits for or substitutes for the other. Committed generated-source freshness
remains required in the golden job: it runs a full
`dart run build_runner build --delete-conflicting-outputs` in the root,
`apps/host` and `apps/consumer` (never `--build-filter`, which deletes tracked
outputs outside its filter) and Widgetbook's directory build. Then no
`*.g.dart` or `*.freezed.dart` may differ or be untracked. On drift it
uploads the difference as a patch. The smoke retains bounded infrastructure
retries, and every selected job must pass.

The native macOS app-shell smoke is nightly-only: it runs on the daily schedule
and on manual dispatch, and is skipped in pull requests, the merge queue and
main pushes (owner decision, 15 Nov 2026). In the 30 days before (16 Oct to
15 Nov) it caught no regression that the Headless journeys, goldens or
analysis in the same run did not, and a runner cancellation on 2 Nov failed a
merge-queue group on its own. A nightly smoke failure fails the scheduled run
like any other nightly job, so the Main CI alert and the nightly issue still
report it. The macOS goldens are out of the merge queue too (owner decision,
22 Nov 2026): the 5 hosted macOS runners held queue groups past the 90-minute
timeout on 18–19 Nov. They run on the nightly and on main pushes whose inputs
select the visual lane. A main push the queue already validated runs only the
goldens (`macos_only`), and only when a queue plan selected the lane: its own
commit's, or that of any commit whose own push run was replaced before it ran.
`tool/ci/main_macos_selection.mjs` takes the range from the same base the plan
step uses (`main_push_base.mjs`) and reads each commit's own queue run plan
(`main_push_queue_proof.mjs`), up to 30 commits (22 Nov 2026: 4d66cf5e6's run
was replaced, and the next run read only its own plan). If any plan in the
range cannot be read, the base is unknown, or the range is empty or longer,
the goldens run; they are never skipped for that reason. A main or nightly golden failure fails the
run, so the Main CI alert reports it. The Headless journeys keep running
wherever the lane is selected, the queue included.
The macOS capture render (`marketing-captures.yml`, job `export`) leaves the
merge queue on the same decision; its Linux plan, Storybook build and reuse
still run there. When a queue group needs a new render, the marketing lane's
"Decide whether the capture render was deferred" step reads the run's own jobs.
It builds with the tracked captures, skipping the import and the built-bytes
check, only when capture freshness succeeded with no capture binding, its plan
job succeeded, and both reuse and render were skipped. Anything else, an API
error included, is not deferred, so a broken capture pipeline still fails the
lane on the missing binding. A main push the queue validated renders the
captures when a queue plan in that same range selected capture freshness or
marketing, read the same way as the goldens and run if one cannot be read; the nightly
renders too, and later queue groups reuse those renders. A plan that succeeds
but emits a render value other than true or false would also read as deferred;
the plan's own tests pin that value. Pull requests also run the Headless journeys in the Flutter lane
(`flutter-ci.yml`, Linux), so a broken app-shell journey fails the PR instead
of ejecting it from the merge queue. Golden pixel comparisons are report
only: the job summary lists goldens beyond the 0.30% hosted-macOS raster
tolerance (0.60% for the Widgetbook corpus) or without a baseline, and their
images are retained as artifacts, while the comparator's known-good/known-bad
tests keep that tolerance honest.
The Storybook visual reports of the marketing and admin websites
(`react-surface-validation.yml`, "Report marketing and shared web UI visual
changes" and "Report admin visual changes") run only in the CI nightly (owner
decision, 23 Nov 2026): ci.yml sets their `visual_report` input on a scheduled
run and on the Scheduled run watchdog's `full` dispatch that replaces a missed
one. The marketing report was the merge queue's last job in
every run measured, a median 8.1 minutes after the next lane, and it only
reports. They no longer run in the merge queue, on main pushes or in the
website workflows' push runs, so a visual change is attributed to the
nightly's commit range, not to a single merge; the nightly keeps the job
summary and the `marketing-visual-diagnostics-<run>` and
`admin-visual-diagnostics-<run>` artifacts. The Storybook accessibility gates,
which render every story and fail on a story that cannot render, still run on
pull requests and in the queue, and so do the Storybook builds, which Tools
reuses there. Baseline capture is unchanged: dispatch the Marketing Website or
Admin Website workflow with `update_visual_baselines`. `npm run check:admin --
--nightly` runs the admin lane as the nightly does.

Use `bash tool/test_app_shell_integration.sh <device> smoke` for the bounded
native lane and `bash tool/test_app_shell_integration.sh <device> all` for every
native suite. Each app package ships its own macOS runner, and the script runs
each suite from the project that owns it: the Consumer suites from
`apps/consumer`, the Host journeys from `apps/host`. The bounded native lane
boots both runners: the Consumer smoke suite, then the Host journeys. The main Flutter workflow separately analyzes and builds
`widgetbook/` for web, runs the unit/widget suite with LCOV, publishes the raw
LCOV plus a handwritten feature-level Markdown summary, and deliberately does
not impose a global coverage percentage threshold. These are repository
integration gates; the live service/device evidence below remains separately
required for affected releases.

The split suite covers app-shell launch/routing plus focused club, event,
dashboard, Catches, chat, settings, review, and regression flows with service
side effects faked at repository/provider boundaries. Keep the pending
live-service tests below out of the default local suite unless they are made
emulator-backed or gated behind an explicit device/live-service test target.

| Area | Local code-side coverage now present | Pending test/evidence | Required environment |
| --- | --- | --- | --- |
| App Check | Backend errors map App Check failures; app bootstrap activates App Check in `main.dart`. | Prove enforced App Check accepts the app's token and rejects missing/invalid tokens for Auth, Firestore, Storage, and callable Functions. | Firebase dev project with App Check enforcement enabled plus registered debug token or release attestation. |
| Real phone auth | App-shell integration covers phone entry, OTP continuation, and repository calls with a fake auth repository. | Complete a real OTP send and sign-in against Firebase Auth. | Physical iOS/Android device or Firebase Auth emulator; use a Firebase test phone number for repeatability. |
| Push permission and token registration | App-shell integration verifies authenticated shell invokes FCM initialization; routing tests cover FCM chat route handling; backend notification producers are covered separately. | Grant/deny notification permission, save a real FCM token to `users/{uid}/pushInstallations/{installationId}`, receive a push, and tap it into the intended route. | iOS/Android device or simulator with push support and Firebase Messaging configured for the target app id. |
| Image picker and Storage upload | App-shell integration covers picking a club cover through the full routed UI and passing uploaded URL into create-club submission with a fake upload repository. | Pick media through the native picker and upload to Firebase Storage under enforced Storage/App Check rules. | iOS/Android simulator/device with photo-library permission and Firebase Storage in dev. |
| Real map rendering | Create-event integration opens the map picker and selects a map coordinate through the `GoogleMap` widget callback. TestFlight iOS Maps behavior is verified through App Store Connect/Xcode Cloud TestFlight proof as of 2026-05-21. | Repeat real map tile/marker proof when Maps key injection, bundle IDs, or store distribution settings change; verify Android separately before Play release. | iOS/Android simulator/device with configured Google Maps/Places keys and network access. |
| Razorpay checkout UI | App-shell integration covers paid booking handoff and confirmation with a fake payment repository; payment repository tests cover typed Razorpay success/error callbacks and callable verification contract. | Open the native Razorpay checkout sheet, complete/cancel a test payment, and verify post-payment booking state. | iOS/Android device or simulator supported by `razorpay_flutter`, with Razorpay test keys and callable Functions. |
| Analytics DebugView | App-shell integration verifies route screen views reach `AppAnalytics`; unit tests cover event sanitization and collection gating. Dev and prod Firebase projects are linked to GA4 properties under Analytics account `365970973`. Prod GA4 BigQuery export is linked to `catch-dating-app-64e51` in `asia-south1` with expected dataset `analytics_526484083`. | See expected auth/routing/booking/review events in Firebase Analytics DebugView for a real build, then record first BigQuery `events_YYYYMMDD` table proof once the daily export lands. | Debug or release-like app build connected to Firebase Analytics DebugView for the target app id. |
| Crashlytics visibility | App-shell integration verifies the authenticated uid is attached to the crash reporter on cold launch; unit tests cover fatal/error reporting paths. | Trigger a non-production test crash/non-fatal error and confirm it appears with expected custom keys and symbolication. | Release-like iOS/Android build with Crashlytics collection enabled for dev and dSYM/mapping upload configured. |

Do not make these live-service tests block every PR until they have stable
fixtures, reset/cleanup steps, and documented credentials. Prefer a separate
manual or scheduled workflow that records release evidence.

For observability smoke proof, use a profile or release-like non-production
build with collection explicitly enabled:

```bash
ENABLE_OBSERVABILITY_COLLECTION=true \
EMIT_OBSERVABILITY_SMOKE_EVENT=true \
./tool/flutter_with_env.sh dev run --profile -d <device-id>
```

The smoke define emits one nonfatal Crashlytics event with reason
`Observability smoke event` and one Analytics event named
`observability_smoke`. Use it only for dev evidence or a deliberate
prod release smoke. After the dashboard rows appear, run the manual
`Observability Evidence` workflow and record the app build, Crashlytics proof,
Analytics proof, and GA4 BigQuery export status.

## Mobile releases

Test builds and store releases for the Consumer and Host apps run through
fastlane (`fastlane/Fastfile`, pinned in `Gemfile.lock`). Two workflows call it,
both from `main` only:

- `Mobile Beta` (`.github/workflows/mobile-beta.yml`) builds, verifies and
  uploads test builds to TestFlight internal testers and the Play internal
  track. It runs nightly at 03:07 IST when app sources changed since its last
  successful run, and on demand for any app and platform. It uses the
  approval-free `prod-mobile` environment.
- `Mobile Production` (`.github/workflows/mobile-production.yml`) ships a
  build testers already have. On iOS it submits that TestFlight build for App
  Store review as a phased release that goes public automatically once Apple
  approves it (since 2026-11-18; before that it waited to be released by
  hand). Running it again for a version already submitted switches that
  version to release on approval, or releases it at once if Apple has approved
  it and it waits for a developer release. On Android it promotes that version
  code to production as a staged rollout, from whichever testing track holds it
  (a nightly beta can replace the internal-track release while a run waits for
  approval; the lane then stops and names the code the internal track holds
  now, so start a new run with it). Running it again for a version code
  already on the production track raises that release's staged rollout to the
  new fraction instead; `rollout: 1` completes it, as Play Console's "Increase
  rollout" does. It rebuilds nothing. It uses the
  `prod-mobile-release` environment, which requires a reviewer's approval.
  Choose `platform: both` with `ios_build` and `android_version_code` to
  release both stores in one run: one approval covers every job waiting in
  it. A first job checks those inputs before the approval is requested.
  App Store Connect refuses
  a submission whose version carries no "What's New", so each iOS release
  first updates `fastlane/metadata/<role>/ios/en-US/release_notes.txt` for that
  marketing version (the lane stops if it is missing). The submission also
  carries the rest of the committed App Store listing and, when
  `fastlane/metadata/<role>/ios_screenshots/` holds images, replaces the
  version's screenshots with them. See Store listings below.

Both environments deploy only from `main` and hold the same credentials: the
`catch-github-mobile-prod` App Store Connect API key in the three
`APP_STORE_CONNECT_API_*` secrets, and the `GCP_WORKLOAD_IDENTITY_PROVIDER` and
`GOOGLE_PLAY_SERVICE_ACCOUNT_EMAIL` variables. The Play publisher service
account's `roles/iam.workloadIdentityUser` binding names exactly the two
environment principals,
`attribute.repository_environment/1170579691:prod-mobile` and
`attribute.repository_environment/1170579691:prod-mobile-release`
(added 2026-10-29).

Each beta build runs the same checks as before upload: the IPA identity, the
Google Maps configuration, the Android bundle identity and signing certificate,
the package size and payload policy, and the live callable dependency check
for the app's role. Android builds run only for the apps listed in the
workflow's `PLAY_ROLES` (Consumer and Host since 2026-10-30). Google Play's API cannot create an app,
so a new app's record and its first bundle are made by hand in Play Console
before the app is added there. For that first bundle, run `Mobile Beta` for the
app with `android_upload` off: it builds, verifies and signs the bundle without
uploading and keeps it in the run's `android-<app>-…` artifact. iOS build numbers come from the latest TestFlight build
plus one. The iOS marketing version is the pubspec version, or the next patch
version when App Store Connect already has that version in review or approved
(see "Marketing version on iOS betas" under App Version And Force-Update
Gate). Android version codes come from the highest code on any Play track
plus one, and never go below 100000. Each run attests its IPA or AAB with
GitHub build provenance and keeps the file and its verification records as a
30-day workflow artifact.

A nightly with a failed build job opens the "Mobile Beta nightly failed" issue
(labelled `status: todo` and `priority: high`; opening it notifies repository
watchers) or comments on the open one, naming each failed job. The next
nightly that builds without a failure closes it. Manual runs do not touch it,
and a nightly that never started is the Scheduled run watchdog's "Scheduled
run missed" issue. A failed nightly also rebuilds the next night, because the
nightly path gate compares against the last successful run.

Run a lane locally with `bundle exec fastlane ios beta role:host` or
`bundle exec fastlane android beta role:consumer`, given the same environment
variables the workflow passes. `bundle exec fastlane lanes` lists every lane.

`tool/app_targets.json` records this contract in `releasePolicy`: fastlane
lanes, the two workflows and their environments, TestFlight automatic internal
distribution, the Play `internal` beta track, and the Android upload
certificate the bundle verifier checks. `platform:app-targets` checks the
workflows and the Fastfile against it: beta runs on a schedule and on dispatch
in `prod-mobile` and never reaches production; production runs only on
dispatch in `prod-mobile-release`, from `main`, and never rebuilds. Run the
mobile release gates with:

```sh
node tool/run.mjs check \
  platform:app-targets \
  platform:mobile-package-policy \
  platform:verify-ios-release-identity \
  platform:verify-android-release-identity
```

### Store listings

The App Store and Google Play listings for each app live in
`fastlane/metadata/<role>/`, so copy, keyword and screenshot changes are
reviewed as pull requests:

| Folder | Store | Contents |
| --- | --- | --- |
| `ios/` | App Store | `deliver` layout: per locale `name`, `subtitle`, `description`, `keywords`, `promotional_text`, `release_notes`, URLs; category and `copyright` files at the top |
| `ios_screenshots/` | App Store | Per locale screenshots; `deliver` reads the device class from each image's size and orders by file name |
| `android/` | Google Play | `supply` layout: per locale `title`, `short_description`, `full_description`, `video`, and `images/` (icon, feature graphic, `phoneScreenshots/`, tablet folders) |

The manual `Store Listing` workflow (`.github/workflows/store-listing.yml`)
runs the listing lanes from `main`:

- `download` reads the stores into a 14-day artifact
  (`store-listing-<platform>-<app>-<run>`) for you to commit. On iOS it reads
  the version being prepared, or the live version when none is. It uses
  `prod-mobile` and changes nothing in the stores.
- `upload` sends the committed listing in the reviewer-gated
  `prod-mobile-release` environment. An iOS upload goes to the version being
  prepared, making sure that version is the app's `pubspec.yaml` marketing
  version and creating it if none is being prepared, and goes public when
  that release is approved and released. When that marketing version is
  already live or in review, App Store Connect refuses it ("the version
  number has been previously used"); set `ios_version` to the next version
  (for example `1.0.4`) so the listing waits on that version instead.
  `ios_live` sends only the promotional text to the live version, which
  goes public straight away; App Store Connect locks every other field on a
  live version, the support and marketing URLs included. The lane writes it
  through Spaceship because `deliver`'s `edit_live` crashes in fastlane 2.241.
  An Android upload goes public after Google's review; `android_validate_only`
  checks it with Play without saving.

What the APIs cannot change stays in the consoles: App Review contact and
demo-account details (the download deletes `review_information/`, and
`fastlane/.gitignore` keeps it out of Git because this repository is
public), age and content ratings, privacy declarations, Play category and
tags, Play custom store listings and store listing experiments, and App
Store product page tests. Uploads touch only screenshot and image types that
have local files, so an empty folder never clears a store's images.

### What the beta lanes verify

The lanes check `tool/firebase/client_callable_dependencies.json` before
building. A disabled production feature reports `disabled` and skips the live
probe. An enabled Host callable dependency must return an expected Firebase
callable JSON rejection to an unauthenticated probe; 404, redirect, HTML/GFE,
IAM denial, unexpected success, and 5xx all stop the build before upload.

`verify_ios_release_identity.mjs` checks the exported IPA for the target
marker, compiled Flutter entrypoint, bundle/display identity, version/build,
embedded Firebase bundle/app/project identity, Firebase OAuth URL scheme, and
role-specific signed entitlements. Consumer requires Associated Domains;
Host intentionally lacks it. Neither app may carry HealthKit (or Health
Connect on Android) while no screen reads workouts, because App Review
rejects health access without a visible use (removed 2026-12-21). Both roles
require their Push/App Attest contract. Production entitlement values and an explicit
`get-task-allow=false` are required. Archives stay on Xcode automatic signing
with the reusable Apple Development identity; Apple's cloud signing re-signs
the App Store export through the API key and
`apps/<role>/ios/ExportOptions.prod.plist`. The lane then validates the built
prod Maps key and writes the identity receipt beside the IPA.

`verify_android_release_bundle.mjs` uses checksum-pinned bundletool `1.18.3`,
verifies JAR integrity and the checked upload-certificate SHA-256, and reads
the compiled package, target/role, Firebase app/project, Maps, debuggable,
version-name, and version-code identity before any Play upload.

### Build wrapper retries

Every GitHub Actions `flutter build ios` entrypoint routes through
`tool/flutter_with_env.sh`. On CI only, that wrapper retries at most three times
when the failed output contains the exact GitHub HTTPS CocoaPods signature
`SSL certificate problem: self signed certificate`. It does not retry Dart,
Xcode, signing, configuration, or any other dependency error, and it never
disables TLS verification. Local builds remain single-attempt unless they are
running under the CI environment contract.

The same wrapper applies a separate CI-only retry to Android `apk` and
`appbundle` builds when the output contains both a transient Java socket
failure and the Gradle wrapper download stack. The ordinary wrapper default is
three attempts; the Mobile Beta Android job allows five attempts with a
20-second delay. Consumer and Host use the same smaller binary-only Gradle
distribution from Gradle's immutable GitHub release and pin its published
SHA-256. The wrapper does not retry Gradle compilation, signing, Android
configuration, or unrelated network-looking errors.

### iOS Maps key and toolchain pins

GitHub Actions iOS jobs write each app's
`apps/<role>/ios/Flutter/GoogleMapsKeys.xcconfig` through
`tool/write_ios_maps_key_xcconfig.sh <env> <output>`. The simulator build matrix
uses `dev`; TestFlight builds use `prod`. Keep Maps-key validation in that
helper instead of duplicating secret preflight logic in each CI surface.
`apps/<role>/ios/Flutter/GoogleMapsKeys.xcconfig` is gitignored, so it is never
present in a fresh clone. Without the key the archived `GoogleMapsApiKey` is
empty, `GMSServices.provideAPIKey` is skipped in `AppDelegate`, and every map
screen crashes at runtime.

GitHub Actions read `tool/ci/toolchain.env` through local actions under
`.github/actions`. Update that file instead of editing workflow YAML when
changing public tool versions such as Flutter, Node, Java, or Firebase CLI.
`tool/ci/check_toolchain_consistency.sh` requires every Apple-native workflow,
including Mobile Beta and Mobile Production, to run on the pinned
`APPLE_CI_RUNNER`.

### History

The custom `Mobile Internal Release`, `Mobile Internal Promote` and
`_mobile-platform-authority` workflows, their package and promotion scripts,
and the `main` CI delivery authority they consumed were deleted on 2026-10-30,
after `Mobile Beta` run `40975670519` uploaded both iOS apps to TestFlight, run
`40943509998` uploaded Host Android to Play internal (version code 457902) and
run `40959763441` built the signed Consumer Android bundle. Their run history
stays in GitHub Actions and App Store Connect. The migration plan,
[plans/mobile_release_fastlane_migration.md](plans/mobile_release_fastlane_migration.md),
records what the old pipeline did and each regression the fastlane path
accepts. The legacy Xcode Cloud `Default` workflows of both apps stay disabled
in App Store Connect; do not reactivate them.

## Optional Flight Provider Configuration

Airport coordination and manual arrival updates deploy without a flight-provider
account. Credential storage is separate from rollout. Keep
`FLIGHT_PROVIDER_CONFIG_VERSION` and `FLIGHT_PROVIDER_POLICY` blank while
inactive. Even a populated numeric credential reference cannot enable enrichment
without a valid policy. Deployment materialization forces the policy blank and
rejects all nonblank overrides. The inactive scheduler returns before reading
Firestore or calling a provider, manual provider refresh fails closed, and the
webhook rejects requests. No placeholder API key or webhook secret is provisioned.

The credential envelope remains a Secret Manager JSON object with exactly
`schema: "catch.flight-provider/v1"`, `apiKey`, and `webhookSecret`; the webhook
secret must contain at least 32 non-whitespace characters. Any future runtime
reference must pin a numeric version in the same Firebase project, never
`latest`. The deploy parameter preflight rejects cross-project or unpinned
references. Secret access and parsing failures fail closed without logging
credential contents. `FLIGHT_WEBHOOK_BASE_URL` is only an explicit HTTPS override;
otherwise the function derives its project-owned endpoint.

Storing credentials authorizes no provider activity. A later reviewed source
and rollout change must admit the bounded polling pilot only after plan-specific
observation retention, subscription cleanup, and runtime-identity acceptance.
Alerts and webhook ingestion remain disabled. See the
[flight preparation guide](../functions/src/transport/README.md) for secure
user-only credential entry, exact controls, and activation blockers.

## Host App Icons

Host builds use generated `AppIcon-host-dev` and `AppIcon-host-prod`
catalogs on iOS/macOS, plus Android `hostDev` and `hostProd` launcher
resources. The two-line icon and
centered light/dark splash read `Catch Host` in the same explicit Archivo
`wght: 600` / `wdth: 78` voice as Consumer; there is no system font fallback and
no plural `Hosts` product mark. Regenerate the Swift masters and then run
`dart run tool/branding/generate_native_brand_assets.dart` after native
brand-token, icon, or splash changes.

## Human Release Evidence

Store uploads, processing and build numbers are visible in each `Mobile Beta`
job summary, in App Store Connect and in Play Console. These still require
human confirmation outside repository checks:

- Install and launch of the current Consumer and Host TestFlight builds with
  App Check, Maps, phone auth, push, and role-specific entrypoint proof
  (issue `#218`).
- Host Play internal-testing install and launch evidence. Consumer has it: its
  Play record exists, its first bundle `1.0.2 (100000)` was uploaded by hand on
  2026-10-30, Mobile Beta run `41024235942` uploaded `100001`, and the owner
  installed it and signed in by phone OTP after the Play app-signing
  fingerprints were registered in Firebase.
- Crashlytics visibility and symbolication evidence.
- Analytics DebugView event evidence.
- Store metadata, screenshots, privacy forms, support URL, privacy policy, and
  terms URL.

Run `Release Readiness` before store submission and `Observability Evidence`
after generating Crashlytics/Analytics proof.

## Store Product Backlog

The old production-release checklist was consolidated into this section on
2026-05-21. Keep store/account/product release tasks here instead of creating
another Codex audit checklist.

| Area | Remaining decision or proof |
|---|---|
| In-app reviews | Add `in_app_review`, choose high-satisfaction trigger moments, throttle prompts, and add a settings fallback after store IDs exist. |
| Legal and support links | Confirm public privacy, terms, support/contact, and account-deletion URLs; expose them from the settings surface and store metadata. |
| Accessibility | Run a large-text, VoiceOver/TalkBack, contrast, hit-target, and semantics pass across auth, onboarding, dashboard, clubs, events, catches, chat, and profile/settings. |
| Store metadata | Finalize listing name, screenshots, privacy forms, export-compliance answers, support URL, privacy policy, terms URL, and review notes. |
| Play internal testing | Produce Android internal-testing install/launch/maps evidence before Play release. |
| Observability | Capture Crashlytics visibility/symbolication and Analytics DebugView proof with a release-like dev build. |
| Feature toggles and A/B testing | Defer until there is a concrete rollout problem; do not introduce a toggle framework as release ceremony. |
| Shorebird/code push | Defer for first release. Reconsider only after app-store release operations are stable and rollback policy is explicit. |

## Credential readiness and deployment provenance

`tool/firebase/environment_readiness.json` is the credential contract. Its
literal Firebase secret bindings and direct-reader entries record owners,
consumers, credential class, exact-reference requirements, runtime identity,
activation policy, and rotation compatibility. Keep names and references here;
never add values, private keys, passwords, signing material, or raw environment
dumps to Git, reports, or CI logs.

Readiness has two distinct phases. Candidate preflight parses the approved
Functions source without executing it, validates names-only parameter provenance,
and checks the intended runtime identity. For SDK `SecretParam` bindings,
Firebase CLI 15.34 resolves `latest` and deploys that numeric version; the SDK has
no supported numeric version option. Preflight uses the same metadata-only
resolution. Direct-reader contracts still require same-project positive numeric
references and reject aliases. A disabled selected version fails even when some
other version is enabled. After deployment, the same receipt must match observed
function identity, numeric bindings, and activation state. A new version created
between preflight and deployment can change SDK resolution: fail the comparison
and resolve the discrepancy before any revocation. A variable or version change
alone does not redeploy a Function.

The mode-0600 names/reference receipt records source SHA, parameter names and
resolution sources, selected references, activation booleans, and a digest of the
canonical generated non-secret parameters before the digest marker is appended.
Materialization must reproduce that receipt before writing the deploy copy and
alone emits the reserved `CATCH_DEPLOY_CONFIG_SHA256` marker. The final metadata
comparison checks that marker and source-intended identity for every selected
Function, including secret-free Functions and restored already-completed stages.
Missing/malformed markers and stale digests fail; environment input cannot
supply the reserved marker. The existing Functions deployment checkpoint
binds the actual generated file digest, package/source provenance, build and
serving revision; recovery must still validate that proof. Neither receipt is
permission to deploy a different source or to bypass normal main CI authority.
GitHub OIDC federation remains the deployment authentication path; do not add
service-account JSON keys.

Metadata readiness proves neither provider usability nor effective IAM isolation.
A missing explicit secret-level grant is unproven access, not proof of effective
denial: inherited and conditional policies require a separate effective-access
review. Record-bound and retained historical references are reported as
unverified, not silently classified inactive from a blank current parameter.
Source guards reject foreign-project/secret-family references before access.
No readiness command retrieves a secret payload.

Recovery rechecks current configuration and resolves SDK `latest` again. If a
version changed after the original deployment, the fresh candidate may differ
from the retained deployment proof. Do not suppress that mismatch or substitute
a receipt: use the existing explicitly authorized restart/redeploy path after
reviewing which version should serve. A retained secret version is not evidence
that it is safe to reactivate.

### Runtime identity proposals and activation proof

Use separate feature identities and separate provisioning duties where the
runtime architecture supports that split. The proposed DEV flight reader is
`flight-provider@catchdates-dev.iam.gserviceaccount.com`, with accessor only on
its approved flight secret; no account or grant is created by this source work.
A dedicated reader must not inherit organizer WhatsApp accessor/version-manager
permissions. WhatsApp connection completion/disconnection needs version-management
duties, while message readers require accessor only. Payment OAuth refresh is
currently a runtime write operation: do not remove its grant until the refresh
lease/provisioning path has been safely separated and tested. Keep default
identities as observed facts until an explicitly approved deployment changes them.

For each live identity change, approval must name project, service-account,
consumer functions, secret resources, exact roles to add/remove, and rollback
that does not reuse compromised material. Verify effective inherited/conditional
access, a positive intended read, and negative unrelated-secret access under the
actual deployed identity. No IAM change, persistent access, provider activation,
paid subscription, or credential entry is authorized by this runbook.

### Rotation and retained copies

Rotation is specific to the credential contract. Provider keys may overlap only
where the provider supports it; verify the new binding and deployment before
revocation. OAuth refresh credentials use the existing transactional lease and
outcome-unknown recovery; never blindly replay an old refresh token. Retain
payment credential versions required for refunds and reconciliation. Guest-link
signing keyrings retain verification keys for valid outstanding links; venue QR
key rotation can invalidate outstanding QR codes. Changing
`ORGANIZER_CONTACT_IDENTITY_KEY` changes stored identity HMACs and requires an
explicit migration strategy. Do not roll back to compromised material. Each
rotation/revocation/deletion needs exact action-time approval and secure user
entry; this source change performs none.

`prod-mobile` is the mobile release authority. Older `prod` Android/App Store
Connect names and repository-scoped PROD Maps names are retained migration and
recovery copies, not demonstrated duplicates by value. Before proposing a
specific name's retirement, retain successful consumer and host iOS distribution
and signed Android lane receipts that identify the authority scope, source SHA,
artifact/build, signing identity, and names used. Verify installation/distribution
and a documented recovery path with the replacement authority. Then request
approval for the exact old scope/name list. Do not read values to prove equality,
remove copies speculatively, or treat TestFlight as a secrets vault.

Public Firebase client identifiers/API keys, constrained native Maps SDK keys,
and environment flags are reviewed application configuration. App Store signing
keys, OAuth/provider credentials, and server Places keys remain privileged.
Per-invitation bearer tokens are intentional server-only Firestore application
data; moving every token to Secret Manager requires a separate threat model.

### Local and cloud build inputs

`tool/flutter_with_env.sh <environment> --config-sources` reports only reviewed names, source,
and set/empty/unset state. Existing process environment (including an explicit
empty value) wins, then `.env.<environment>.local`, then `.env.local`. Use this
mode to identify stale fallback provenance; do not print private-file contents.
`tool/write_ios_maps_key_xcconfig.sh <environment> <output> --temporary -- <command>`
creates an absent mode-0600 compatibility output for a foreground command and
cleans it on normal exit, failure, HUP, INT, and TERM. It refuses an existing
output/symlink. SIGKILL, host failure, or power loss cannot run cleanup; inspect
names/ownership before separately authorized recovery. Prefer these temporary
outputs to additional manually maintained master copies.

Codex Cloud bootstrap remains key-free. PersonalVault is per-user input, not
GCP synchronization. The optional personal DEV Android Maps key is staged only
at runtime by the existing helper. Raw environment secrets are available to task
programs; allowed-HTTPS proxy placeholders cannot supply a compile-time SDK key.
Do not distribute PROD secrets to developer VMs or publish a key-used filesystem.
Changes to saved setup configuration require separate coordination; source helper
changes must first pass offline fake-input tests.

## City interest backfill

`.github/workflows/city-interest-backfill.yml` runs `tool/data/backfill_city_interest.mjs` against one Firebase environment as that environment's deploy identity (Workload Identity, the same account the brand publish uses; it needs `roles/datastore.user`). It is dispatch-only and runs only from main.

1. Dispatch with `environment` (`dev` or `prod`) and `mode: dry-run`, the default. The job summary shows the plan: rows read, rows gaining a catalog `cityId`, people to count per city key, and the free-text cities that match no single catalog city. It never shows a contact.
2. Review the numbers with the owner.
3. Dispatch again with `mode: apply`. That passes `--apply`, plus `--allow-prod` for prod. The GitHub environment's protection applies. Markers make a rerun count nobody twice.

