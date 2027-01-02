# Catch Tests

Git owns the test-file inventory. Use `git ls-files '*test*'` when you need a
current list; this document owns only the durable commands and testing policy.

## Standard suites

A bare `flutter` or `dart` opens the pinned version once
`node tool/env/check_setup.mjs --launchers` has run on this machine.

```sh
flutter test
node tool/test/run_flutter_tests.mjs packages/platform/test packages/catch_events/test
(cd apps/consumer && flutter test --concurrency=1)
(cd apps/host && flutter test --concurrency=1)
bash tool/test_app_shell_integration.sh
flutter test --concurrency=1 test/goldens
(cd packages/catch_ui && flutter test --concurrency=1)
node tool/run.mjs check test:flutter-test-size
(cd widgetbook && dart run build_runner build && flutter analyze --no-fatal-warnings --no-fatal-infos && flutter build web --release)
npm --prefix functions test
npm --prefix functions run test:rules
npm run web:typecheck
node tool/run.mjs check --category meta
```

A Dart test sits beside the code it tests: `apps/<app>/test/` and `packages/<package>/test/` mirror that package's `lib/` (without `src/`), so the test of `packages/catch_events/lib/data/event_repository.dart` is `packages/catch_events/test/data/event_repository_test.dart`. A test that uses several packages sits with the one that depends on the others. A test of a `catch_ui` component that needs Catch's theme, copy or the shared test helpers sits in `packages/platform/test/catch_ui/`. The root `test/` holds only checks of the whole repository, goldens and journeys. `node tool/architecture/move_tests.mjs --list` says where a test belongs. `tool/test/run_flutter_tests.mjs` runs repository paths, files or folders, each from its own package.

For Admin work, run `npm run check:admin` before pushing. It runs CI's Admin lane locally, reading the steps from `.github/workflows/react-surface-validation.yml`, plus the Admin checks in the contracts and operations lanes: the build with its import boundaries and bundle budget, unused code, Storybook accessibility and the visual report, the callable validators and the action catalog. It takes about 8 minutes; `-- --pr` skips the Storybook build and visual report, and `-- --only <text>` runs one step.

