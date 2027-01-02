# Tooling

The `tool/` tree owns repository checks, generators, migrations, deploy helpers,
and bounded data-repair commands. Use `node tool/run.mjs` to discover, validate,
and run tools by stable id instead of memorizing file paths.

Durable business workflows do not belong here. Resumable workflow runs, work
items, leases, budgets, agent decisions, and receipts live in `operations/` and
are governed by `docs/operations_platform.md`; the retired organizer-intake and
event-guide trees must not return. Stable workflow checks remain discoverable through
`operations:boundaries` and `operations:workflow-manifest` in the tools
manifest (`manifest/`). `remote_ops_manifest.json` remains the separate inventory
for commands that can touch external systems.

```sh
node tool/run.mjs list
node tool/run.mjs list --category data
node tool/run.mjs check --manifest-only
node tool/run.mjs check audit:backend-errors
npm run audit:backend-errors:check
node tool/run.mjs check contracts:flutter-form-inventory
node tool/run.mjs check --category demo
node tool/run.mjs affected-tools --paths tool/docs/check_doc_metadata.mjs --json
node tool/run.mjs affected-tools --base origin/main --check
node tool/run.mjs run demo:ops --help
```

## Retirement Review Without Model Sweeps

Reuse the existing parsers and fingerprint tools to produce a disposable review
queue. These scans do not call a model or modify source:

```sh
node tool/docs/check_doc_metadata.mjs --retirement --json
# First install the small tool package: (cd tool/widget_dedupe && dart pub get)
dart run --packages=tool/widget_dedupe/.dart_tool/package_config.json tool/widget_dedupe/bin/extract_fingerprints.dart --retirement
```

The Dart report indexes authored identifiers once, separates production from
Widgetbook/tests, and follows widgets referenced only by other candidates. Own
state classes are folded into their widget. Same-file/part-library uses,
ambiguous names, generated references and unrooted cycles conservatively retain
code. Generated files use lexical identifiers, including comments and strings,
so unsupported generated syntax cannot hide a caller. Any authored parse error
or missing part suppresses all candidates. The report includes coverage, source
digest, callers and physical declaration lines; it is not semantic resolution,
external-package usage proof, or a promise of net deletions.

Non-widget classes and top-level functions with no production references appear
in a separate advisory queue; test helpers, generated annotation callbacks, and
public package APIs still need deliberate ownership review.

The Markdown report flags explicit retirement states, completed-checklist
signals, missing literal paths and duplicate bodies. Historical documents and
generated content are protected. No inbound Markdown links means only that:
code, CI, external readers and human navigation still require review. Missing
paths can describe planned or removed work, so they are not automatic fixes.

Work in bounded batches: inspect the candidate and its callers, preserve live
API/catalog contracts and unresolved documentation decisions, remove or migrate
consumers, regenerate owned outputs, then run the checks selected by the impact
plan. For visual alternatives use the existing fingerprint/similarity tools to
rank likely duplicates before reviewing behavior and design. Add a known-bad
and known-good regression example when a new recurring pattern needs a scanner;
do not add one scanner or model pass per file. Reports belong in ignored local
output or expiring CI artifacts, never a tracked retirement ledger. Measure
actual Git additions/deletions separately from candidate line counts.

Filtered `list` and `check` commands fail with exit 64 when no active tool
matches, and a mixed valid/unknown id selection fails before any check runs; an
empty category can never count as a successful CI lane. Tools CI
validates the complete category matrix before fanout. Ordinary tool changes run
the exact active owner declared by `path` or `impactPaths`, its transitive
`alsoCheckIds`, and the mandatory repository guards in
`manifest/manifest.json#ciImpact`. In CI each tool also owns every file its checks
reach through static imports: `tool/impact/import_owners.mjs` derives them with
the dependency-cruiser pinned in `tool/impact/` (`npm ci --prefix tool/impact`),
and `affected-tools --import-owners <file>` reads that output. A path owned only
through imports also runs `ciImpact.importOwnerCheckIds`, because imports cannot
show files read as text. Shared helpers in `ciImpact.importGraphPaths` run the
full matrix whenever the graph is absent or names no owner. An edit to a
tool's file in `tool/manifest/tools/` runs only the tools whose entries changed plus
`ciImpact.manifestCheckIds`; a `ciImpact` edit (in `tool/manifest/manifest.json`), or a plan without a base
revision, still runs the full matrix. Canonical Harness control-plane paths come from
`component_graph.json#repo.harness`; the tool manifest declares only additional
full-matrix paths. Terminal graph classifications override broad Harness
patterns. Shared control-plane changes, unowned lane inputs, and explicit full
runs retain the complete six-bucket matrix (time-balanced buckets; see
`docs/release_operations.md#tool-buckets`).
Explicit mappings avoid full fanout when ordinary screen changes update
generated manifests; unknown companion inputs
still trigger the full fallback. Committed evidence follows the same rule:
website Storybook baselines select `web:storybook-visuals`, app screenshots
select every capture check that reads their bytes, and screen contracts select
each coverage, responsibility, screen and pending-operation check that
reads them. Declare an input on every check that reads it, because a declared
owner suppresses the fallback for that path. Admin and `@catch/web-ui`
baselines, Widgetbook Flutter tests and Operations unit tests have no Tools
reader, so they keep the full fallback. `operations:boundaries` is a mandatory
guard because it scans every code file under `tool/` and `operations/src/`. Both owners retain the full source checkout,
with Node/root npm for coverage and Node/Flutter/pub for context generation.
CI passes the same PR, merge-queue, main, or nightly mode into both planners.
Companion files owned exclusively by Docs, Policy, or another Harness lane are
excluded from direct tool ownership instead of broadening a valid Tools
selection. Their graph-declared check ids are still included, so a mixed
workflow change keeps its policy wiring checks when Tools owns that validation.
The shared React validation workflow routes to both Admin and Marketing plus
policy and Hosting workflow checks. Changing that file alone does not select
native app builds or backend deployment; mixed source edits retain their own
validation and release ownership. Unknown and shared orchestration files keep
the full validation fallback.
Graph checks, exact tool owners, and mandatory checks all expand through the
same transitive `alsoCheckIds`; an unavailable required check fails planning.
Identical check commands run once per invocation, preserving their first owner's
order. A check written as `npm --prefix functions run build && <command>` runs
the shared Functions build once per invocation, at the first check that needs
it, then its own `<command>`; the build runs again only if `functions/src`, the
Functions package files or `functions/lib` changed since (`SHARED_CHECK_PREREQUISITES`
in `tool/lib/tool_impact.mjs`). A failed build fails every check that needs it.
When the required same-run React marketing lane owns validation, Tools
reuses its exact site build, Storybook build, accessibility gate, and visual
comparisons. The React lane runs the website and shared web UI comparisons
in the merge queue and the nightly, and the Admin one only in the nightly
(owner decision, 23 Nov 2026), so in the merge queue the report-only
`web:storybook-visuals` check is deferred to the nightly with them; a story
that cannot render still fails the accessibility gate there. When the plan
does not select the marketing lane, Tools defers that report itself outside the
nightly: CI passes `--defer-visual-report` unless its `visual_report` input is
set (scheduled, or dispatched with full), and the runner prints
"nightly-only visual report (see #2426)". On the nightly the report runs exactly
once, in the React lane or in Tools. The marketing accessibility gate and its
Storybook build still run in Tools on every event when marketing is not
selected. Postbuild, build-output, and Storybook configuration tests still run
in Tools. Standalone tool checks keep their own builds and browser gates. This
reuse requires the React caller to retain its normal deployable build; changed
commands execute until their equivalence is verified.
Active tools must define non-empty checks. This prevents a non-tool contract
that selects the Tools lane from silently receiving guard checks only and
prevents full mode from succeeding through a vacuous tool entry. The affected
tool's `surface` describes its command. A `remote-*` tool may separately set
`checkSafety: local-readonly` when its declared checks are safe for Harness CI;
that is the only accepted override, it requires executable checks, and
`local-*` tools must omit the redundant field. Malformed overrides fail closed. The affected
planner unions each selected tool's optional `ciRequirements` only after
mandatory and transitive `alsoCheckIds` expansion. A missing declaration keeps
the conservative full repository view and all seven setup requirements;
malformed declarations fail preflight. `repositoryView: index` describes the
required logical read view and is consumed by both the affected Tools job and
optional context guidance. The affected Tools job's root-anchored non-cone
checkout materializes its declared CI closure. Every active index-view tool is
ratcheted to Node-only setup; a missing, malformed, or non-index view selects
the full checkout instead. The preflight job uses its own fixed closure for the
toolchain pin guard. CI sparse checkouts retain full history and local Git
blobs: do not add partial-clone filtering, because logical repository reads
disable lazy object fetches and fail closed when an omitted blob is
unavailable. Full tool buckets remain unchanged.
Tools that require an operating-system framework declare `platforms` using
Node platform names (`darwin`, `linux`, or `win32`). Category checks report and
skip incompatible entries; direct `run` calls fail with exit 64 instead of
executing a platform-incompatible command.

The legacy audit evidence layer has been removed. Repository hygiene prevents
those paths from returning. Git and CI own change and execution history.

The Harness component graph is the sole product-impact authority. It resolves
stable CI targets, role-selective app builds, deployment groups, and
mobile-release eligibility. `affected-tools` derives only registered tool
checks from that same graph and the tool manifest; it fails closed rather than
maintaining a second dependency map:

```sh
node tool/harness.mjs plan --base origin/main --head HEAD --json
node tool/harness.mjs plan --full --json
```

Harness models exactly one terminal classification or component owner per path,
then expands through explicit dependency edges. Unmapped or ambiguous paths fail
before any conditional lane can be mistaken for success. Only direct ownership
can authorize deploy or release operations; dependency expansion may add
validation but never mutation. Compile-codegen entries name declared,
deterministic, network-free freshness checks for CI or explicit `tool/run.mjs`
execution; the Harness itself never runs them.

```sh
node tool/harness.mjs validate
node tool/harness.mjs coverage --json
node tool/harness.mjs explain --paths packages/platform/lib/app_config.dart --json
node tool/harness.mjs plan --base origin/main --head HEAD --json
```

The authored graph and compile-codegen allowlist live in
`tool/harness/component_graph.json`. Use the plan's check ids with the explicit
`node tool/run.mjs check <id...>` runner. Harness commands are read-only.

## Source Preflight

`node tool/harness/verify_local.mjs --preflight --base origin/main --json`
runs the affected source checks and graph-selected compile-codegen freshness
checks before rendering or expensive validation. It collects all findings in
one pass. Missing runtimes, packages or a sparse checkout make the preflight
incomplete and return failure; bootstrap the selected dependencies first.
`--allow-deferred` is reserved for inexpensive sparse planning/feedback and
reports every deferred obligation. It never sets `preflightComplete` true while
one remains and never ignores a failing executable check.

The required `source-preflight` job uses a full checkout and pinned runtimes.
Its structural gates include mutation/error boundaries, route literals, source/test size, generated route/catalog/responsibility/design
references, provider ownership and resolved composition. Selected expensive
jobs depend on its success, and Required CI independently rejects missing,
skipped, failed or cancelled preflight. Full tests and analysis remain required.

## Documentation Checks And Retrieval

