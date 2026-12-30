---
doc_id: agent_entrypoint
owner: agent_operating_model
status: active
---

# Catch Agent Entrypoint

This is a routing document. Git owns source, history, branches, and worktrees.
The Catch planner selects existing checks and delivery lanes, deterministic
tests and scanners prove correctness, and CI stores run evidence.

## Starting Loop

1. Run `git status --short` and preserve unrelated work. Then run
   `node tool/git/sweep_merged_worktrees.mjs --apply` from the primary
   checkout. It removes only clean, idle worktrees whose work is already in
   `origin/main` or merged by PR, so finished checkouts never pile up.
2. For every new task, fetch `origin/main` and create its branch/worktree from
   that exact commit through `node tool/git/worktree_guard.mjs start`. Never
   use the ambient checkout HEAD as a new-task base. Existing non-main work may
   be continued only in its existing worktree when the user explicitly asks
   to continue it.
3. Reread `AGENTS.md` and the changed surface owner in the newly created
   worktree; the instructions injected from an older checkout may be stale.
   Before launching a new task or maintenance command, compare the primary
   checkout's lifecycle files with fetched `origin/main`. If its `main` is
   behind, preserve unrelated work and fast-forward only when Git can do so
   safely; never reset, stash or discard work to refresh instructions. `start`
   refuses stale lifecycle files even when `--base-sha` is correct.
4. For broad work, inspect a read-only impact plan. Add the optional context
   guidance when owner-doc or check routing would help:

   ```sh
   node tool/harness.mjs plan --base <base> --head HEAD --json
   node tool/agent/context_pack.mjs --task <label> --paths <paths>
   ```

   Both commands are read-only with respect to the repository. The context
   guidance prints to stdout and is never a prerequisite for editing.
5. Run the focused checks selected by the changed surface. Use
   `node tool/run.mjs check <id...>` when a registered check exists.
6. Use a separate Git worktree for concurrent changes. New task worktrees use
   `node tool/git/worktree_guard.mjs start`; use `doctor|finish|retire|stale` for
   inspection and closeout.
   The parent reviews and integrates each result; Git, PR, and CI output are
   the evidence.

## Execution Venue And Handoff

