---
doc_id: parallel_lane_shared_files
owner: agent_operating_model
status: proposed
---

# Parallel Lanes Without Shared Files

On 19 Dec 2026 nearly every carried-screen PR waited its turn. Each PR edited
the same few files, and the worktree guard allows one claimant per file. Lanes
dropped and re-took claims all day, and one missed hand-off stalled a lane for
five hours. This plan removes the shared files from the path of adding a
`catch_ui` component, so that two lanes can each add one without touching a
common file. The build steps are tracked in a GitHub issue. This document holds
the design. Its durable parts move to `design/components/README.md` and
`docs/app_architecture.md` when the build lands, and then this plan is deleted.

Counts come from `origin/main` at `53333f5c2a` (19 Dec 2026). "Commits a week"
counts commits to `main` from 12 to 19 Dec.

## The Files

| File | Commits a week | Why every lane edits it | Merge conflict today |
|---|---|---|---|
| `design/components/catch.components.json` | 50 | It is one record per component (94 records, 172 members) in one 26,000-line array, appended in no order. | Often: new records land at the same spot, and two edits to one record overlap. |
| `tool/architecture/carried_screens.json` | 49 | Each redraw dropped its entry. Retired by #3089, 20 Dec 2026. | Rarely (a blank line separated the entries), but the guard claim was exclusive. |
| `packages/catch_ui/lib/catch_ui.dart` | 18 | Every new component adds one sorted `export` line. | Only when two exports sort next to each other; the claim is the real cost. |
| `widgetbook/test/primitive_goldens_test.dart` | 24 | `hasLength(368)` pins the number of designated golden cases. | Always: both lanes change the same number, and the merged value is wrong for both. |
| `docs/app_architecture.md` | 42 | Path mentions after moves, and the closed role-noun list. | Rarely; the claim is the real cost. |
| `nx.json` | 17 | Package moves re-point Dart globs. | Not on the component path (see below). |

