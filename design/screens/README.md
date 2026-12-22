# Screen Composition Registry

`catch.screens.json` and the per-entry files under `registry/` bind each
public screen contract to its route inventory,
resolved Dart source, state controller, captures, sections, and three UI
enforcement columns:

- `shell` names the consumer, host, or standalone root and whether a nested
  Scaffold is intentionally allowed;
- `topBar` names the canonical chrome role/expression and owner;
- `statePolicy` names the loading/error/empty/data states the registered screen
  must own.

One file per entry keeps parallel screen PRs apart: a screen is
`registry/screens/<screen id>.json`, and a route's layout, layout-only or
imperative-page contract is `registry/layout_contracts/<routeId>.json`,
`registry/layout_only_routes/<routeId>.json` or
`registry/imperative_pages/<key>.json`. The file name must equal the entry's
key. `catch.screens.json` keeps only the shared fields. Every reader goes
through `tool/design/lib/screen_registries.mjs`, which merges the files and
fails on a duplicate key, a misnamed file or an entry left inline in the index;
the schema then validates the merged registry exactly as it validated the
single file. The top-bar registry
(`tool/design/screen_top_bar_contracts/`) and capture coverage
(`tool/ui_capture/capture_coverage/<routeId>.json`) are split the same way.
After merging a branch that still adds an entry inline, run
`node tool/design/lib/screen_registries.mjs --split` to move it to its file.

Run both gates after changing a screen or route composition:

```sh
node tool/design/check_screen_contracts.mjs --check
dart run tool/architecture/check_ui_composition_contracts.dart --check
```

The first checker validates route, capture, state, and component references.
The second resolves every production Dart source and fails missing symbols,
mismatched top-bar/state contracts, unauthorized Material Scaffold ownership,
or an unregistered named or imperative full-screen presentation. Named
GoRoutes bind through `layoutContracts` or `layoutOnlyRoutes`. Analyzer
discovery covers every full-screen `PageRoute` construction form, but the
imperative inventory and `imperativePageContracts` support only direct
`MaterialPageRoute` construction, with every call site in the route inventory
that `tool/ui_capture/check_route_inventory.mjs` derives from live source on
each check. Aliases, constructor tear-offs,
factories/wrappers, `CupertinoPageRoute`, `PageRouteBuilder`, and subclasses
fail closed rather than bypassing the inventory. New screen contracts must add
all three enforcement columns in the same change.

For each registered layout owner, `family` plus `bodyGeometry` deterministically
selects the body boundary; there is no second body-owner field to drift. Every
owner draws `CatchScreen` (or `CatchViewScreen`, which switches peer views
inside one `CatchScreen`), and the body picks its `CatchPageBody` recipe. The
analyzer follows the owner declaration's actual build/return tree and requires
branch-universal static proof across every statically reachable
widget-producing terminal. It treats every reachable conditional or switch arm
as possible, follows approved builder callbacks and local helpers/values, and
accepts only registered same-family delegates. A canonical screen hidden in an
unused helper cannot satisfy the contract, and a behavior callback cannot
disguise a rogue branch.