Where tasks run, which dependency family to install, and how source is handed
off through an exact commit and PR are owned by
[`docs/agent_operating_model.md`](docs/agent_operating_model.md#execution-venue-and-source-handoff).
A blocked status names the exact commit, last observed command or CI run,
accountable owner and next action.

## Source-Of-Truth Routing

| Work type | Read first | Verification |
|---|---|---|
| Flutter architecture, controllers, async, errors, widget ownership | `docs/app_architecture.md` | Focused tests/analyzer and registered architecture checks |
| Documentation cleanup | `docs/README.md` | Source metadata, link/reference, and relevant owner checks |
| Design system or app UI | `docs/ui_rules.md`, `design/components/README.md` | Catch UI lint gate, the Host audit for Host screens, focused Flutter tests, before and after images when the look changes |
| Catch UI lint/composition | `docs/app_architecture.md`, `design/components/README.md`, `design/screens/README.md` | `bash tool/check_catch_ui_lints.sh` and relevant composition checks |
| Data contracts, Firestore, Functions | `docs/data_contracts.md`, `docs/backend_operation_catalog.md` | `./tool/check_data_contract.sh` when behavior changes |
| Durable operations workflows | `docs/operations_platform.md`, `contracts/operations/README.md` | Operations tests/checks plus focused Functions/admin checks |
| Release, deploy, CI, environments | `docs/release_operations.md`, `docs/web_surface_architecture.md` | Local CI-equivalent checks and exact workflow/deploy-state verification |
| React website/admin architecture | `docs/web_surface_architecture.md`, `docs/agent_skills/catch-react-surface-refactor.md` | Registered React boundary, primitive, component, test, typecheck, and build checks; before pushing Admin work, `npm run check:admin` runs CI's Admin lane locally |
| Marketing routes/components/SEO | `docs/marketing_website_architecture.md`, `design/website/routes.json`, `design/website/components.json` | Route/component/import checks and marketing typecheck/build |
| Widget consolidation or dedupe | `docs/design_parity/widget_consolidation/consolidation_rules.md`, `docs/design_parity/widget_consolidation/decisions.json` | Apply only exact K/R/D rules; escalate unmatched identity or visual trade-offs; keep the decision ledger current |
| Tooling or automation | `tool/README.md`, `tool/manifest/` (one file per tool) | `node tool/run.mjs check --manifest-only` plus focused tool tests |
| Parallel worktrees | `docs/agent_operating_model.md` | Ordinary Git plus the optional thin `tool/git/worktree_guard.mjs` safety wrapper |
| Tasks, plans, strategy, decisions | GitHub Issues in this repo for tasks (`status:`, `priority:` and `project:` labels, sub-issues, the torana-labs **Catch** board); [torana-labs/catch-knowledge](https://github.com/torana-labs/catch-knowledge) for plans, strategy, research and decisions that need not change with code | File and update issues, never repo task lists; Linear is retired (`migrated-from-linear` issues link to their originals) |

## Removed Evidence Layer

The legacy evidence ledgers under `docs/audit_registry/` and
`docs/agent_regression_ledger.json` are deleted;
`tool/check_repository_root_hygiene.mjs` fails if they return.
Any older instruction that requires those writes is superseded by this section.
Put a recurring safety rule in an executable test or scanner; use an expiring
waiver in the owning source document only when automation is not possible.
Store generated inventories and run evidence in ignored local output or
expiring CI artifacts when a consumer needs them, never in a replacement
repository ledger.

## Non-Negotiable Rules

- Prose is not enforcement. Repeated rules belong in tests, lints, scanners, or
  explicit manual review in the owning document.
- Broad tasks need a declared goal, scope, exclusions, checks, and acceptance.
- Do not create parallel architecture documents for the same concept.
- Preserve unrelated dirty work and never let a task's only copy remain
  uncommitted or unpushed.
- Before rewriting shared Git history, create a recoverable backup ref and
  verify the exact target.
- Do not run multiple Flutter analyzer/test processes concurrently.
- Do not add a new tracked evidence registry or generated history snapshot to
  replace the removed evidence.
- Use fictional names only. Real organisers, venues and brands live only in
  the production database: never put their names, social handles, URLs or
  scraped records in code, fixtures, stories, tests, docs, design packs,
  generated data, issues, PR text or commit messages. This repository is
  public. Use the fictional set in `tool/third_party_names_allowlist.json` and
  reserved domains (`.example`, `.test`, `example.com`); refer to a real
  organiser generically ("the Indore organiser") or by an opaque case id. Never
  write a bare `@name` in GitHub text, because it notifies that account; put
  code and placeholders in backticks. `meta:third-party-names` and the PR text
  guard enforce this
  ([details](docs/agent_operating_model.md#third-party-names)).

## Measure, Don't Assume

Every delivery incident in this repository so far has the same shape: something
trusted a *representation* of the system instead of the system. A branch named
`main` that was 17 commits behind origin. A rules file in the repo that did not
match the deployed ruleset. A migration receipt claiming completion while a live
dry-run showed five blockers. A spec citing a capability that exists nowhere in
the code. Each was resolved by measuring the thing itself.

- **Verify against the source, not a description of it.** Before acting on a
  claim about deployed config, remote state, data, or a symbol's existence,
  query it. `git rev-list --left-right origin/main...HEAD` before anything that
  publishes; the live API before trusting a checked-in rules file.
- **Read whole units.** A `grep -A 12` of a 32-line function, or the first 60
  lines of a 90-line report, has produced a confidently wrong conclusion more
  than once. Read the whole function, the whole report, the whole file.
- **Test before you push, and push once.** A pull request runs only quick
  checks; the full set runs in the merge queue, just before the merge. So run
  the affected checks in your own session, fix what they find, and push when the
  work is ready. Do not use GitHub to find failures.
  `node tool/ci/local_pr_gates.mjs` runs what the merge queue will run, as far as
  your machine can. The steps, and the checks a cloud session or a Linux machine
  cannot run, are in
  [`docs/agent_operating_model.md`](docs/agent_operating_model.md#test-before-pushing).
- **Derive the gates; do not recall them.** Run
  `node tool/harness/verify_local.mjs --base origin/main --list` to see the
  steps the merge queue will run for your change.
  Do not work from a remembered or copy-pasted gate list — every such list has
  drifted at least once. `flutter analyze` passing is not evidence CI will pass;
  CI uses `--fatal-infos` via
  `node tool/ci/check_flutter_workspace_analysis.mjs`.
- **Report pre-existing failures; do not inherit them.** A failure described as
  "known" in a prompt may have been fixed upstream and be failing only on your
  stale base. Check against the merge base before working around anything.
- **A prompt's diagnosis is a hypothesis.** If an instruction does not survive
  your own reading of the code, say so and stop rather than implementing it.
  Implementing an incorrect diagnosis has cost more here than asking has.
- **Commit incrementally.** Commit each coherent piece as it builds. Committed
  work survives an interrupted run; uncommitted work does not. Stage explicit
  paths — `git add -u` has silently dropped new files.

## Completion Standard

A local contribution is ready for handoff when its intended changes are present,
focused checks pass, compile-critical generated outputs are current, and the
exact commit is preserved. Open its PR with squash auto-merge already on,
unless the PR needs the owner's review, is a draft, or is stacked on a PR that
has not merged; the PR body says which exception applies (see
[`docs/agent_operating_model.md`](docs/agent_operating_model.md#execution-venue-and-source-handoff)).
Shipping, issue status and retirement of the task's
own worktree follow the mandatory checklist in
[`docs/agent_operating_model.md`](docs/agent_operating_model.md#completion).
A session that ends while its PR is still in the merge queue leaves its
worktree to the next session's sweep (Starting Loop step 1); that is expected.
Ordinary product work must not recreate or replace the removed evidence layer.

## Generated Contract Outputs

The schema contract outputs are generated, not tracked: `packages/platform/lib/schema_contracts/generated`, `packages/catch_*/lib/data/generated`, `functions/src/platform/generated` (except `brand.ts` and `notificationCopyEn.ts`), `admin/src/generated/contracts`, `tool/contracts/generated` and `website/src/shared/contracts/generated`. Bootstrapping a worktree generates them. Run `npm run generate:contracts` after a pull that touches `contracts/**` or the generator, and the IDE analyzer needs the Dart tree present. The pre-commit hook regenerates them when you stage an input.

Three more outputs are generated on demand, not tracked. Every workspace `flutter pub get` writes the Flutter localizations (`packages/l10n/lib/generated/app_localizations*.dart`) from `app_en.arb`; `node packages/l10n/generate.mjs` does the same alone. Run `flutter pub get` after a pull that removes them. The checks that read the route inventory and the widget inventory derive both from live source; `node tool/ui_capture/check_route_inventory.mjs --update` and `node tool/design/generate_widget_catalog.mjs --write` write copies to `build/generated/` for reading.
