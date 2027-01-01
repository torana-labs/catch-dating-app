---
doc_id: widget_catalog
owner: recursive_audit_loop
status: active
---

# Widget Catalog

## Canonical Usage Decisions

Host bottom sheets use `CatchSheet.standard` for bounded whole-sheet scrolling,
keyboard clearance and shared header/body/footer geometry. Choices reuse
`CatchSelectionSheet` and `CatchMenuRow.sheet`; natural-height bodies do not own
vertical scrolling or viewport caps. Multi-select filters use wrapped
`CatchChoiceInput` groups and the shell-owned `pinFooter` option for a persistent
Close action. Native wheel and share-card recipes retain
their specific transaction and capture behavior.

Independent measurements use `CatchMetricTile.stat` in a `CatchStack` row with
`equal` set. Do not recreate
organizer summary strips or wrap the tile grid in a second surface. Large text
uses one column and natural-height labels. A missing number shows a dash; a
measured zero stays zero. R5 in `docs/ui_rules.md` owns which
box a group gets.

`CatchFieldStatus` is the single save-state input for all field recipes. Saving
locks disclosure controls and commit actions and supplies progress and
accessibility feedback. Direct text-input edit permissions remain caller-owned.

Disclosure controls use `CatchFieldMode` to distinguish local expansion from
caller-controlled expansion. Switching back to local ownership preserves the
last expansion. `inputActions` remains a caller-owned explicit-save editor.

Direct input completion uses Flutter's keyboard-action behavior. Callers that
need to retain focus, such as message composers, supply `onEditingComplete`;
`onSubmitted` receives the value afterward. Numeric typography uses native
`fontFeatures` instead of a separate typography flag.
`inputMode` reuses native text-input permissions for editing, focus and
selection. Display-only values stay outside the focus order; read-only inputs
can support selection or an explicit picker action.

`CatchFieldLabelTextMode` owns label visibility and optional wording. Content
and disclosure rows keep a visible label; direct inputs may hide it while
retaining one accessible native input name, including optional wording. The
mode does not change validation requirements or selection clearing.

L0 token definitions live in `packages/catch_tokens` and are consumed through
`package:catch_tokens/catch_tokens.dart`. Widgetbook foundation specimens in
`widgetbook/lib/foundation/specimens/` mount those same
production values. Theme wiring, typography, icons, motion, and bundled font assets now live
in `packages/catch_ui/lib/src/foundations`, consumed through
`package:catch_ui/catch_ui.dart`. `AppTheme` retains the app-specific activity
palette. Provider-free text/icon atoms, gaps, surfaces, image renderers and
interaction/layout primitives live in `catch_ui/src/primitives`.
Shared component and pattern widgets live in `catch_ui/src/components` and
`catch_ui/src/patterns`; domain and provider adapters remain app-owned.

`CatchBanner.statuses` (`packages/catch_ui/lib/src/components/catch_banner.dart`) owns durable
offline/rehearsal header anatomy, wrapping and 44 pt actions.
`CatchBannerStatusScope` publishes context without rendering it; canonical
screen owners consume it once below the complete title/tab header, preserve
the 16 pt standard body start and clear it for nested content. Features pass
`CatchBannerStatus` and `CatchBannerAction`, not a renderer or padding.
`CatchNoticeOverlay` now renders only the queued transient notice, never the
persistent context stack.

| Family | Use | Do not use |
|---|---|---|
| Screen composition | Every full-screen composition is one `CatchScreen` (top bar, body, dock, overlay; `.fullBleed` for a map, splash or welcome), or `CatchViewScreen` when it switches peer views in place. Only `CatchScreen` constructs Material `Scaffold`; it owns the safe areas, keyboard inset, primary scroll view and clearance above a floating bottom bar. The body picks a `CatchPageBody` recipe. Select one screen outside async state branches so loading, error, empty, and loaded content share its geometry. The composition gate verifies the screen expression and branch-universal ownership. | Do not compose a feature-local `Scaffold` + `SafeArea` + `CustomScrollView` + title padding + terminal spacer, override a root title style, or choose a different recipe for loading and loaded states. |
| Root and route headers | `CatchTopBar` draws every screen top in one title role (`titleTopBar`, 20 semibold, platform font) by depth: a tab root has nothing at its start, a pushed bar starts with back, a covering one with close. Every control (back, close, icons, labels) is 48 tall in the bar's one bordered capsule, never filled; the page's one solid button is its dock's. The context line above the title names the parent record; the status line sits under it. `CatchTopBarScope` makes toolbar actions bare glyphs for that capsule. Sizes and gaps live in `CatchTopBarTokens`. | No kicker on a tab root or a moment, no organizer name as context, no screen-chosen control size, color or shape, no hand-drawn back over a map (`CatchTopBarBackAction`), no screen-chosen title style or size. Review fresh renders before updating goldens. |
| Browse search | A permanently expanded browse input renders no empty trailing control and shows its clear control only while the query is non-empty. `onCloseSearch` belongs only to morphing `expanding` chrome where an empty expanded search can collapse. | Do not pass `onCloseSearch` to a fixed Customers-style expanded search merely to occupy the trailing slot. |
| `CatchSection` | The one way to group information: a title with one quiet action or a note, then rows on the page's edge with the section's lines between them, and an optional footer. Settings a switch turns on follow it in the same section. `container: CatchSectionVariant.tile` is only for one small form that repeats down a page. | Do not wrap it in side padding, a card or an outline, set its title in capitals, or indent dependent settings. |
| `CatchFieldLanes` | Use `.divided` for headerless sibling fields, `.single` for one ungrouped field, and `.custom` for a non-field body. Divided lanes inherit the responsive interaction policy and own canonical gutter and separators. | Do not override gutters or make a field paint its sibling divider. |
| `CatchEmptyState` | It is content, not a section decision. Inside a section, leave `surface: false` and let the enclosing section own padding and chrome. A standalone route/pane may opt into `surface: true` only when that bounded region itself is the approved surface. | Do not change containment because data is absent; empty state must inherit the same owner as loaded content. |
| Semantic borders | Choose `CatchBorderRole.separator`, `boundary`, `control`, `selected`, `focus`, `danger`, or `warning`; higher-level primitives own interaction mapping. Focus is 2 px, selected/status is 1.5 px, and resting lines are 1 px with theme-aware contrast. | Do not pair raw border colors and widths in product UI, change outline geometry for hover/press, or make an error/loading branch invent containment. |

The full widget inventory is generated from public production Widget
declarations, class documentation and `design/components/catch.components.json`,
and is not committed: run `node tool/design/generate_widget_catalog.mjs --write`
to read it at `build/generated/widget_catalog.md`. `--check` enforces what it
encodes against live source. Undocumented and unreviewed feature widgets remain
visible there. The new-widget gate checks source, registry and Widgetbook
identities without requiring a separate hand-authored table.

[CatchField doctrine](design_language.md#73-catchfield-doctrine) owns labelled
field behavior. [App architecture](app_architecture.md) owns layering and
naming; the [consolidation decisions](design_parity/widget_consolidation/decisions.json)
own active keep, replace and delete decisions. Git preserves former inventory
and candidate discussions; this document has no parallel status ledger.