The complementary widget-classification and new-widget gates scan the shared
packages (`packages/catch_ui/lib/**`, `packages/platform/lib/**`,
`packages/catch_pages/lib/**` and each context's `packages/catch_*/lib/**`),
`apps/consumer/lib/**`, and `apps/host/lib/**` as one production namespace.
They resolve indirect widget subclasses transitively and reject exact or
ungoverned normalized public-name collisions across roots. Generated
exclusions are narrow (`.g.dart`, `.freezed.dart`, and named localization
outputs), not directory-wide.

A screen contract governs composition; a feature contract adds
state/action/evidence orchestration.

## Adding a route

When `apps/consumer/lib/routing/consumer_router.dart` or
`apps/host/lib/routing/host_router.dart` changes, update the route-derived
design ledgers in the same PR:

1. Check that the route inventory still derives. Nothing commits it; every
   check that reads it derives it from the routers (`--list` prints the routes):

   ```bash
   node tool/ui_capture/check_route_inventory.mjs --check
   ```

2. Add or update the route in `design/screens/screen_coverage.json`. Although
   `planned` remains a design-parity lifecycle value, it cannot land through the
   zero-debt composition gate. A rendered route must be `contracted` or
   `excluded`; a redirect-only route must be `alias`.
3. Add or update the route's file, `tool/ui_capture/capture_coverage/<routeId>.json`,
   with one of the explicit capture decisions: `captured`, `alias`, `planned`,
   or `excluded`.
4. For a rendered `builder` or `pageBuilder` route, add a typed owner file
   under `design/screens/registry/`: `layout_contracts/<routeId>.json` for a
   contracted product screen or `layout_only_routes/<routeId>.json` for a
   rendered design-parity exclusion.
   Every registered owner declaration must be statically reachable from the
   generated presentation target, and every statically reachable
   widget-producing build/return terminal must resolve to the registered layout
   family. This is branch-universal static proof: the gate does not execute a
   condition to choose one likely arm, so all reachable arms must pass. Unused
   canonical helpers and behavior callbacks cannot satisfy the route.
5. For imperative full-screen navigation, add an `imperativePageContracts`
   target, `design/screens/registry/imperative_pages/<key>.json`; the route
   inventory derives the page from source. Analyzer discovery covers every
   `PageRoute` form, while the inventory supports only direct
   `MaterialPageRoute` construction. Aliases, constructor tear-offs,
   factories/wrappers, `CupertinoPageRoute`, `PageRouteBuilder`, and custom
   subclasses fail closed rather than creating an uninventoried screen.
6. For a redirect-only route, record `alias` coverage with its
   `canonicalRouteId` and no rendered owner. Add focused router coverage for the
   actual redirect result; the composition gate checks typed alias metadata but
   does not traverse redirect expressions.
7. For a new product screen, add the screen contract and its states in
   `design/screens/registry/screens/<screen id>.json`.
8. Run the route, capture and screen checks:

   ```bash
   node tool/run.mjs check ui-capture:route-inventory ui-capture:coverage design:screen-coverage design:screen-contracts
   ```

CI's Tools lane runs these four checks whenever a router changes, so new
product routes cannot pass CI without screen and capture coverage decisions.

The router remains the source for path inventory only. Rich design metadata
belongs in the portable `design/screens` ledgers so the
same contracts can serve Flutter, Widgetbook, website/social templates, and
future design-tool exports without making Dart routing the design source of
truth.

## State statuses

- `planned`: Known requirement; no implementation proof yet.
- `implemented`: Code path exists, but capture/preview/test proof is incomplete.
- `captured`: UI capture exists for the state.
- `tested`: Automated widget/unit/integration test covers the state.
- `ready`: State has implementation, useful visual proof, and relevant tests.
- `blocked`: State is blocked by missing fixture/data/tooling/design source.

A state can be `ready` with either a useful route capture or a useful preview,
but high-traffic P1 routes should eventually have both.

## Modeling screens and actions

- **Feature boundaries follow a user goal.** Group routes that share a user goal
  and overlapping data and actions, not a route, widget or class. A shared
  widget alone doesn't make one feature, and a separate URL alone doesn't split one.
- **Don't infer actions from capabilities.** A repository that can save doesn't
  mean the screen offers saving. Describe what production UI exposes.
- **Record decisions, not keystrokes.** Wizard moves, submissions and side effects
  are actions; text entry is form data governed by validators and schemas.
- **External effects finish when they finish.** Await directions or settings links,
  show a pending state, refuse duplicates, and report both a false result and a throw.
- **Name actions for what they do.** `show_support_guidance` closes a sheet and
  shows guidance, so it doesn't claim to open a support channel.
- **Implemented isn't reachable.** A previewed state with no route to it is
  unreachable debt, not live-flow coverage.
- **Two entry points, one decision.** When one implementation serves two routes
  for the same goal, keep their state lists separate and reuse the action names.