Build status, 20 Dec 2026: the carried list is retired (#3089), the registry
readers share one loader (#3093), the barrel generator is in (#3097), the golden
pin is replaced by a baseline check (#3100), and the registry is split one file
per record (#3101). The barrel is a tracked stub over a generated export list
(the PR that adds this line). The component matrix is written on demand
(#3174), and the schema enum owns the role nouns (the PR that adds this
clause). The dry run remains (#3075).

Two generated files also changed when a component was added: the committed
component matrix (5 a week, one table row per component; written on demand to
`build/generated/component_matrix.md` since #3174) and, when a record's
`enforcement` block changes,
`packages/catch_ui_lints/lib/src/catch_ui_rules_tables.g.dart` with
`tool/design/generated/enforcement_expectations.json` (3–4 a week).

## Readers And Writers

**Component registry.** Writers: `tool/design/import_ds_props.mjs` (rewrites
system blocks and guidelines), `tool/scaffold.mjs` (prints the record to add),
the screen-move mention rewrite (retired with the screen move by #3095), and
hand edits. Readers, 22 tools, each with
its own `readFileSync`:

- `tool/design/`: `build_lint_enforcement_tables`, `build_widget_similarity`,
  `check_component_contracts`, `check_component_enforcement_coverage`,
  `check_component_lexicon`, `check_library_shims`,
  `check_new_widget_inventory`, `check_screen_contracts`,
  `check_widget_classification`, `check_widgetbook_contract_refs`,
  `component_matrix`, `consolidation_gates`, `generate_field_inventory`,
  `generate_widget_catalog`, `generate_widget_classification`,
  `import_ds_props`, `lib/design_system_manifest` and
  `widgetbook_compare_server`, plus `tool/scaffold.mjs`.
- `tool/web/`: `check_react_component_governance`,
  `check_shared_web_ui_adoption` and `check_storybook_visuals`.
- `packages/web-ui/artifact/build.mjs` names the file only in a comment.

Ten `*.test.mjs` files build fixture registries. No Dart code reads the
registry; the lint plugin reads the generated tables. The `nx.json` inputs are
already `design/components/**/*`, so new files there need no glob change.
`catch.components.schema.json` validates the whole document.

**Carried list.** The gates are `catch_arch_stale_carry`
(`packages/catch_ui_lints/lib/src/catch_stale_carry_rule.dart`) and
`tool/design/check_library_shims.mjs`. These lint sources read it through
`migration_scope.dart` (`carriedFrom`, `carriedPath`, `zeroDrawingPath`):
`architecture_context_map`, `architecture_findings`,
`architecture_provider_free`, `catch_architecture_rules`,
`catch_new_root_shadow` and `catch_ui_rules`. Other readers:

- `test/tool/catch_new_root_scope_test.dart`;
- `screen_move_apply`, `screen_move_outputs`, `screen_move_rewrite` and
  `screen_move_verify` under `tool/architecture/lib/`, with
  `move_screens.test.mjs` (all retired by #3095);
- `tool/check_catch_ui_lints.sh` and `generate_widget_catalog.mjs`;
- four manifests: `architecture.screen-move` (retired by #3095), `design.library-shims`,
  `design.widget-catalog` and `lint.catch-ui-plugin-smoke`.

The only writer is the screen-move codemod. A redraw removes its entry by hand.

**Barrel.** These read it as a file: `check_library_shims.mjs`,
`component_matrix.mjs`, `screen_move_outputs.mjs` (retired by #3095), and the
tests `catch_architecture_rules_test.dart`, `move_screens.test.mjs` (retired),
`shadow_plan.test.mjs` and `ios_build_inputs.test.mjs`. The writer is
`tool/scaffold.mjs`, which inserts the export line. Every Dart consumer imports
it.

**Golden pin.** Only its own test reads it. `tool/scaffold.mjs` tells authors
to raise it. Three workflows run the test file.

## Recommendations

### Component registry: one file per record

```text
design/components/catch.components.json           header only: $schema, version,
                                                  sourceOfTruth, interactionContracts,
                                                  roleNounRedirects
design/components/catch/<id>.json                 one component, contract.members left out
design/components/catch/<id>/<member-id>.json     one member record
```

One loader, `tool/design/lib/component_registry.mjs`, assembles the same
`{...header, components: [...]}` object the readers parse today. It sorts the
components by file name, and each record's members by file name into
`contract.members`. Every reader calls it instead of reading the file. The
loader fails in three cases: a file's `id` differs from its name, a member's
`conceptId` names another folder, or a folder has no record. The schema
validates the assembled object, so every current rule still applies.

Members get their own files because they are the most common edit. `catch.field`
alone has 43, and the phone step, linked text and country picker each added
one. With per-component files alone, those lanes would still collide.

- **Conflict cost:** a new component is a new file, and so is a new member. Two
  lanes collide only when they edit the same record's own fields.
- **Guard cost:** a lane claims its exact files. Claims match by path prefix,
  so a lane never claims `design/components/catch/` as a folder.
- **Migration:** one PR.
  - A script splits the file, and each reader moves to the loader.
  - The proof: every generator's output, and every check's verdict on `main`,
    is byte-identical before and after.
  - The assembled order changes once, to sorted by id. Component order feeds
    the matrix rows and the lint tables, so the PR regenerates those outputs
    and shows that only their order changed.
  - `import_ds_props` and `scaffold` then write or print a single record file.

### Barrel: a tracked stub over a generated export list

Dart has no glob export, so any tracked list of exports is a common file. The
public barrel `packages/catch_ui/lib/catch_ui.dart` stays tracked, but shrinks
to a stub that no lane edits:

```dart
/// Catch shared presentation foundations, primitives, and components.
/// If the export below is missing or stale, run:
///   node tool/design/generate_catch_ui_barrel.mjs
library;

export 'src/generated/catch_ui_exports.dart';
```

`tool/design/generate_catch_ui_barrel.mjs` writes the untracked
`packages/catch_ui/lib/src/generated/catch_ui_exports.dart`. It exports every
library under `packages/catch_ui/lib/src/`, sorted, except:

- `part of` files (22 of today's 33 unexported files);
- libraries whose first line is `// catch_ui: internal` (the other 11);
- a library with `// catch_ui: export show A, B` (or `hide x`) on its first
  line, which is exported with that clause. Four exports need this today.

Each file then declares for itself whether it is public. The generator skips
`lib/src/generated/` itself. The output is not named `.g.dart`, so it stays
apart from build_runner outputs, which this repository tracks. `--check` fails if the file is missing
or differs from a fresh run. The readers call the generator in memory instead
of reading the file.

**A missing or stale file fails fast.**

- A missing file gives one "Target of URI doesn't exist" error, on the stub's
  export line, directly under the comment that names the command.
- The repository's own Flutter entry points run `--check` first, and exit with
  that command instead of a wall of "undefined name" errors:
  `tool/test/run_flutter_tests.mjs`,
  `tool/ci/check_flutter_workspace_analysis.mjs`, and `tool/run.mjs` for
  checks that run Dart.
- Repository hooks regenerate the file. The pre-commit hook does so when a
  `lib/src` file is staged, and new `post-merge`, `post-checkout` and
  `post-rewrite` hooks do so after every pull. The generator has no
  dependencies and runs in milliseconds.

**Where generation runs** (audited on `53333f5c2a`, 19 Dec 2026). Every CI job
that analyzes, tests or builds Flutter already generates the schema contract
outputs before its first Dart step, because the app does not compile without
them. A plain clone followed by `flutter pub get` already cannot analyze, for
the same reason. The barrel generator joins that step:

| Entry point | Today | Change |
|---|---|---|
| `bootstrap_worktree.sh` (local, Codex cloud VM) | generates contracts | add the barrel |
| Pre-commit hook | regenerates staged generator families | add the barrel family |
| `generate-contracts` and `generate-contracts-cached` actions | used by every job below | run the barrel generator after the cache restore, uncached |
| `flutter-ci.yml`: analysis-gates, app-package-tests, flutter-test-shards, generated-outputs, pr-headless-journeys | action | none |
| `mobile-beta.yml` android and ios (fastlane beta builds) | action | none |
| `app-build-matrix.yml` android, ios and web | action | none |
| `visual-integration-ci.yml` goldens, native-smoke (macOS) and headless-journeys | action | none |
| `widgetbook-golden-baselines.yml` render (macOS) | action | none |
| `marketing-captures.yml`, `marketing-captures-drift.yml` (macOS) | action | none |
| `ui-capture-render.yml` (macOS) | runs `generate_schema_contracts.mjs` directly | add the barrel line |
| `package-golden-baselines.yml` (macOS, `catch_ui` goldens) | no generation | add the barrel step |
| `ci.yml` source-preflight, `_web-hosting-build`, `host-website`, `react-surface-validation`, `release-readiness`, `test-read-map`, `tools-ci` | action | none |
| `mobile-production.yml`, `store-listing.yml` | promote existing builds and upload metadata; no Flutter compile | none |
| `app-check-watch.yml` (App Check provider probe) | no Flutter | none |

No entry point is left that cannot run generation, so the fallback is not
needed. The fallback would be a tracked generated barrel with a byte-for-byte
check: every lane would still write and claim it, and regenerate it after each
merge.

- **Conflict and guard cost:** none. No lane writes the stub or the generated
  file.
- **Residual:** a clone without the repository hooks shows "undefined name"
  for a component added upstream until generation runs. The same holds today
  for a contract change after a pull.
- **Migration:** two PRs. The first adds the generator, writing the tracked
  barrel, and `--check` proves it reproduces today's file byte for byte. The
  second adds the stub, untracks the export list, and wires every entry point
  in the table. Its PR body lists each entry point with the CI run that proves
  it.

### Golden pin: replace the count with a baseline check

The pin's comment says it pins "the reviewed designation inventory". In
practice an author raises it to whatever the test reports, so a reviewer sees
only that the net count changed. A PR that adds one case and silently drops
another passes it.

The replacement checks the corpus itself. Every committed file under
`test/goldens/baseline/widgetbook/corpus/` must be the
`<stem>[@2.0].<light|dark>.png` of a designated case, at a scale that case
renders. Partial sets fail too: light without dark, or `@2.0` without 1×.

A case can drop out of designation in several ways: an inventory key mismatch,
a component file moving outside the golden source roots (as in the maps move),
or a deleted use case. Each leaves orphan baselines and fails the test.
Removing a case on purpose means deleting its PNGs, which a reviewer sees in
the diff.

The test also asserts that every `@widgetbook.UseCase` row in the inventory
joins a generated registration. Today it skips unjoined rows silently, so a key
mismatch drops a case even when the case has no baselines yet. The existing
assertions stay: every registration is visited once, `selected` equals the
designated set, and the stems are unique.

- **Residual:** one gap remains. A new case whose baselines are not yet
  committed, and which leaves the golden source roots before they land, is not
  caught. The macOS lane lists it as `no baseline` in its report, as it does
  today. The pin missed this too, because the author raises the number.
- **Conflict and guard cost:** none. A new case adds only its own files.
- **Migration:** one PR to the test and to `scaffold.mjs`. Run the check
  against `main` first. Any orphans it finds are real drops, and each is fixed
  (re-designated, or deleted on purpose) before the check lands.

### Carried list: retire it with its gates

The list is down to two entries (`star_rating_row` and `phone_step`), and both
have PRs in flight. No new entry can appear. The codemod carries a moved file
only when its old path is outside both the new roots and `lib/contexts`, and
today `lib/` holds only `lib/contexts` and `lib/pages`. `lib/contexts` is
promoted to packages and never carried, and `lib/pages` is a new root. So once
the list is empty:

- delete `catch_arch_stale_carry`, the `carriedFrom`/`carriedPath` branches in
  the six lint sources above, the probe-run `carried_screens.json` fixtures,
  and the list itself;
- `check_library_shims.mjs` keeps every check and loses only its carried skip;
- `move_screens.mjs --plan` reports any file that would need a carry as an
  error to fix before the move, instead of writing an entry (the screen move
  has since retired, #3095);
- `docs/app_architecture.md` reduces "Carried screens" to one sentence of
  history.

Every new-root rule then holds for every file, which is stricter than today.

- **Conflict and guard cost:** none, because the file is gone.
- **Migration:** one PR, once `origin/main` shows `"carried": []`.

### Role nouns in `docs/app_architecture.md`

Done: the enum holds one noun per line, sorted, and the doc names it as the
owner. `component_naming.test.mjs` checks both.

`component_naming.test.mjs` requires the doc's closed role-noun list to equal
the schema enum, in order. Each new noun therefore edits both files, at the end
of a line in each. Instead, the doc should name the schema enum as the list's
owner rather than copy it, and the enum should hold one noun per line, sorted.

A new role noun still edits a shared file, and that is intended: the vocabulary
is closed, and growing it is a registry review. A component that reuses an
existing noun touches neither file.

The rest of the doc's churn is path mentions that moves rewrite. Those land in
separate hunks and merge cleanly, so they need no structural change.

### `nx.json` and the package graph

Package moves edit these files, not component additions.
`docs/agent_operating_model.md` already names `nx.json` as a hot file that the
integration owner sequences. One cheap change helps: point a web test's glob at
a folder rather than at one Dart file, as with the `lane-admin-design` glob
that #3064 changed.

### Generated outputs that a new component changes

- Done (#3174): the component matrix is an on-demand output,
  `build/generated/component_matrix.md`, like the widget and route
  inventories. `--check` keeps its validation (every system-table name has a
  record) without comparing against a tracked copy.
- The lint tables stay tracked, because the analyzer plugin needs them when it
  loads. They change only when an `enforcement` block changes, which is a
  registry review. A conflict there is resolved by regenerating.

## Proof

When the build is done, run a dry run from one `origin/main` commit:

- Branch A adds `CatchProbeAlpha` and branch B adds `CatchProbeBeta`, each
  through `tool/scaffold.mjs`, each with a registry file, a Widgetbook contract
  case and baselines.
- `git merge-tree --write-tree A B` reports no conflicts.
- The two branches' changed paths share no file.
- Both branches' gates pass on the merged tree.

Neither branch is pushed.