`docs:metadata` validates source-owned Markdown metadata. Its `--base` comparison
also rejects surviving references to deleted or renamed documents: Markdown
links and code spans, plus literal repository paths in any tracked
non-Markdown text such as the tools manifest's files,
workflows, scripts and generated packs. For each document the change edits, it
also rejects `path.md#heading` references whose heading the change removed;
anchors that were already unresolved before the change are printed as
advisories. A sparse CI checkout reads omitted consumers through the Git index.
`--inventory [--query <text>] --json` prints owners, headings, word counts, and
literal document references without writing a catalog. Fenced Markdown
examples, external links, and dynamic or constructed paths remain outside the
reference check.

The existing Host responsibility generator provides `--explain audience` for
question-oriented answers and `--affected audience --base <ref> --json` for
section-level review advice. The impact command needs only Node, Git, and its
source contract. CI publishes that advice as a separate seven-day artifact in
the planner job, including for source-only changes; the one-file delivery-plan
artifact remains unchanged. The advice does not add a release gate or claim
semantic freshness. Generation/`--check` still validates schema facts, source
paths, named examples, and generated READMEs. Named examples are declarations;
run their selected tests to verify behavior.

See `docs/README.md` for document placement and retirement policy. Keep
inventories and run evidence in temporary output or expiring CI artifacts.

## Build Versus Adopt

Before adding a dependency, a general-purpose subsystem, or a substantial
replacement for shared tooling, state in the implementation Issue or PR:

1. the observable capability or defect being addressed;
2. at least one platform or established-tool alternative considered; and
3. why the selected option fits Catch's safety and maintenance boundaries.

Prefer the platform standard library, then a focused zero-dependency library,
then a maintained framework, and write a shared utility only when those options
do not fit. A candidate must be actively maintained, permissively licensed,
proportionate in transitive dependencies, required by current behavior, and
free of unnecessary privileged or build-time network access. More than roughly
100 new lines of general-purpose code triggers this review; it is not an
automatic rejection. Catch-specific schemas, release identities, consent
rules, and other product policy remain custom when a generic package cannot own
their semantics.

Replace existing behavior only behind a real repository equivalence oracle.
Measure the smallest useful slice, retain or reject the candidate explicitly,
and delete the former authority only after equivalence passes. A mature package
may serve only as a development-time oracle when making it a bootstrap runtime
dependency would widen CI failure or network boundaries. Do not add a scanner
that claims to prove ecosystem research occurred, and do not keep a tracked
adoption ledger after the bounded decision is complete.

## Layout

- `audit/`: repo audit and code catalog scripts.
- `agent/`: optional, read-only AI-agent context guidance and its focused
  tests.
- `branding/`: native launcher and splash branding generators.
- `contracts/`: Firestore, schema, business-rule, and generated contract gates.
- `copy/`: typed locale-catalog validation, ownership scanners, and generated
  structured product-copy sync tools.
- `data/`: Firestore data validators, repair scripts, backfills, and read-only
  privacy audits. The legacy Host contact-projection audit never implements an
  apply path or prints raw contact values; remediation is a separately reviewed
  operation after its high-confidence and reconciliation counts are accepted.
- `demo/`: demo seeding, demo operations, and demo seed fixtures.
- `design/`: visual review and design-preview entrypoints.
- `env/`: checked-in Dart define files for app environments.
- `firebase/`: Firebase project/config helper scripts.
- `harness/`: authoritative component graph, safe compile-codegen catalog,
  planner kernel, and fixtures.
- `lib/`: shared Node helper modules for repo paths, CLI parsing, and Firebase project selection.
- `marketing/`: app-derived website media manifests and screenshot sync checks.
- `platform/`: Apple/platform configuration helpers.
- `store/`: deterministic App Store and Google Play asset generators.
- `test/`: Flutter coverage reporting and test-maintainability ratchets.
- `ui_capture/`: route inventory, capture coverage, deterministic screen capture tooling, and the UI audit (`ui_capture/audit/`).
- `remote_ops_manifest.json`: consolidated index for Firebase, App Check, data,
  CI/CD, and App Store/TestFlight operational surfaces.
- Completed one-time migration tools are retired after production verification;
  Git and the owning contract retain the history.

The registered `contracts:generate-schemas` generator also projects authored
catalog contracts when they require typed cross-runtime consumers. Event
Success moment choreography is authored in
`contracts/catalogs/event_success_moment_presentations.json` and emitted to
the existing Dart and Functions TypeScript generated-contract directories.
Its generator validation owns exhaustive moment coverage and the shared
timeline/seed fixture; generated outputs are never edited directly.
Event Success playbook shapes (capacity, run of show, structure defaults and
the plan-a-night formats) are authored in
`contracts/catalogs/event_success_playbook_shapes.json` and emitted the same
way; `tool/copy/sync_structured_domain_copy.dart` also reads that catalog to
fill the playbook library's numeric placeholders.

## Shared CLI Parsing

`tool/lib/cli_args.mjs` uses Node's built-in `node:util.parseArgs` for the
common `env`, `project`, emulator, JSON, help, and opt-in mutation flags used
by fourteen current data and intake commands. Strict callers can reject
positionals and project custom kebab-case flags to camel-case fields without
reimplementing token loops. Callers retain command-specific validation,
enum/path handling, subcommands, and every apply or production confirmation
boundary. Do not broaden this helper by moving product or remote-write policy
into a generic parser.

`meta:repository-root-hygiene` discovers every repository `*_baseline.json`
and requires an `owner` identifying its source document plus a `targetPhase` Markdown heading
reference. Fixture baselines obey the same rule. Baseline refreshers must emit
both fields; metadata belongs in the existing baseline, not a separate ledger.

## Flutter Test Evidence

`tool/test/flutter_coverage_report.mjs` converts `coverage/lcov.info` into
handwritten-code and top-level-feature visibility. It deliberately has no
aggregate percentage threshold and calls out that uninstrumented files do not
appear in LCOV.

`tool/test/check_flutter_test_size.mjs` keeps new and split Flutter test specs
at or below 1,200 lines. A longer one says why in a `// size-exemption:`
comment near its top, and none may pass 2,500. Git owns the current test filenames;
focused test runners and coverage output derive their input from source when
needed instead of maintaining a tracked cross-surface inventory.
The CI shard and coverage selectors fail when they resolve zero test files;
an empty selection is never reported as a green test run.

```sh
node --test tool/test/flutter_coverage_report.test.mjs
node tool/test/flutter_coverage_report.mjs --lcov coverage/lcov.info
node tool/test/check_flutter_test_size.mjs --check
```

## Flutter Source Budgets

`node tool/run.mjs check audit:flutter-source-size` enforces the architecture
owner's 800-line handwritten source budget across `lib/`, `apps/*/lib/`, packages, and Widgetbook.
The exact Field constructor facade has its approved 1,150-line ceiling; both
ordinary debt and the facade can only shrink. `apps/host/lib/routing/host_router.dart` is
exempt from the line budget: the route inventory requires every Host `GoRoute`
in that one file, so its length tracks route count rather than debt. Git comparison prevents manually
adding new or split oversized files to the legacy baseline. The check uses Node
and repository source directly, so it does not start a Flutter analyzer.

After a coherent split, run
`node tool/architecture/check_flutter_source_size.mjs --write-baseline` and
commit the reduction with the source changes. `--base` defaults to `origin/main`;
an unresolved comparison base fails closed. Generated source is excluded only
by the producer identities documented in
`docs/app_architecture.md#source-size-budgets`.

## Analyzer-Backed UI Gate

`node tool/ci/check_flutter_workspace_analysis.mjs` is the one fail-closed
repository analyzer command. It discovers every non-ignored `pubspec.yaml`,
resolves the root Dart workspace once plus each standalone nested package, then
analyzes every package with info diagnostics fatal, a few runs at a time.

The root run covers every workspace member that uses the root options and that
those options do not exclude: both apps and most of `packages/`. Those packages
are not analyzed again on their own. The rest, which are Catch UI, its tokens
and lints, Widgetbook and the widget-dedupe tool, each get their own run. The
root run lists the files it analyzed, and the gate fails if a tracked Dart file
it covers is missing from that list, so a package cannot drop out unnoticed.
The token package uses `dart analyze lib --fatal-infos`: a seeded unresolved
symbol proved that directory-wide `flutter analyze` can report success while
skipping this root-excluded workspace package.

This intentionally uses the Node standard library rather than adopting Melos.
Melos was evaluated, but Catch needs exhaustive package discovery and one
sequential command—not another package task graph—and the product application
still lives primarily in the root package. The small repository-specific
orchestrator therefore has less configuration and no additional bootstrap
dependency while its plan and nonzero-stop behavior remain unit tested.

Pass `--root-diagnostics-dir <directory>` to retain the root analyzer's machine
output and exit status from that same invocation. Flutter CI uses this output
for its all-rules lint gate and report; it never launches another root analyzer
just to collect diagnostic evidence. Plugin crashes and nonzero analysis still
fail before the output can authorize a successful gate.

The old UI/design shell scanners and their compatibility wrapper names are
retired. Matching policy lives in `packages/catch_ui_lints`; CI collects one
repository-root census through `tool/ci/complete_dart_analysis.mjs` and
`tool/check_catch_ui_lint_drift.sh` projects focused reports or enforces the
complete zero-diagnostic invariant. In this workspace,
`flutter analyze` and `dart analyze lib` do not load the Catch plugin; never
use either command as proof that a Catch UI rule is clean.

Phase 5 also retired the broad `tool/scan_architecture.py` report in favor of
the focused `catch_arch_*` lints and adopted-boundary, mutation-error, error-catalog,
source-size, and widget-classification gates. The three unreferenced Dart
personality/visual-review entrypoints are removed; Widgetbook goldens, UI
captures, and registered reference-screen comparisons own visual review.
Validators already executed by a canonical aggregate check are `internal` in
the manifest, so the same probes run without advertising duplicate check IDs.

Use `--summary` for review-friendly output, `--count` for cheap automated
checks that only need a numeric debt signal, and
`tool/check_catch_ui_lint_drift.sh --all --json <path>` when a cleanup pass
needs a reusable drift snapshot artifact with analyzer completion status.
The drift helper parses the machine analyzer diagnostic-code field; it must not
count `catch_*` text from filenames, symbol names, or diagnostic messages.

`bash tool/widget_cleanup_scan.sh --check` is the checked broad-cleanup gate:
any candidate in its eight regex-only categories fails, and it refuses to run
without `rg`, because a missing `rg` would read as a clean tree. Promoted categories
are analyzer rules with seeded fixture parity, and every Catch analyzer
diagnostic must remain at zero.

## Analyzer Plugin Lints

Catch-owned UI lints live in `packages/catch_ui_lints` and use Dart's
`analysis_server_plugin` API. They are enabled from the top-level `plugins`
section in `analysis_options.yaml`. The deterministic CLI load path is a
repository-root `dart analyze`; CI caches that one machine-diagnostic census
and applies each severity gate to the exact diagnostic-code field.
The Catch UI plugin runs across handwritten `lib/**` while exempting
`packages/catch_tokens/lib/**` token definitions, `packages/catch_ui/lib/src/foundations/**` foundations and `packages/platform/lib/theme/**` app adapters,
and generated code.

Smoke wrappers stay in `tool/` because CI needs deterministic proof that the
plugins are loaded:

- `tool/check_riverpod_lint.sh`
- `tool/check_catch_ui_lints.sh`

The canonical Catch UI drift reporter is
`tool/check_catch_ui_lint_drift.sh`; do not add diagnostic-specific wrapper
scripts around it.