Before pushing any work for review, commit, then run `node tool/ci/local_pr_gates.mjs`. It runs what the merge queue will run for your change, as far as this machine can: pull requests themselves run only quick checks. [Test Before Pushing](docs/agent_operating_model.md#test-before-pushing) lists what a cloud session or a Linux machine cannot run. It uses the Flutter and Java this project pins, wherever they are on the machine. It runs `verify_local.mjs --preflight`, "Semantic checks" and "Committed Flutter generated outputs are current", whose steps it reads from `.github/workflows/ci.yml` and `flutter-ci.yml`, and "Tool checks (affected)" from `tools-ci.yml`, run against `origin/main`. It also runs the gates and test suites of every lane the queue would select (`tool/ci/local_lane_tests.mjs`): the Dart analysis, the Functions, emulator and Flutter tests, every app, Admin and website page, and the headless journeys. When Dart changed it also checks that new widgets are in the gallery and app words are managed copy. It ends with the ones this machine could not run. When the operations platform or a contract changed it runs that platform's own checks, which keep the assistant tool lists current. When the website, Admin or shared web code changed it runs that surface's unit tests and types. When a component changed it checks its record against the Dart code and the gallery page, and when the kit's code changed it runs the tests in `test/architecture`, `test/tool` and `test/tooling`. `--only fullrun` is the one to run before handing over a branch: in about six minutes it runs the checks that otherwise only GitHub's full run shows (`tool/ci/full_run_checks.mjs`: unused Dart code, page frames, providers, managed words, error words, unhandled reads, documents a script names, routes, and the shared web pieces against the kit), and says for each what to do. When what they draw changed it compares the kit's, the design sheet's, the apps' and the Widgetbook gallery's pictures with the committed ones and opens every gallery preview (macOS only), because CI compares those pictures only with a test build. The affected checks plan from commits, so uncommitted work is not in them; when the planner picks full mode (a tool or harness change), it runs every tool check, as CI does, through `node tool/ci/local_tool_matrix.mjs` (about 20 minutes, logs in `build/ci/local-tools/`). Otherwise it takes from several minutes to about two hours, depending on the lanes, and it ends by naming what failed; `--only preflight`, `--only semantic`, `--only generated`, `--only affected`, `--only operations`, `--only dart`, `--only kit`, `--only fullrun`, `--only web`, `--only pictures` or `--only lanes` runs one job, and `--list` prints the plan.

Use focused tests while iterating, then run the owning surface's full gate before handoff. Never run multiple Flutter analyzer/test processes concurrently. Add regression coverage beside the owned surface and make recurring architectural rules enforceable through the tool manifest.

## Area guides

Each guide owns one area's testing commands and policy. Add new guidance to the
guide that owns its area, not to this file.

| Area | Guide |
|---|---|
| Functions unit, emulator and contract-fixture tests; pull request selection | [docs/testing/functions.md](docs/testing/functions.md) |
| The sweep that calls every callable Function as every kind of person | [docs/testing/function_sweep.md](docs/testing/function_sweep.md) |
| The sweep that opens every Admin page, presses everything and fails every load | [docs/testing/screen_sweep.md](docs/testing/screen_sweep.md) |
| The weekly run that plants small mistakes to find code no test really checks | [docs/testing/planted_faults.md](docs/testing/planted_faults.md) |
| Flutter test selection, including "Filesystem reads" and `// test-selection-reads:` | [docs/testing/flutter_selection.md](docs/testing/flutter_selection.md) |
| Flutter package suites, iOS builds, goldens, native app-shell suites and Host journeys | [docs/testing/flutter_suites.md](docs/testing/flutter_suites.md) |
| Coverage reports and the Flutter test-size ceiling | [docs/testing/coverage.md](docs/testing/coverage.md) |
| Catch UI analyzer enforcement and the local CI gate list | [docs/testing/catch_ui.md](docs/testing/catch_ui.md) |

## Test and debug habits

- Put a new test next to the tests for the same behaviour, inside their
  `group` or `describe` block, never at the end of a shared test file. Parallel
  PRs that each append at the end of the same file conflict even when their
  tests are unrelated; tests placed beside their neighbours do not.
- Use `flushTestEventQueue` rather than a raw `Future<void>.delayed(Duration.zero)`
  when a test needs queued provider, stream or callback delivery.
- Give a custom tap target stable semantics, a label, a tooltip or a key that
  describes the user's action before writing a finder for it.
- When you edit Riverpod, Freezed, json_serializable or other `build_runner`
  sources, keep what `build_runner` generates rather than reverting hash or output
  churn. `dart run build_runner watch` suits a long clean-up loop.
- When someone is clicking through the app on a physical phone, run an interactive
  `flutter run` through `tool/flutter_with_env.sh`, keep stdin open for reload and
  restart, and read the fresh logs as your feedback.

## Generated Contract Outputs

The schema contract outputs are generated, not tracked: `packages/platform/lib/schema_contracts/generated`, `packages/catch_*/lib/data/generated`, `functions/src/platform/generated` (except `brand.ts` and `notificationCopyEn.ts`), `admin/src/generated/contracts`, `tool/contracts/generated` and `website/src/shared/contracts/generated`. Bootstrapping a worktree generates them. Run `npm run generate:contracts` after a pull that touches `contracts/**` or the generator, and the IDE analyzer needs the Dart tree present. The pre-commit hook regenerates them when you stage an input.

Three more outputs are generated on demand, not tracked. Every workspace `flutter pub get` writes the Flutter localizations (`packages/l10n/lib/generated/app_localizations*.dart`) from `app_en.arb`; `node packages/l10n/generate.mjs` does the same alone. Run `flutter pub get` after a pull that removes them. The checks that read the route inventory and the widget inventory derive both from live source; `node tool/ui_capture/check_route_inventory.mjs --update` and `node tool/design/generate_widget_catalog.mjs --write` write copies to `build/generated/` for reading.
