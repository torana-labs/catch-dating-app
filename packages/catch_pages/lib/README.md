---
status: active
owner: app_architecture
---

# Shared Pages

`catch_pages` holds the pages both apps show: the event page, the organizer
page, sign-in and onboarding, the inbox and chat, the live room, check-in,
reviews and memberships, and the app frame with its routing and startup. Host
and consumer screens live in `apps/host/lib/` and `apps/consumer/lib/`;
domain and data live in the context packages, `packages/catch_<context>/lib/`.

- `<page>/`: a page's screens, view models and page state. A page imports
  contexts through their public API files and draws with `catch_ui`.
- `startup/` is a Widgetbook corpus source, so nothing moves into it
  mechanically.

The package may not depend on an app or on the root package:
`tool/platform/check_app_package_graph.mjs` holds it to its policy. Read the
Bounded Context Contract in `docs/app_architecture.md` before moving code.