The component registry generates the plugin steering tables and steering
probes through `tool/design/build_lint_enforcement_tables.mjs`. The
bidirectional coverage gate rejects undecided components, orphan codes, stale
generated output, and expired waivers. Cross-file shell/top-bar/state policy is
resolved by `tool/architecture/check_ui_composition_contracts.dart`.

## Where Enforcement Lives

- Analyzer diagnostics live in `packages/catch_ui_lints` and are probe-tested
  through `tool/check_catch_ui_lints.sh`.
- Repo architecture scanners live in `tool/architecture/*.mjs` and ship with
  Node `*.test.mjs` coverage.
- Dart classification scanners live in `tool/audit/*.dart`.
- Meta-gates that validate other tools live at the `tool/` root.
- Checks that need the Flutter toolchain gate directly in
  `.github/workflows/flutter-ci.yml`; pure Node and Bash gates run through
  `tools-ci.yml` manifest categories.

Composite Firestore query/index parity is owned by
`tool/contracts/check_firestore_query_indexes.mjs`. Repository query builders
declare ordered `firestore-index` contracts next to the query; the gate scans
handwritten Dart data repositories and the program/transport Functions modules.
It checks static backend query shapes and validates declared shapes against
`firestore.indexes.json`. Dynamic query additions need an explicit contract and
review. Block comments support readable multiline field lists. Run it through
`node tool/run.mjs check contracts:firestore-query-indexes`.

New scanners must ship with a manifest `role`, the rule they enforce, and a test
containing a known-bad fixture. A tool's `rules` entries hold the rule's `id`,
`title`, `appliesTo` paths and `instruction`; each rule sits on one active tool,
and any other tool that helps enforce it names the id in `alsoEnforces`.
`node tool/run.mjs check --manifest-only`, registered as `meta:tool-manifest`,
validates them, along with each tool's role and that a gate or ratchet has a
check that executes it.

## Riverpod Provider Graph

`tool/architecture/provider_graph.dart` parses every handwritten Dart AST under
`lib/` and `apps/*/lib/` and checks the live provider topology. Its deterministic JSON includes
generated and handwritten providers, aliases, families, consumers, provider
operations, overrides, and Riverpod experimental Mutations, but no generated
view is committed to the repository.

```sh
dart run tool/architecture/provider_graph.dart --check
dart run tool/architecture/provider_graph.dart --summary
dart run tool/architecture/provider_graph.dart --json
```

Architecture candidates are exhaustively reviewed by `// provider-graph:`
comments next to the code. The live gate rejects cycles, unresolved
provider-internal references, new unreviewed relationships, and obsolete review
entries. Redirect `--json` or `--summary` into `build/` when a temporary local or
CI artifact is useful.

## Repository Hygiene

`tool/repository_root_manifest.json` is the exact ownership contract for every
repository-root entry. It deliberately does not own a dependency graph; the
Harness component graph does. The gate rejects unclassified or multiply
classified entries, a returned duplicate relationship authority, prohibited
roots, unsafe cleanup targets, and machine-local Markdown links. Audit policies
identify generated/vendor trees reviewed as aggregate units. The cleaner is dry-run by default, preserves
tracked children in mixed retention directories, refuses candidate-root
symlinks while counting nested dependency symlinks without following them, and
rejects protected or path-escaping targets; mutation additionally requires an
explicit scope.

```sh
node tool/check_repository_root_hygiene.mjs
node --test tool/check_repository_root_hygiene.test.mjs
node tool/repository_hygiene.mjs --scope evidence --json
# Apply only after reviewing the dry-run output:
node tool/repository_hygiene.mjs --scope evidence --apply --json
```

## Git Reconciliation And Document-Version Gates

Large reconciliation merges use an exact four-tree classifier. It distinguishes
discarded sides from equivalent resolutions and requires a reasoned receipt for
every exact discard in strict mode:

```sh
node tool/git/audit_merge_drops.mjs \
  --base <merge-base> --ours <pre-merge-ours> \
  --theirs <integrated-tip> --merged <result> \
  --receipt <receipt.json> --strict --json
node --test tool/git/audit_merge_drops.test.mjs
```

Remote branch hygiene uses a separate read-only classifier. GitHub's native
delete-after-merge setting handles only the exact pull-request head; it cannot
recognize source branches integrated through a different branch, squash-era
tree equivalence, or abandoned code with no pull request. An age-only stale
branch action was rejected because it could delete the very undeployed work the
gate is meant to expose. The zero-dependency Git classifier therefore reports
ancestry, exact main-history trees, exact merged-PR tips, final changed-path
identity, open PRs, and review age. The daily Branch Hygiene workflow has
read-only contents permission; it reports safe candidates and fails on
abandoned code. The weekly Branch Prune workflow runs the same classifier with
`--prune`, which deletes each safe candidate only while the remote still points
at the audited tip. Heads and bases of open PRs and GitHub's
`gh-readonly-queue/` refs are never candidates. Abandoned branches are never
pruned; they stay on the daily report until someone salvages or discards them.

```sh
node tool/git/branch_hygiene.mjs --base origin/main --remote origin --json
node tool/git/branch_hygiene.mjs --base origin/main --local --json
```

Governed Markdown owns its identity, owner, and lifecycle in source
frontmatter; Git history owns its version and last-change date, so the check
rejects a `version` or `updated` field in the current tree. Identities must be
unique, and reviewed deletions are allowed without
a preparatory catalog or lifecycle edit. The target defaults to the working
tree; no parallel catalog or generated integration-state artifact is
maintained:

```sh
node tool/docs/check_doc_metadata.mjs --base origin/main
node tool/docs/check_doc_metadata.mjs --self-test
node --test tool/docs/check_doc_metadata.test.mjs
```

## Remote Ops Manifest

`tool/remote_ops_manifest.json` is the remote-operations index. It does not
deploy or mutate anything; it groups the existing tools, workflows, docs, and
manual console dependencies by blast radius. Keep it current when adding Firebase
deploy targets, data repair tools, App Check/App Store console steps, or CI/CD
workflows. Manual console entrypoints must include `owner`, `ticket`, and
`guardrail` metadata so unsafe additions cannot hide behind descriptive labels.

```sh
node tool/check_remote_ops_manifest.mjs --check
node tool/check_remote_ops_manifest.mjs --list
```

## Installable App Targets

`tool/app_targets.json` is the checked Consumer/Host × dev/prod target
matrix. Build wrappers and Apple flavor generation resolve identity from it;
the app-target gate reconciles the remaining native, Firebase, capability,
deep-link, force-update, and release surfaces. Each target has its own explicit
composition entrypoint (`main_<role>_<environment>.dart`); aggregate Android
build tasks and caller-supplied wrapper arguments that cannot resolve exactly
one target fail before compilation.

Real target identity or release-policy changes in `tool/app_targets.json`
remain high-risk: in `main` mode they still select the exact affected
role/platform builds.

```sh
node tool/platform/resolve_app_target.mjs --role host --environment prod
node tool/run.mjs check platform:app-targets
node tool/run.mjs check platform:verify-ios-release-identity
```

The release-identity verifier accepts an `.xcarchive`, extracted `.app`, or
signed `.ipa` and checks compiled target markers, version/build, embedded
Firebase identity and OAuth URL scheme, plus role-specific signed entitlements.
The fastlane iOS beta lane runs it on the exported IPA, including the deep code
signature, before anything uploads.

