Lays children out in a column or a row with a token gap.

**Registry:** `new · catch.stack` · Flutter and React: `CatchStack` · In this system: `Catch.Stack`

## When to use
Use instead of hand-written flex boxes. `gap="section"` gives 28 on phones and 40 wider.

## What you provide
`direction`, `gap`, `align`, `justify`, `wrap`, `equal`, `collapseBelow` (a row that stacks into a column below medium or expanded: two-column web sections on phones), `as`. On the web, `columns` (2, 3 or 4) sets equal cards in rows that step down with the stack's own width, to `compactColumns` (1 or 2) at its narrowest.

## How it adapts
The section gap follows the size class. An `equal` row is a grid, so padding inside a child never widens its share. Fields in a row grow to fill it.

## States and motion
Static.

<!-- generated:flutter:start -->
## Flutter

`catch.stack`:
- `CatchStack`

Flutter names the rail props `railWidth: CatchStackSize` (`narrow`, `wide`, `sidebar`, `fit`) and `railSide: CatchStackPlacement` (`start`, or `end` by default); the web's `CatchStackRailWidth` and `CatchStackRailSide` take the same values. A railed row has exactly two children and no `wrap` or `equal`.

A railed row top-aligns its two children unless `align` says otherwise, where the web grid stretches them; a `fit` rail centres them on both. Below `collapseBelow` the row stacks in child order, so a start rail comes first.

The web's `stickyRail` has no Flutter prop: the component lexicon caps booleans, and `wrap` and `equal` already take the two. A Flutter screen that needs a pinned rail scrolls the page child on its own instead.
<!-- generated:flutter:end -->

## Replaces
Every hand-written flex box.
