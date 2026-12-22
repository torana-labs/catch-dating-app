---
status: active
---

# Shared Pages Code Map

Read `PROJECT_CONTEXT.md` first for the whole-app architecture and product
flow. Use `docs/app_architecture.md` as the canonical spec for feature, layer,
screen, controller, repository, async-state, error-surface, and widget
ownership. Use this file to route feature-specific code work without opening
broad audit history.

## Structure

`catch_pages` holds the pages both apps show: the event page, the organizer
page, sign-in and onboarding, the inbox and chat, the live room, check-in,
reviews and memberships, and the app frame with its routing and startup. Host
and consumer screens, view models and flow controllers live in
`apps/host/lib/` and `apps/consumer/lib/`. Every bounded context is its own
package, `packages/catch_<context>/lib/`, with a public API file
`<context>.dart`. `tool/architecture/context_map.json` declares the contexts
and their order, and the `catch_arch_*` lints fail on imports against it.
The root package holds no library code: a file under `lib/` fails. The
package may not depend on an app or on the root package:
`tool/platform/check_app_package_graph.mjs` holds it to its policy. Read the
Bounded Context Contract in `docs/app_architecture.md` (Adding a context)
before adding a context or moving code.

- `packages/catch_<context>/lib/domain`: Freezed models, enums, value objects,
  and pure domain helpers.
- `packages/catch_<context>/lib/data`: repositories, Firebase adapters, and
  Riverpod providers.
- `packages/catch_<context>/lib/actions` and `parts`: mutations with their
  controllers, and bindings from domain data to `catch_ui` components.
- `packages/catch_pages/lib/<page>`: screens, view models and page state both apps show.
  `startup/` is a Widgetbook corpus source, so nothing moves into it
  mechanically.

Current ownership clarifications:

- Cross-cutting analytics code lives in `packages/platform/lib/analytics`, not
  a context.
- Explore-owned search lives in `packages/catch_discovery/lib/data`.
- The calendar agenda route lives in `apps/consumer/lib/calendar`.
- The chat list lives in `packages/catch_pages/lib/inbox` and the consumer inbox screen in
  `apps/consumer/lib/chats`; match lifecycle models and repositories live in
  `packages/catch_connections`, and `apps/consumer/lib/catches` keeps the
  match screens.
- Event display helpers and platform seams that are not widgets live in
  `packages/catch_events/lib/domain` or `data`; shared event and activity
  visual primitives live in `packages/catch_events/lib/parts`.

Generated `*.g.dart`, `*.freezed.dart`, and Riverpod outputs live next to their
source files and should not be hand-edited.

## Reusable UI library surface

Import `package:catch_ui/catch_ui.dart` for extracted shared UI and
`package:catch_tokens/catch_tokens.dart` for semantic tokens. During Phase 3,
schema-coupled fields, sections, root-header composition, and form descriptors
still use their focused app imports. The unused app compatibility barrel has
been retired. Renderer scopes, gutter ownership, interaction-plane plumbing, and
contained focus surfaces remain implementation details even when Dart library
boundaries require a public symbol in their defining file. The Catch UI analyzer
plugin rejects feature-level construction of those internals and rejects
field-owned sibling dividers or explicit lane-gutter overrides.

## Feature READMEs

These feature-level docs carry local source-of-truth notes that used to live in
generic audit trackers:

| Area | Read before |
|---|---|
| `packages/catch_events/lib/README.md` | Changing the live event policy bundle, admission, pricing, waitlist, cancellation, settlement, or legacy-document compatibility. |
| `packages/catch_safety/lib/README.md` | Changing blocking, reporting, account deletion, safety rules, or deletion/anonymization behavior. |
| `packages/catch_profiles/lib/README.md` | Changing private profile identity fields, profile edit UI, public projection inputs, or profile schema migration. |
| `apps/host/lib/{today,events,organizer}/README.md`, `apps/host/lib/people/{audience,inbox}/README.md` | Changing a top-level Host destination, its route ownership, code-owner seams, cross-feature handoffs, or migration boundary. These five files are generated from `design/features/host_feature_responsibilities.json`; never edit them directly. |

## Audience documentation pilot

Read [Host Audience](../../../apps/host/lib/people/audience/README.md#product-guide) to answer product
questions about People, saved audiences, Forms, Responses, access, and Inbox
handoffs before expanding into implementation files. Its short answers and
source dependencies are authored in the existing Host responsibility contract;
the reference constraints are selected directly from JSON schemas.

```sh
node tool/design/build_host_feature_responsibilities.mjs --explain audience
node tool/design/build_host_feature_responsibilities.mjs --explain audience --question membership --json
node tool/design/build_host_feature_responsibilities.mjs --affected audience --base origin/main --json
```

The first two commands retrieve the guide without an LLM or a generated search
index. The third reports advisory section impact from both versions of the
explicit dependencies, including working changes. Existing registered generator
checks enforce reference validity and generated-output freshness. They do not
certify the prose, execute linked behavioral examples, or prove deployment.

## Cross-Cutting Docs

- `docs/app_architecture.md`: **canonical Flutter app architecture spec** —
  feature folder shape, dependency direction, screen/controller/repository
  ownership, async state boundaries, error surfaces, UI layout/scroll/sizing
  rules, widget ownership, controller patterns, and enforcement policy.
- `docs/ui_rules.md`: **the visual rules** — registers, page, top bar, text
  roles, blocks, rows, controls, badges, color, fit and states, each with its
  check.
- `docs/data_contracts.md`: Firestore documents, schema generation,
  relationship documents, migration policy, and rules-test workflow.
- `docs/backend_operation_catalog.md`: which writes are client-owned,
  callable-owned, trigger-owned, or server-only.
- `design/components/README.md`: the component registry and reusable component
  ownership.
- `docs/event_success.md`: live event-success architecture, contracts, QA, and
  product guardrails.

## Edit Policy

Keep business logic out of widgets when a feature controller, repository, or
domain helper already owns it. When changing a feature's persisted shape, update
the JSON schema/contracts first, regenerate outputs, and run the contract gate
documented in `docs/data_contracts.md`.