Mobile releases run through fastlane (`fastlane/Fastfile`). `Mobile Beta`
builds each app with `tool/flutter_with_env.sh`, runs the identity verifiers,
`validate_google_maps_config.mjs` and `platform:mobile-package-policy`, then
uploads to TestFlight internal testing or the Play internal track in the same
job. `Mobile Production` promotes a build testers already have, behind a
reviewer-gated environment, without rebuilding. `platform:app-targets` checks
both workflows and the Fastfile lanes against `releasePolicy` in
`tool/app_targets.json`. The operator guide is
[Mobile releases](../docs/release_operations.md#mobile-releases).

```sh
node tool/run.mjs check \
  platform:app-targets \
  platform:mobile-package-policy \
  platform:verify-ios-release-identity \
  platform:verify-android-release-identity
```

The Android package gate uses a checksum-pinned bundletool jar and compares the compiled
target, role, Firebase, Maps, debug, package, version, and upload-certificate
identity.

Do not add a bundle id, Firebase app id, native flavor, or store product only to
a workflow or platform file. Add it to the target contract and make the
consumer query or checker change in the same pass.

Every signed artifact is also checked by
`platform:mobile-package-policy`. The JSON receipt records compressed and
uncompressed size, archive entries, and compiled app-binary hashes. The policy
rejects fixture/demo assets, role-forbidden native plugins, size regressions,
and byte-identical Consumer/Host products. Its compressed-archive and expanded
payload budgets are deliberately separate, calibrated to signed integration
artifacts, and limited to 25% headroom. Neither number is an App Store Connect
or Play processed download/install estimate; store-displayed sizes must be
recorded as separate release evidence.

### Firebase deploy and client-callable gates

`tool/firebase/environment_readiness.json` declares target-specific remote
prerequisites. Its checker is offline by default in the tool manifest and can
run a metadata-only live probe after OIDC authentication. The live probe
resolves project ids from `.firebaserc`, lists enabled secret-version metadata,
verifies the default Functions runtime account has secret-level accessor IAM,
and reads Firestore TTL policy state. It never accesses secret payloads and has
no apply mode:

```sh
node tool/firebase/check_environment_readiness.mjs --manifest-only
node tool/firebase/check_environment_readiness.mjs \
  --env dev --targets functions:getCrossPathsSuggestions
```

`Deploy backend` (`.github/workflows/backend-deploy.yml`) runs this gate after
planning and parameter materialization and before any remote mutation. A
not-ready prerequisite stops the run; one the probe cannot confirm only warns.

The backend deploys from an exact `main` commit through `Deploy backend`.
- **Dev** deploys on every backend-relevant merge.
- **Prod** deploys automatically after dev succeeds.

Each environment's last deployed commit is its newest successful GitHub
deployment with task `deploy:backend`; see
`docs/release_operations.md`, "Deploy Backend".

Admin, standalone Host, and Marketing Hosting keep exact-artifact promotion. `_web-hosting-build.yml` produces one environment-
bound React or Host Flutter web bundle and `tool/ci/package_web_hosting.mjs` projects it into a
single-target, lifecycle-hook-free Firebase package with a strict file inventory.
`_web-hosting-promote.yml` downloads only the recorded artifact id, verifies the
GitHub ZIP digest plus source/workflow/run binding, verifies every package byte
before credentials and again immediately before mutation. It installs only the
pinned Firebase CLI before credentials; it never installs source dependencies,
rebuilds frontend bytes, or rematerializes organizer data. Recovery is terminal-source-
bound, current-main-only, and rejects older attempts at the same SHA.

`tool/firebase/plan_firebase_deploy_targets.mjs` is the pure planner behind
`tool/deploy_firebase_targets.sh`. It validates target syntax, expands logical
Functions from source exports, keeps exact `functions:<name>` targets, orders
selected stages as indexes → Functions → Firestore rules → Storage rules, and
fails empty plans before any remote command runs. The deploy wrapper
synchronizes live callable Cloud Run invoker bindings during the Functions
stage, after index readiness and before either rules stage.

`tool/firebase/check_rules_deployment_drift.mjs` is the read-only postcondition
for those rules stages. It compares normalized SHA-256 hashes of the exact
committed Firestore and Storage sources with the immutable ruleset source named
by each applicable active release. With `--env` it compares against the commit
of the environment's last delivered `deploy:backend` record, so a merged rules
change reads as pending until the daily deploy delivers it; the deploy workflow
verifies with `--against tree`. Missing credentials skip explicitly; once a
credential is present, authorization failures, missing releases, and drift fail.
The promotion workflow checks the exact approved source checkout rather than the
newer control-plane checkout.

`tool/firebase/client_callable_dependencies.json` declares production client
features that require a callable. The static checker reconciles the Dart define,
`AppConfig`, and Functions export. Release workflows add `--verify-live` so an
enabled dependency must reach the Firebase callable adapter before archive:

```sh
node --test tool/firebase/plan_firebase_deploy_targets.test.mjs
node tool/firebase/check_client_callable_dependencies.mjs \
  --role host --environment prod
```

Do not enable a production callable-backed client flag in the same release step
that first creates the backend. Deploy and prove the backend while the flag is
dark, then enable the client in a later merge.

`--from-source` derives the Functions client source references instead of
reading the hand list: any string literal in authored `lib/`, `website/src` or
`admin/src` source (generated and test files excluded) that names a Function
export. It fails offline when a literal `httpsCallable` call names something
`functions/src/index.ts` does not export, or when a client references a dormant
export. `check_deploy_parity.mjs --client-callables` compares that derived set
with one environment's deployed inventory, using the same metadata-only reads;
`--client-root` checks a newer client checkout against older deployed source.

`synthetic_backend_probe.mjs` signs in as a synthetic Host that manages a
synthetic organizer (both documents must carry `synthetic: true`) and runs the
Host app's rules-checked Firestore reads, plus two read callables outside
production, validating callable responses against the generated contracts. It
is a dry run unless `--apply`; production also needs `--allow-prod`, and runs
callables only with `--allow-prod-callables` because each writes the caller's
`rateLimits` counter.

```sh
node tool/firebase/check_client_callable_dependencies.mjs --from-source --surface website
node tool/firebase/check_deploy_parity.mjs --env prod --client-callables all --client-root .
node tool/firebase/synthetic_backend_probe.mjs --env dev --uid <uid> --organizer-id <id>
```

### What's live where

`tool/firebase/report_environment_parity.mjs` is the one on-demand answer to
"which features exist in which environment". It compares this checkout with
live dev and prod across deployable
Functions, deployed Functions params against the GitHub variable the next
deploy would materialize, GitHub environment variables and the jobs that read
them, composite indexes and field overrides, Firestore and Storage rules, the
dormant deploy policy, client callable gates, Remote Config, workflow-default
and Dart-define build modes, and hard-coded source release holds. It reuses the
deploy-parity, rules-drift, index-readiness/sanitizer, dormant-policy and
params modules, runs only allowlisted metadata reads, and prints identity
values as fingerprints. Nothing is stored; `--json` emits the full matrix.

`tool/firebase/environment_difference_policy.json` classifies every
environment-conditional switch as `identity`, `feature-gate` or
`release-state`. Environments may differ only in identity. A feature gate that
must temporarily differ needs one `allowedDifferences` entry with an owner,
reason, `CAT-` Linear ticket and unexpired date; the report marks every other
gate difference `UNDECLARED-DIFFERENCE`. `--policy-only` is the offline CI
guard: a new Functions param, workflow variable, Dart define or Remote Config
template key fails until it is classified, and an expired allowance fails
until the gate is flipped or renewed. Removed switches move to `retired`: they
may not reappear in source, the template or a workflow outside their listed
`allowedIn` sources, and the live report marks leftovers `RETIRED-STILL-LIVE`
so the owner can delete them. A retired key that older app builds still read
carries a `liveHold` instead: the report lists it as a retired gate still live
for old builds and flags `RETIRED-HOLD-BROKEN` if the held live value changes
or disappears.

```sh
node tool/firebase/report_environment_parity.mjs
node tool/firebase/report_environment_parity.mjs --surfaces remote-config,function-params --json
node tool/firebase/report_environment_parity.mjs --policy-only
```

## Dart Test Blast Radius

`tool/architecture/dart_blast_radius.mjs` measures how far a change in `lib/`
reaches into the Flutter tests. It reads the import, export and part directives
of tracked Dart files (conditional URIs included, `package:` URIs mapped to each
pubspec's `lib/`), takes each test file's closure, and reports the average
number of `lib/` libraries a test reaches. Re-run it after each import-graph cut
to see the effect. It approximates the selector in
`tool/harness/lib/flutter_test_selection.dart` and does not replace it.
Untracked generated files are missing, so its counts are lower bounds.

```bash
node tool/architecture/dart_blast_radius.mjs                       # average and top 20
node tool/architecture/dart_blast_radius.mjs --reach lib/a.dart     # tests reaching a file
node tool/architecture/dart_blast_radius.mjs --cut lib/a.dart:lib/b.dart --reach lib/c.dart
node tool/architecture/dart_blast_radius.mjs --chokepoints          # about 30 s
```

`--cut` takes `<from>:<to>` and measures the graph with that edge removed, so
you can price a cut before making it. `--chokepoints` ranks barrels (3+
exports), widely imported files (25+ importers) and hubs (60+ imports) by the
share of test-to-library reach lost if every edge into them is cut.

## Merge-Queue Entry Timings

`tool/ci/queue_entry_timings.mjs` measures where a merge-queue entry's time
goes. It is report only: `fetch` reads GitHub with `gh api` and saves one JSON
file, and `report` analyses that file offline.

```bash
node tool/ci/queue_entry_timings.mjs fetch --since 2026-11-15 --out build/ci/queue.json
node tool/ci/queue_entry_timings.mjs report --data build/ci/queue.json --split 2026-11-22T15:41:00Z
```

`fetch` saves every `merge_group` run of `ci.yml` since the date, each run's
jobs (`filter=all`), and each queued PR's timeline events
(`added_to_merge_queue`, `removed_from_merge_queue`, `merged`). That is one API
call per run and per PR, so a week of queue history takes a few minutes.
`fetch` saves its progress every 25 calls and resumes from `--out` when the
file exists. A completed run's jobs and a settled PR's timeline are reused, so a
rerun fetches only new or unfinished entries. `--fresh` ignores the old file.

For each run, `report` gives:

- the wait from enqueue to the run existing;
- the time to Required CI, which the queue merges on (the primary end point),
  and the time to the last job, which can be off the path;
- the critical-path job, meaning the last executed lane job before Required
  CI. The proof-reuse shadow's jobs (`Compute proof-reuse keys` and `Compare
  proof-reuse verdicts with the lanes`) run outside Required CI's needs, so they
  are never the critical path; since #2380 the comparison runs after every lane
  and would otherwise be "last" in many runs;
- the longest runner wait, macOS and Linux apart;
- the outcome, and any removal with its reason and actor.

Outcomes come from the PR timeline. GitHub writes `removed_from_merge_queue`
about a second before `merged` on every successful queue merge, so a removal
followed by `merged` within 60 s counts as merged. A run whose PR got a later
run on a new base, with no queue event in between, is `superseded`, because the
queue regrouped it. Removal causes are counted by failing job; Required CI is
left out, since it only aggregates the lanes.

`--split` compares before and after a change; give it the change's `merged_at`,
not its commit date, which a squash merge keeps from authoring. A period with fewer than
10 runs is marked thin. Queue rebuilds come from the runs alone: a run is
superseded when its PR gets a new run on another base before the old one
finished. A dataset without timelines reports everything except the enqueue
wait and removal causes, which show as "not measured", never as zero.

### Proof-reuse shadow in the timings report

`report --proof-reuse <dir>` adds the merge-queue proof-reuse shadow. It reads
every `proof-reuse-daily-<date>.json` in the directory, the daily artifacts of
the Proof reuse daily workflow (`tool/ci/proof_reuse_report.mjs`, schema
`proof-reuse-daily/1`). It refuses any other schema, and a file whose name and
date disagree. Download the artifacts into one directory and run:

```bash
node tool/ci/queue_entry_timings.mjs report --data build/ci/queue.json --proof-reuse build/ci/proof-reuse
```

Each day shows:

- the runner time that hits saved against the potential (`pr_subset` lanes);
- misses and potential misses;
- the unchecked numbers (a hit or miss whose hasher record was stale);
- cancelled runs and other runs without a report.

Runner time is summed job runtime, not wall-clock. The report also shows the
critical-path time that hits would have saved. For each run with a hit that
`--data` has jobs for, it takes the last gating finish (Required CI and the
shadow's own jobs excluded)
minus the last finish of the jobs left once the reused lanes' jobs are removed,
so a lane saves only when it finished last. Jobs that waited on a reused lane
keep their real times, so the figure is a lower bound. Checked and unchecked
hits are counted apart.

A day whose `runs` is not `runsWithVerdicts` plus its runs without a report,
or whose `cancelledRuns` differs from the cancelled runs it lists, is flagged
`PROBLEM`. A run and attempt already counted on an earlier day is skipped.
Without `--data`, only the proof-reuse section is printed, and every run with a
hit counts as not in the dataset.

## CI Network Retries

`tool/ci/retry_on_match.mjs` reruns a CI command only when it failed with
error text the call site names. It never retries on a non-zero exit alone,
so a real compile or test failure fails at once. Each `--match` quotes a
failure seen in a run, recorded next to the step. It makes up to 3 attempts,
30 s and then 90 s apart, and keeps the command's own exit code.

```bash
node tool/ci/retry_on_match.mjs --match 'Received status code 429 from server' \
  -- ./tool/flutter_with_env.sh dev build apk --debug
```

Current call sites: the two Android debug builds in
`.github/workflows/app-build-matrix.yml` (Maven Central HTTP 429). The
capture planner's `gh api` reads retry in
`tool/marketing/lib/capture_seeds.mjs` itself.

`tool/ci/prefetch_sqlite3_asset.mjs` covers a download no step can retry:
the `sqlite3` package's build hook fetches its native library from GitHub
during `flutter test`, and makes only one attempt. The tool downloads the
locked version's library for the runner, retrying on network errors, 429 and
5xx. It checks the file against the sha256 the package pins and writes it to
`.dart_tool/hooks_runner/shared/sqlite3/build/download-<hash8>/`, where the
hook reuses a verified copy (the package's `doc/hook.md`). Run it after
`flutter pub get`. If the layout is not what it expects, it warns and the
hook downloads as before.

## App Check Debug Tokens

Local simulator App Check debug tokens are registered through a narrow helper
that reads `FIREBASE_APP_CHECK_DEBUG_TOKEN` from the environment or `.env.local`
without printing it:

```sh
node tool/firebase/register_app_check_debug_token.mjs --env dev --role host --platform ios
./tool/run_host_dev_simulator.sh "iPhone 17 Pro"
```

Do not set `DISABLE_AUTH_APP_VERIFICATION_FOR_TESTING=true` for real
phone-number verification. That flag is only for Firebase test phone numbers.

## Cross Paths Demo Fixture

`demo_ops seed-cross-paths` is the guarded fixture builder for Cross Paths. It
selects one synthetic viewer and at most two compatible synthetic attendees,
creates a fresh synthetic event when necessary, and adds current event consent
plus fingerprint-bound showcase review state. Dev and emulator use remain
general. Production accepts only the pinned `cross_paths_mumbai_qa` world, its
three known identities, its one event, the hidden `courtside` organizer, and a
fictional Firebase test phone; every other production shape fails closed. Dry
run is the default and production additionally requires both explicit
production acknowledgements.

```sh
npm --prefix functions run build
node tool/demo/demo_ops.mjs seed-cross-paths --env dev --json
node tool/demo/demo_ops.mjs seed-cross-paths --env dev --apply
```

Synthetic metadata is decoded by the app and filtered from public organizer,
event-discovery, search, and Host event lists. Only the signed-in synthetic QA
viewer can recover its own signed-up fixture through personal-event
enrichment. Cleanup can preserve that single world with
`--keep-seed-prefixes cross_paths_mumbai_qa` while deleting older synthetic
data, including organizer mirrors.

Cross Paths no longer has a compile-time preview lab. Use the normal Consumer
build; the selected event, synthetic scope, layered consent, showcase review,
admission policy, and server-owned safety checks determine whether the pinned
fixture can appear.

## Sales Demo Persona Profile Projection

The sales demo persona catalog is projected into app-ready profile JSON before
UI capture, marketing, and golden-image consumers read it. The checked planned
asset projection lives at
`tool/demo/demo_seed/personas/us_nyc_sales_profile_projection.planned.json`.
The command requires explicit `--asset-statuses`; use `--allow-empty` only when
auditing an intentionally empty status slice.

```sh
node tool/demo/demo_ops.mjs persona-profile-projection --asset-statuses planned --output tool/demo/demo_seed/personas/us_nyc_sales_profile_projection.planned.json --check
node tool/demo/demo_ops.mjs persona-profile-projection --asset-statuses planned --output tool/demo/demo_seed/personas/us_nyc_sales_profile_projection.planned.json --update
```

## Route And Widget Inventories

Neither inventory is committed. `tool/ui_capture/check_route_inventory.mjs`
exports `buildInventory()`, and every reader (the screen, capture and Host
shell coverage checks, and the Dart composition gate through `--json`) derives
the routes from the route contract and the canonical routers on each run.
`--check` fails when the routers break an inventory rule. `--update` writes a
copy to `build/generated/route_inventory.json`.
`tool/design/generate_widget_catalog.mjs --check` enforces what the widget
inventory encodes (registry identity, ladder level and role for shared
Widgets, and the naming ratchet) against live source; `--write` also writes the
inventory to `build/generated/widget_catalog.md`. `docs/widget_catalog.md`
holds only authored usage decisions, and the doc-metadata check fails if a
generated inventory is committed there again. `tool/ci/generated_inventories.mjs`,
which materialized both into tracked files in CI, is retired.

## UI Audit

`node tool/ui_capture/audit/run.mjs --app host` (`ui-capture:audit`) renders
every Host catalog capture, and `--app consumer` every guest app capture, with
a measuring probe
(`packages/catch_test_support/lib/ui_captures/audit/ui_audit_probe.dart`) at
390x812 and 320x568, and wide entries at their own size, light theme. A page
that scrolls renders again as tall as its content, so the PNG and the
text-fit check cover the whole page; the report marks where the first screen
ends. The Node side scores each measurement against
`tool/ui_capture/audit/audit_rules.json`, which the design rulebook owns and
`audit_rules.schema.json` validates: no threshold lives in code. The `repeat`
check (`tool/ui_capture/audit/lib/repeat.mjs`) reports a name, date or place shown more than once on
a guest app screen; it leaves out the app's own wording by reading `app_en.arb`. The look
checks (`tool/ui_capture/audit/lib/looks.mjs`) report a list whose rows look different,
stacked switchers, too many text styles, text off a box's inner edge and one
control in two sizes. Output
goes to the ignored `build/ui_audit/<app>/<run-id>/`: per screen and width the
measurement JSON, the fit findings and a PNG, plus `report.json` and an
`index.html` that opens from disk. `--ids`, `--text-scale 1.3`,
`--baseline <run-dir|previous>` (what improved, regressed or is new, and which
pictures changed),
`--rescore <run-dir>` (new rules, no Flutter) and `--strict` (exit 1 on any
problem) are the main options; `--help` lists the rest. Its tests cover the
scoring, ranking, baseline diff, coverage and page.

`audit_counts.json` keeps today's number of findings per page and check; a page
is the first route a capture names. `--counts check` fails a full run in which
any page has more of any check, or a check has no number yet, and CI runs it for
both apps ("Score every app picture" in Flutter CI, with the pictures attached
when it fails). A page that has fewer passes with a line; `--counts lower` writes
the lower numbers, which is done now and then, not in every pull request. A
number goes up only by hand, with the reason in the pull request. Counts are
taken on Linux at 390x812, because text breaks elsewhere with a Mac's own font.
CI also draws every page with `--text-scale 2` and holds the words that are cut,
broken or run over there against `audit_counts_large_text.json`.

Every picture is drawn at one fixed moment, 27 October 2026 at 18:00 UTC, because
about ninety places in the apps ask the phone for the time. A small library does
that in the process that draws (`tool/ui_capture/audit/lib/fixed_clock.c`). It
needs Linux and a C compiler; without them the run says that its pictures show
the real time. `--clock <moment>` names another one. A run stops when `--baseline` names
one drawn at another moment. To find the
captures that read the phone's clock, draw one commit twice with two moments
and pass `--baseline <first run> --same-pictures` to the second: it fails and
names them.

`node tool/ui_capture/audit/old_ways.mjs` says, per folder of screens, how much
still uses a kit piece or option that a new piece replaces, and `--folder
<path>` says it per file. It reads the source and draws nothing. The list is
`tool/ui_capture/audit/old_ways.json`. With `--check`, a way with a limit
(`most`) fails above it and says what to use instead, so its count only goes
down. Lower `most` when it does. `fine` names the calls a piece belongs in,
such as an empty state handed to `CatchData.empty`, and `right` the files where
the old way is right: those are not counted. A way no screen uses any more
leaves the list for the `catch_replaced_pieces_rule` lint, which says it while
coding.

`dart run tool/design/check_kit_rules.dart` lists where the kit breaks its own
rules: a colour or a size written as a number, a constructor with more than 20
options, and an option no app passes. With `--check` each has a limit in
`tool/design/kit_rules.json`, which only goes down, and `kept` there names what is
right as it is, with the reason.

`dart run tool/design/check_repeated_code.dart` lists the longest runs of nine or
more lines that stand a second time somewhere (`--list 200` for more). With
`--check` it holds their sum against `tool/design/repeated_code.json`, apart for
the apps and for the web, and that only goes down. Comments, imports, lines of
brackets, generated files, tests and stories don't count.

## Marketing App Screenshot Context

Marketing app screenshots are tracked by `tool/marketing/capture_manifest.json`.
The `marketing-captures.yml` hosted macOS exporter accepts an exact source SHA
through manual dispatch, an explicit `capture:requested` label event on an
open same-repository PR into `main`, or an exact-source reusable CI call. It uploads all 12 validated canonical
exports without committing or publishing. The producer renders only invalid or
changed-input/font captures; reuse preserves the original PNG and render SHA,
while the v2 receipt records verification against the selected source SHA.
Website captions and destination metadata do not invalidate rendering.
Capture requests never start CI or
change merge authority. See
`docs/marketing_app_media_pipeline.md#hosted-export-cat159-enabling-slice`
for controller integration, exact event/source selection and artifact receipts. Its focused
wrapper/workflow checks run through `marketing:hosted-capture-export`.
`tool/marketing/import_hosted_captures.mjs --import` requires `CAPTURE_BINDING`,
`GITHUB_REPOSITORY`, `GITHUB_SHA` and read-only GitHub Actions access. It uses
Node, `gh` and Python 3's standard ZIP reader to validate the complete artifact
before replacing generated outputs. Consumers run it before dependency setup;
`--check-dist` verifies actual website build bytes before Hosting packaging.
Tools imports no captures and does not run the exporter or sync `--check`
commands, because app source moves ahead of the tracked images. The capture
producer runs those commands and the import above verifies them again before a
build. Tools keeps syntax, unit and Dart framing checks and
`--check-design-json`.
The Figma/AI-friendly metadata shape is checked into
`tool/marketing/app_screenshots_design_context.json` so downstream consumers do
not depend on ad hoc stdout.

```sh
node tool/marketing/export_app_screenshots.mjs --check
node tool/marketing/export_app_screenshots.mjs --check-design-json
node tool/marketing/export_app_screenshots.mjs --update-design-json
```

## Marketing Website Route Contracts

Public marketing website routes are tracked in `design/website/routes.json` and
validated against the React route shell, `website/src/content/meta.json`, its
runtime validator, and generated organizer listings.

```sh
node tool/marketing/check_website_routes.mjs --check
node --test tool/marketing/website_meta_contract.test.mjs
node tool/run.mjs check marketing:website-routes
```

Organizer listing generation produces two explicit projections: deployable
`website/src/generated/hostListings.json` excludes `catchDemo`, while
`hostListings.demo.json` includes demo records for Storybook and sales tooling.
`npm --workspace catch-marketing run check:organizer-listings` validates both.

## React Web Architecture Gates

The shared ESLint UI preset replaces the old raw-control and class-name scans.
Run `node tool/run.mjs check web:react-ui-lint` for both apps. Production
markup and JSX drawing props are refused, and so are inline disables and
suppression files. Table/image families wait for styled library components
under D17.

The React website/admin surfaces share scanners for route ownership, UI
primitive ownership, governed component families, and server-state ownership.
The query-state scanner is a plain gate: any feature controller or `use*` hook
loading/saving/submitting/in-flight state fails the check.

```sh
node tool/run.mjs check web:react-architecture-boundaries
node tool/run.mjs check web:react-ui-lint
node tool/run.mjs check web:react-component-governance
node tool/run.mjs check web:react-query-state
node tool/run.mjs check web:shared-ui-adoption
node tool/run.mjs check web:react-controller-test-targets
node tool/run.mjs check web:admin-pending-operations
node tool/run.mjs check web:react-dependency-graph
npm run web:ui:test
npm run web:ui:typecheck
```

`web:react-dependency-graph` derives the website/admin/web-ui topology live from
TypeScript ASTs. It blocks unresolved repo-local imports, direct
website-to-admin dependencies, and runtime cycles. Type-only cycles remain
visible without blocking the check. No generated graph view is committed;
use `--summary` or `--json` for deterministic on-demand evidence and redirect it
into `build/` when a temporary artifact is useful.

`web:shared-ui-adoption` reconciles the cross-surface decision tracker with
website/admin runtime exports and `@catch/web-ui`. Adopted entries must be used
through both surface adapters. The same gate also preserves the shared focus,
accessible table/field/button contracts, and package CI path coverage. It also
refuses, by name, a T1 contract without a drawn React component, a headless
control, an unanswered Widgetbook state, a wrapper around a library component, a
shared component only one feature renders, and any stylesheet beside a page
(`tool/web/lib/react_consolidation_rule.mjs`). There is no list of allowed ones.

`web:react-controller-test-targets` requires a unit test that imports each
feature controller and mutation hook, normally beside it, without turning
aggregate coverage percentages into a brittle merge gate. No list names them.

`web:admin-pending-operations` names the write and submitted-query controllers
it guards. It requires each one to acquire and release the shared exclusive
lease, and verifies the workspace, navigation, link, unload, and
focused regression-test boundary remains installed.

Registry-ready Storybook stories also have deterministic desktop and mobile
image baselines under `design/visual_baselines/<surface>/<platform>/`. Build
the relevant Storybook before comparing or intentionally updating them:

```sh
npm --workspace catch-marketing run build:storybook
node tool/web/check_storybook_visuals.mjs --surface website --check
node tool/web/check_storybook_visuals.mjs --surface webui --check
npm --workspace catch-admin run build:storybook
node tool/web/check_storybook_visuals.mjs --surface admin --check
# What CI runs: list changed, missing and stale baselines without failing.
node tool/web/check_storybook_visuals.mjs --surface admin --report
# Limit a baseline update/check to task-owned registry entries in a dirty refactor.
node tool/web/check_storybook_visuals.mjs --surface admin --component route_inbox --update
```

Use repeatable `--component <registry-id>` filters to isolate a task-owned
visual check or baseline update. Use `--update` only after the target UI and
registry review states are final. The checker fixes both viewports, requests
reduced motion, waits for fonts, and compares only against the current
operating system's baselines. This separation is required because the product
intentionally uses `system-ui`, whose glyph metrics and rasterization differ
between Darwin and Linux. A mismatch writes both the rendered image and its
diff under `artifacts/visual-actuals/<surface>/<platform>/` and
`artifacts/visual-diffs/<surface>/<platform>/`.

On some Macs the capture browser is killed about 31 seconds after launch, so a
whole-surface local run dies partway. Run it in batches of about six
`--component` filters per command; each batch starts a fresh browser. A
batched `--update` does not delete stale baselines, so remove files for
deleted stories by hand. Linux baselines come from the runner, not a Mac.

A story that provably drifts a few tenths of a percent between identical
builds can take a scoped waiver instead of forcing a global threshold raise.
`tool/web/storybook_visual_thresholds.json` maps a built story id to its own
changed-pixel ratio with a required `surface`, evidence `reason`, and valid
`expires` date; the check fails on malformed entries and expired overrides so
waivers cannot rot silently. An override whose story is gone or no longer
registry-ready cannot fail anyone's PR: every mode ignores it with a notice that
names it, and a full `--update` removes it. A renamed story needs its override
re-keyed in the same PR, because the old key stops applying.

The Admin Website and Marketing Website workflows pin the blocking Linux
capture to Ubuntu 24.04. Their manual `workflow_dispatch` input
`update_visual_baselines=true` captures Linux baselines and uploads them as a
review artifact; it does not commit them. Review that artifact before replacing
`design/visual_baselines/<surface>/linux/`. Local Darwin updates remain useful
for local visual review but never substitute for the Linux CI baseline.

## Agent Harness

The permanent agent-facing layer is deliberately small. Git owns code, history,
branches, and worktrees. GitHub Actions owns shared checks, artifacts,
approvals, and deployments. Catch adds three pieces.

First, `tool/harness.mjs explain|plan` maps explicit paths or a Git diff through
the Catch component graph. The planner selects existing checks and safe
compile-codegen freshness verification, but it never executes them, coordinates
agents, or records execution history.

```sh
node tool/harness.mjs explain --base origin/main --head HEAD --json
node tool/harness.mjs plan --base origin/main --head HEAD --json
```

Second, `tool/agent/context_pack.mjs` is optional, read-only orientation for
broad work. It prints owner docs, matching project skills, source rules, and
suggested checks to stdout. It does not write a context artifact or gate work.
Its logical repository snapshot excludes paths owned by registered nested
worktrees using `git worktree list --porcelain`; those separate checkouts never
become malformed untracked paths in the current checkout.

```sh
node tool/agent/context_pack.mjs --task <label> --paths <path[,path...]>
```

Third, `tool/git/worktree_guard.mjs` is the thin creation and safety wrapper for
new task worktrees. After an explicit `git fetch origin main`, `start` requires
the exact fetched `origin/main` commit and rejects overlap with another active
local claimed-path set. Continue explicitly requested non-main work in its
existing worktree instead of using an ambient branch as a new base. `doctor`
reports dirty and out-of-scope work. `start` also refuses lifecycle files that differ from fetched main in
its launcher; refresh a stale primary checkout safely and reread the new task's
instructions. Plain `finish` refuses claim-only closeout. `finish --retain
--reason <blocker-and-next-action>` checks clean/pushed work, retains its original
claim, and reports handoff readiness rather than retirement.
`finish --abandon --reason <why>` releases a deliberately superseded claim only when its worktree is clean, retaining an attributable
local record under Git's common directory. `stale` reports candidates and
never deletes them. After merge/release acceptance, `retire` checks the exact
owned task/head against current remote main, proves ancestry or exact squash
path equivalence, and verifies unique history has a live remote recovery ref.
Dirty, untracked and ignored files block removal. Ignored output is reported
by directory root rather than every dependency file, keeping large installs
within the subprocess output limit. Review and dispose of proven generated
caches in the same closeout, preserve unique files, then retry retirement.
Keep the claim until admitted `retire --apply` confirms ordinary non-forced Git removal; all refs and stashes
remain preserved. Current external acceptance, owners/cross-clone claims,
users/runtime consumers and deletion authority are explicit manual checks in
`docs/agent_operating_model.md#completion`, identified by `--by` and `--clearance`.

```sh
node tool/git/worktree_guard.mjs start \
  --task-id <task-id> --base-sha <40-character-sha> --paths <paths>
node tool/git/worktree_guard.mjs doctor --worktree <path>
node tool/git/worktree_guard.mjs finish --worktree <path> \
  --retain --reason <blocker-and-next-action>
node tool/git/worktree_guard.mjs finish --worktree <path> \
  --abandon --reason <why> [--by <identity>]
node tool/git/worktree_guard.mjs stale --stale-days 7
node tool/git/worktree_guard.mjs retire \
  --task-id <task-id> --worktree <path> --head-sha <task-head> \
  --accepted-sha <verified-integrating-commit> \
  --by <task-owner> --clearance <current-acceptance-ownership-and-recovery-evidence>
# Repeat the exact report command with --apply only in its normal cleanup slot.
```

Fourth, `tool/git/sweep_merged_worktrees.mjs` is the routine cleanup every
session runs first. It reports every linked worktree and, with `--apply`,
removes the clean, idle, unused ones whose HEAD is in `origin/main` or is the
exact head of a merged PR (read through `gh`), releasing any guard claim first.
Removal is non-forced; branches, refs and stashes stay.

```sh
node tool/git/sweep_merged_worktrees.mjs            # report only
node tool/git/sweep_merged_worktrees.mjs --apply    # remove finished worktrees
```

The guard does not fetch, install dependencies, execute checks, push, merge,
delete refs, or authorize commands. Retirement uses read-only live ref queries
and refuses stale/unavailable remote evidence. Its local claims are disposable; Git
branches and commits remain authoritative.

Bootstrap requires an explicit target and fails before installing if omitted.
A newly created worktree contains tracked files only. `check_setup.mjs` says
what is missing (pinned tools, packages that match the lock files, generated
files), and with `--fix` it bootstraps only those families. Omit both for
dependency-free checks:

```sh
node tool/env/check_setup.mjs --fix --only root,functions   # or flutter, or no --only for all
bash tool/git/bootstrap_worktree.sh --target root
bash tool/git/bootstrap_worktree.sh --target functions
bash tool/git/bootstrap_worktree.sh --target flutter
# Explicit --target all only when all three families are required.
```

Project commands (`tool/run.mjs`, the commit hook, bootstrap and the local PR
gates) find the Flutter and Java that `tool/ci/toolchain.env` pins, even when
another version is the machine's default. A command you type goes through two
small launchers, installed once per machine:

```sh
node tool/env/check_setup.mjs --launchers
```

After that a bare `flutter` or `dart` opens the version the nearest
`tool/ci/toolchain.env` pins, in every checkout and worktree, and the machine's
default anywhere else. If the pinned version isn't installed the command stops
and says so. The launchers live in `flutter-launcher` beside the SDKs, linked
from `~/.local/bin`, which has to come before any other Flutter on PATH; the
command says when it doesn't, and `check_setup.mjs` says what a bare command
would open. On a machine without them, for your own shell or one command:

```sh
eval "$(node tool/env/pinned_toolchain.mjs --shell)"
node tool/env/pinned_toolchain.mjs flutter test
```

Bootstrap installs with whatever `node` is on PATH. Cloud agent images can ship
a different major (Claude Code cloud sessions have Node 22), so the cloud
environment's setup script should run `bash tool/ci/install_pinned_node.sh`
from the repository first. It installs the latest release of the
`tool/ci/toolchain.env` `NODE_VERSION` major, verified against nodejs.org's
`SHASUMS256.txt`, into `~/.local/bin`, does nothing when that major is already
active, and fails if another Node still comes first on PATH.

The repo-managed hook at `tool/git/hooks/pre-commit` is installed per clone with
`git config core.hooksPath tool/git/hooks`. Its Node guard consumes
`component_graph.json#compileCodegen`, regenerates staged localization inputs,
formats staged Dart, and runs only the triggered committed-output freshness
checks. It never runs the analyzer or a broad test lane, and it refuses to
re-stage partially staged Dart files.

The same setting installs `commit-msg`, which refuses a message with a bare
`@name`; check a pull request's text the same way with
`node tool/ci/pr_text_guard.mjs --text body.md`. It also installs `post-merge`, `post-checkout` and `post-rewrite`.
They rewrite the untracked catch_ui export list
(`node tool/design/generate_catch_ui_barrel.mjs`) after every pull, checkout
and rebase, and never fail the git command. A clone without the hooks runs that
command itself; the Flutter entry points name it when the list is missing.

Repository hygiene (`tool/check_repository_root_hygiene.mjs`) keeps the
deleted `docs/audit_registry/` ledgers and `docs/agent_regression_ledger.json`
from returning. Active invariants belong in tests,
linters, component risk gates, or explicitly manual owner-runbook checks. Git
and CI provide the durable proof of work.

## Host Feature Responsibility Generator

`design/features/host_feature_responsibilities.json` defines the exact ordered
responsibility boundary for Today, Events, Audience, Inbox, and Organizer. It
is intentionally an index over the Host shell and typed route contract; it does
not duplicate their state or action algorithms.

The generator resolves referenced action-owner paths and symbols, verifies
owned and handoff routes, checks data-contract and focused-test paths, and
writes one `README.md` under each target `apps/host/lib/<destination>/` root. The
generated docs state whether the vertical slice is live or whether current code
still resides in named legacy roots. This makes migration state visible without
letting five handwritten summaries drift.

```sh
node tool/design/build_host_feature_responsibilities.mjs
node tool/design/build_host_feature_responsibilities.mjs --check
node tool/run.mjs check design:host-feature-responsibilities
```

The selected implementation uses the repository's existing Node/Ajv tooling
instead of adding a documentation framework. The JSON contract is
Catch-specific architecture policy, generation is deterministic and
network-free, and `design:host-feature-responsibilities` owns freshness.

## Design Tokens

The canonical UI primitive source is `design/tokens/catch.tokens.json`.
[Style Dictionary](https://styledictionary.com) reads and resolves it;
`tool/design_tokens/` holds the two formats that write the customer website
token CSS and the Flutter Dart constants in
`packages/catch_tokens/lib/generated/catch_design_tokens.g.dart`, and every
format rejects a value it cannot represent. Website font assets are copied
alongside. The Dart output goes through `dart format`, so generating still needs
the Dart SDK on `PATH`.
The Flutter-only `catch_tokens` workspace package exports these scales and its
handwritten semantic/component tokens to the apps and Widgetbook.

```sh
node tool/design_tokens.mjs
node tool/design_tokens.mjs --check
node tool/run.mjs run design:tokens
node tool/run.mjs check design:tokens
```

## Stable Root Entrypoints

These wrappers intentionally stay at the top level because CI, release runbooks,
or muscle memory already depend on them:

- `tool/check_data_contract.sh`
- `tool/check_catch_ui_lint_drift.sh`
- `tool/design_tokens.mjs`
- `tool/check_riverpod_lint.sh`
- `tool/check_catch_ui_lints.sh`
- `tool/deploy_firebase_targets.sh`
- `tool/firebase_with_env.sh`
- `tool/flutter_with_env.sh`
- `tool/use_firebase_environment.sh`
- `tool/validate_firebase_environment.sh`
- `tool/widget_cleanup_scan.sh`
- `tool/write_ios_maps_key_xcconfig.sh`

## Product Copy

Short Flutter UI copy is owned by `packages/l10n/lib/app_en.arb`. Structured content
that must remain usable by synchronous domain models is owned by locale JSON
under `copy/` and generates deterministic Dart. For Event Success
questionnaires:

`tool/copy/check_mobile_copy_ownership.dart` enforces that boundary across
widget arguments, copy-shaped constructor defaults and initializers,
presentation-state members, validator/share/status helpers, and Event Success
display enums. Its self-test seeds each supported AST shape plus technical and
diagnostic counterexamples. It has no baseline: any finding fails, and the
narrow allowlist is reserved for proven technical identifiers.

`tool/copy/check_mobile_copy_catalog.mjs` also rejects new ARB identifiers that
contain the generated `Visiblecopy` marker. Reviewed legacy exceptions live in
`tool/copy/mobile_copy_identifier_allowlist.json`; additions require an explicit
review instead of silently expanding the catalog.

```sh
node tool/copy/check_l10n_key_usage.mjs --check --json
node tool/run.mjs check copy:l10n-key-usage
node --test tool/copy/check_l10n_key_usage.test.mjs
```

The live key-usage scan reports exact handwritten Dart references, excludes
generated Dart, comments, and string contents, and fails on any orphan or
missing catalog getter. Use `--json` for ephemeral review evidence; do not
commit a generated usage snapshot.

```sh
node tool/copy/sync_event_success_questionnaires.mjs --write
node tool/run.mjs check copy:event-success-questionnaires
```

Event Success playbooks, coach guidance, and event-policy descriptions use the
same ownership model. Marketing edits `copy/structured_domain_copy_en.json`;
engineers edit typed structure templates only when the data model changes:

```sh
dart run tool/copy/sync_structured_domain_copy.dart --write
node tool/run.mjs check copy:structured-domain-content
```

Edit the JSON source, never the generated Dart file. The check validates stable
ids, non-empty text, and exact generated output.

## Adding Or Moving A Tool

1. Put the implementation in the narrowest matching category folder.
2. Add or update the tool's own file, `tool/manifest/tools/<category>.<name>.json`
   for the id `<category>:<name>` (the file name must match the id). The header,
   `tool/manifest/manifest.json`, holds only `version`, `updated` and
   `ciImpact`. Code that reads the manifest goes through
   `tool/lib/tools_manifest.mjs` (`loadToolsManifest`, `toolsManifestAt`,
   `isToolsManifestPath` and friends), never a file path; it combines the files
   with tools sorted by id and fails closed on a misnamed, orphan or malformed
   file. `node tool/lib/tools_manifest.mjs` prints the combined manifest, which
   is never committed.
3. Include at least one cheap `checks` command unless the tool is an interactive Flutter entrypoint.
4. Declare `ciRequirements.repositoryView: index` only when sparse Git-index
   visibility is sound; otherwise CI uses a full repository checkout.
5. Use `tool/lib/` helpers for repo paths, CLI flags, and Firebase project selection.
6. Run `node tool/run.mjs check --manifest-only` before opening a PR.

Every open entry declares its `surface`, what running its command can touch:

| Surface | Reaches |
|---|---|
| `local-read` | Reads the checkout only. |
| `local-writes-repo` | Changes tracked files, such as a generator's committed output. |
| `local-writes-scratch` | Writes only ignored or temporary files, such as build output. |
| `remote-read` | Reads a live system (Firebase, BigQuery, GitHub, a provider API). |
| `remote-write` | Changes a live system. |
| `remote-destructive` | Can delete from a live system. |
| `remote-deploy` | Ships code or configuration to a live system. |

`tool:runner` is `local-read`: each tool it dispatches carries its own surface.
A `remote-write`, `remote-destructive` or `remote-deploy` entry also records its
`guard`, what stops an accidental run:

| Guard | Meaning |
|---|---|
| `apply-flag` | Previews by default; writes only with `--apply` (or the opt-in flag `guardReason` names). |
| `apply-and-prod-flag` | As `apply-flag`, and production also needs `--allow-prod`. |
| `dispatch-workflow` | Runs only from the workflow in `guardWorkflow`, which must exist. |
| `none` | Nothing gates it; `guardReason` says why and how it is meant to run. |

New remote write tools should default to a dry run and take `apply-flag` or
`apply-and-prod-flag`. An active `operator`, and every active `remote-*` tool,
names its `runbook`: the document or workflow, optionally with a `#heading`
anchor, that says when and how to run it. The validator checks that the file
and the heading exist. Every `tool-id` entrypoint in
`tool/remote_ops_manifest.json` must be an open tool, a `remote-*` tool it lists
must be active, and an operation whose own safety is remote must list at least
one active `remote-*` tool; `meta:tool-manifest` checks this too.

## Tool Lifecycle

Every entry has a `status`. Only `active` tools run in CI and through
`node tool/run.mjs check`.

| Status | Meaning | File |
|---|---|---|
| `active` | Runs in CI: affected tools on pull requests and the queue, and every tool in its nightly bucket. | Exists |
| `internal`, `support` | A helper that an active owner checks or calls. | Exists |
| `completed` | Finished its job, and the file is kept, for example a one-off live operation kept for audit. | Exists |
| `retired` | Finished or superseded, and the file is deleted. | Deleted |

A `completed` or `retired` entry records `retiredOn` (`YYYY-MM-DD`) and a
`reason` that says why it closed and which check covers its job now. A
`retired` entry also records `lastCommit`, the full SHA of the last commit that
contained its file, so `git show <lastCommit>:<path>` recovers it. Closed
entries keep their id, category, path, role and description, and drop every
field that only matters to a run (`checks`, `impactPaths`, `alsoCheckIds`,
`ciRequirements`, `surface`, `guard` and the rest). Do not delete an entry when you delete its file:
retire it, so the record stays.

```sh
node tool/run.mjs list --closed            # completed and retired tools, with date and reason
node tool/run.mjs list --closed --json
```

Retire a tool when its job is done or another check enforces the same rule.
Name that check in the reason, and keep the evidence in the PR.

## Operator Runbooks

Runbooks for live-system tools that have no section elsewhere. Each tool's
`runbook` field in its `tool/manifest/tools/` file points at its heading here. Every
command below previews by default unless the section says otherwise; read the
preview before adding `--apply`.

### Ad audiences

`node tool/ads/apply_ad_audiences.mjs [--apply] [--json]` (`ads:audiences`,
guard `apply-flag`).

- **What it does:** plans the retargeting audiences in `tool/ads/ad_audiences.json`:
  Meta custom audiences (website visitors from the Pixel, the host lead form,
  Instagram and Page engagement) and Google remarketing lists from the Google
  tag. Only visitors who chose analytics and marketing in the cookie banner load
  those tags, so only they join the website audiences.
- **Apply:** `--apply` creates missing audiences, then attaches the Google lists
  to the host search campaign for observation only (they never narrow who sees
  the ads). It never changes or deletes an existing audience, so the Functions'
  "Catch | Active hosts" list is untouched. Meta's prospecting exclusions are
  named in `tool/ads/meta_campaigns.json` and applied by `ads:meta-campaigns`.
- **Credentials:** the same as the two campaign scripts. Tokens are never logged.
- **Check afterwards:** re-run without `--apply`; every audience should show `keep`.

### Google Ads campaigns

`node tool/ads/apply_google_campaigns.mjs [--apply] [--json]` (`ads:google-campaigns`,
guard `apply-flag`).

- **What it does:** plans the campaigns in `tool/ads/google_campaigns.json`.
  Locations come from the city catalog (`contracts/catalogs/markets.json`, each
  city's `ads` block). The default run reads the account and asks Google to
  validate every create and change request without making anything.
- **Config:** each ad gets the campaign's `sharedHeadlines` plus its ad group's
  `headlines` (15 at most, 30 characters each) and the `descriptions`.
  `sitelinks` (link text up to 25 characters, `description1` and
  `description2` up to 35, and a site `path`) and `callouts` (up to 25
  characters) are campaign-level assets. Sitelink and ad URLs are the brand
  package's web origin plus the path; the campaign's `finalUrlSuffix` adds the
  UTM tags to all of them.
- **Apply:** `--apply` creates missing campaigns, always paused, with their
  sitelinks and callouts. For an existing campaign it brings locations and
  negative keywords in line, sets each responsive search ad's headlines to the
  file's, and creates and links any sitelink or callout the campaign lacks,
  matched by its text, so a re-run adds nothing. It never changes an existing
  campaign's status, budget or bidding, never edits or unlinks an asset already
  on it, and only touches names under the policy's managed prefix. Enabling a
  campaign and any budget change after launch are the owner's call in the
  Google Ads console.
- **Credentials:** `GOOGLE_ADS_ACCESS_TOKEN`, or gcloud impersonating the ads
  service account the script names. The token is never logged.
- **Check afterwards:** re-run without `--apply`; every campaign should show
  `keep`.

### Firestore projection repairs

These four recompute a denormalised projection from its source documents.
Each takes `--env <dev|prod>` (or `--project <id>`), `--emulator` or
`--emulator-host <host>`, `--json`, and writes only with `--apply` (guard
`apply-flag`; apart from the programme counts, none of them has a separate
production flag, so name the environment explicitly).

| Tool | Command | Recomputes |
|---|---|---|
| `data:repair-club-hosts` | `node tool/data/recompute_organizer_host_profiles.mjs` | Club host fields (`ownerUserId`, `hostUserIds`, `hostProfiles`, `profileImageUrl`) from `hostProfiles/{uid}`, keeping a club's existing host snapshot when no host profile exists yet. |
| `data:repair-event-aggregates` | `node tool/data/recompute_event_aggregate_counts.mjs` | `events/{eventId}` counts from `eventBookings`: `bookedCount` and `genderCounts` (signed up plus attended), `checkedInCount` (attended), `waitlistedCount`. |
| `data:repair-organizer-follower-counts` | `node tool/data/recompute_organizer_follower_counts.mjs` | `organizers/{organizerId}.followerCount` from active `organizerFollows` edges. |
| `data:repair-organizer-program-counts` | `node tool/data/recompute_organizer_program_counts.mjs` | `organizerProgramViews/{programId}` list counts (`guestCount`, `repliedGuestCount`, `flyingInCount` and their fences) from `programGuests` and `programTravelLegs`, with the nightly recount's compiled code (build Functions first). It is the counts' backfill, and the one tool here that also needs `--allow-prod` to write prod (guard `apply-and-prod-flag`). |

- **Run order:** emulator or dev first, then the target environment without
  `--apply`. Read the summary of documents that would change, then re-run with
  `--apply`.
- **Credentials:** Application Default Credentials for the project, and the
  Functions dependencies (`npm --prefix functions ci`).
- **Check afterwards:** a second dry run reports no changes.

### Brand config publish

`node tool/firebase/create_config_brand.mjs [--env <env> | --all] [--apply [--allow-prod] | --verify]`
(`firebase:create-config-brand`, guard `apply-and-prod-flag`).

- **What it does:** publishes `packages/brand/brand.json` to the Firestore
  document `config/brand`. The default run prints the plan and the document.
  `--env` defaults to dev.
- **Normally automatic:** `brand-config-publish.yml` publishes on every merge
  to main that changes the brand record or its writer (dev, then prod, with the
  backend deploy's environment protection). Dispatch it to publish on demand
  rather than running the tool by hand.
- **Apply by hand:** `--apply` writes the document; production also needs
  `--allow-prod`.
- **Verify:** `--verify` reads the live document and fails if it differs from
  `brand.json`; run it after a publish. `--write-schema` regenerates
  `contracts/firestore/config_brand.schema.json` and touches nothing live.

### Functions deploy wrapper

`node tool/firebase_functions.mjs <deploy|logs> <dev|prod> [firebase args...] [--print]`
(`firebase:functions-environment-wrapper`, surface `remote-deploy`, guard
`none`).

- **What it does:** `deploy` runs `firebase deploy --only functions`, and
  `logs` runs `firebase functions:log`, through `tool/firebase_with_env.sh`
  for the named environment. Extra arguments pass through to the Firebase CLI.
- **No gate:** nothing confirms the deploy. Use `--print` to see the exact
  command first. Production Functions ship through
  `backend-deploy.yml`, which deploys the build CI tested (see
  [Deploy Backend](../docs/release_operations.md#deploy-backend)); use this
  wrapper for dev, for logs, or when that runbook says to.

### User analytics BigQuery

`analytics:deploy-user-bigquery` and `analytics:user-bigquery-live-status`
keep the user analytics warehouse (`catch_user_analytics`) and report on it.

- **Deploy:** `bash tool/analytics/deploy_user_analytics_bigquery.sh <env>`
  renames pre-organizer columns, runs the DDL and refreshes the mart by
  default (surface `remote-deploy`, guard `none`). Preview with `--dry-run`,
  which prints the commands and dry-runs the refresh query only.
  `--refresh-only` runs just the refresh, `--skip-refresh` just the DDL, and
  `--create-schedule` creates or updates the daily scheduled query (idempotent
  by display name).
- **Status:** `node tool/analytics/user_analytics_live_status.mjs [--env <env>] [--json]`
  (`remote-read`, default `--env prod`) checks the dataset, the
  `mart_user_analytics_daily` and `user_profile_exposure_events` tables, the
  scheduled query, and the deployed `getUserAnalytics` and
  `adminGetUserAnalytics` functions. It exits non-zero and lists what is
  missing.
- **Order:** deploy the warehouse, then the Functions that read it, then run
  the status check. Both need `bq` and `firebase` signed in to the project.

### Organizer listings projection

`npm --workspace catch-marketing run generate:organizer-listings`
(`marketing:generate-organizer-listings`, surface `remote-read`).

- **What it does:** projects approved organizer intake and seed organizer
  records into `website/src/generated/hostListings.json`, a committed file.
  Demo listings stay out of production; `generate:organizer-listings:demo`
  writes the separate Storybook projection.
- **Live read:** with `--firestore-project <project>` it reads canonical
  content and readiness from one Firestore snapshot, using Application Default
  Credentials and the Functions dependencies. `--check` validates the committed
  output and, with `--firestore-project`, reports drift without writing.
  `--readiness-receipt <path>` saves read-only evidence bound to that project
  and projection; the receipt cannot be reused to enable anything.
- **Writes:** only the output file in the checkout. Review its diff like any
  generated change.

### Listing program cohort report

`node tool/analytics/listing_program_report.mjs --env prod`
(`analytics:listing-program-report`, surface `remote-read`).

- **What it does:** counts, per `organizers.listingProgram.cohortId` and for
  all cohorts together, the organizers live, suspended and removed; claim
  requests by status; takedown requests by type for the cohort's organizers;
  requested and staff corrections; removals (remove-and-don't-list requests,
  one per organizer) in the last 7 and 30 days; and the indexed format pages
  in the cohort's cities. It also prints re-listing attempts blocked by active
  `listingSuppressions` cases and indexed format pages per city.
- **Pause thresholds (owner decision 8, 19 Nov 2026):** any legal notice (an
  order, trademark or copyright request), any impersonation claim, 2 or more
  removals in 7 days while the pilot rule is on, or more than 3% removals over
  30 days. A trigger prints `PAUSE RECOMMENDED` with the cohort and reason;
  the report pauses nothing. `--no-pilot` drops the 7-day rule after the pilot.
- **Reads:** Firestore with Application Default Credentials
  (`gcloud auth application-default login`) and the Functions dependencies
  (`npm --prefix functions ci`), through field masks, so no name or contact
  detail is fetched. It prints counts, cohort labels and city slugs only and
  never writes. `--json` prints the same report as JSON. `--env` or `--project`
  is required.

## PR validation and the merge queue

Every ready PR into `main` runs `CI` in parallel. A newer push or a
conversion to draft cancels that PR's older run, and drafts validate once they
are marked ready. A pull request runs only planning, workflow lint and the
semantic checks. It defers every lane: the plan lists them as
`queueDeferredCiTargets`, and the merge queue runs them on the exact combined
source before `main` moves. `tool/harness/verify_local.mjs` plans as the queue
does, so it runs them locally before you push. A lane that needs a Mac is listed
as `macDeferredCiTargets`; no routine run executes it. The
`Plan affected targets` job gives the early planner feedback within a minute; skipping
expensive jobs is never evidence that those jobs passed.

The Functions lane can narrow a `pr` plan, which only a local run makes now:
`tool/impact/functions_unit_test_selection.mjs` picks the node --test files the
change can reach from the same graph and data-path rules, and
`functions/scripts/run-tests.cjs` runs only those through
`CATCH_UNIT_TEST_SELECTION`. Shared inputs keep every test.

A `pr` plan also runs only the strict Firestore/Storage emulator tests the
change can reach. `tool/impact/emulator_test_selection.mjs` follows the
dependency-cruiser graph of `functions/src` and `functions/test`, plus index and
fixture files a test names as a string path. A contract change selects only the
tests that read that file (`tool/lib/contract_reads.mjs`: a whole-file path, a
join of literal segments, or `contractFixture("name")` / `contractFile("dir/x.json")`
from `functions/src/platform/testing/contractFixtures.ts`), tests whose sources read
contracts dynamically, and importers of the generated modules whose schema `$id`
names it; rules, `firebase.json`,
Functions package, TypeScript config and script changes keep the full list.
A change anywhere else in the repository (docs, `tool/`, `website/`, Flutter
`test/`) selects only the tests whose import tree can read it
(`tool/lib/functions_test_reads.mjs`). A file's reads are bounded when every
path it hands to `node:fs`, a third-party `readFile`, or a dynamic
`import()`/`require()` evaluates to string literals, a const that is the
file's only binding of its name, `__dirname`, `process.cwd()`, and
`path.join`/`path.resolve` of those. Every path-like literal in the file (one
with a slash or a file extension) also counts as a read, since it may reach a
reader elsewhere. A `// test-selection-reads: <roots>` comment, the same as
the Flutter declaration, bounds computed reads to those roots. A tree with an
unbounded read, a child process, or an import outside `functions/` keeps the
old broad rule: the test runs when its tree names the changed path's top-level
folder. `--explain` on `functions_unit_test_selection.mjs` says why each
selected test runs. `tool/impact/selection_replay.mjs --baseline <old
functions_test_selection.mjs>` replays recent `main` commits through two
selectors and lists every test the new one drops, with the reads that show it
can't read the change. `tool/ci/selection_miss_report.mjs` (the
`selection-miss` job of `Main CI alert`) checks failed nightly Functions tests against
the selection of the commits since the last green nightly and reports any that
none selected.
`functions/scripts/run-tests.cjs` honors the result through
`CATCH_TEST_SELECTION`; the merge queue, main and nightly run every listed test
(`--full`). With `--github-output` it also writes the emulator shards CI starts
(`emulatorShards` in `tool/lib/functions_test_selection.mjs`): none for zero
selected tests, one for up to 15, otherwise three.

A PR result does not need to stay current with `main`. The GitHub merge queue
validates each group's exact combined source with the same `Required CI`
aggregate (`merge_group` mode) before `main` moves, so two individually green
PRs cannot break `main` together. Queue a PR with
`gh pr merge <number> --auto --squash`; a failed group drops the failing PR and
retests the rest. Main validation, backend source approval and delivery
authority remain separate and retain their existing checks.

Read failed-job logs before rerunning, and push a reviewed repair batch once
rather than iterating on CI. Drafts with missing implementation stay drafts
until their stated scope is complete. Measure completed job runner time, reruns
and superseded work separately from queue and approval waits. Public
standard-runner usage and private billed usage must not be conflated when
reporting savings.

## Generated Contract Outputs

The schema contract outputs are generated, not tracked: `packages/platform/lib/schema_contracts/generated`, `packages/catch_*/lib/data/generated`, `functions/src/platform/generated` (except `brand.ts` and `notificationCopyEn.ts`), `admin/src/generated/contracts`, `tool/contracts/generated` and `website/src/shared/contracts/generated`. Bootstrapping a worktree generates them. Run `npm run generate:contracts` after a pull that touches `contracts/**` or the generator, and the IDE analyzer needs the Dart tree present. The pre-commit hook regenerates them when you stage an input.

Three more outputs are generated on demand, not tracked. Every workspace `flutter pub get` writes the Flutter localizations (`packages/l10n/lib/generated/app_localizations*.dart`) from `app_en.arb`; `node packages/l10n/generate.mjs` does the same alone. Run `flutter pub get` after a pull that removes them. The checks that read the route inventory and the widget inventory derive both from live source; `node tool/ui_capture/check_route_inventory.mjs --update` and `node tool/design/generate_widget_catalog.mjs --write` write copies to `build/generated/` for reading.

In CI, validation lanes use `.github/actions/generate-contracts-cached`, which
restores these outputs from a cache instead of regenerating them (about 28
seconds a job). The key hashes every generator input: `contracts/**`,
`tool/contracts/**`, `tool/lib/**`, the Functions manifest and lockfile, the
action and the Node version. Only the validation lanes listed in
`tool/ci/generate_contracts_cache.test.mjs` use it. Delivery, release,
manually dispatched workflows and `contracts-ci.yml` use
`.github/actions/generate-contracts`, which has no cache, so a ref they check
out can never write an entry; the cached action also skips the cache on a
manual dispatch or when the checkout is not the run's own commit. A hit still
installs the Functions dependencies, because the generated validators load from
`functions/node_modules`. The nightly run regenerates from scratch and fails if
the cached outputs differ, which would mean the key misses an input. The
tracked `brand.ts`, `notificationCopyEn.ts`, `marketCatalog.ts` and
`adminActionCatalog.ts` are never cached.
