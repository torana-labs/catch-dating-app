Lays children out in a column or a row with a token gap.

**Registry:** `new · catch.stack` · Flutter and React: `CatchStack` · In this system: `Catch.Stack`

## When to use
Use instead of hand-written flex boxes. `gap="section"` gives 28 on phones and 40 wider.

## What you provide
`direction`, `gap`, `align`, `justify`, `wrap`, `equal`, `collapseBelow` (a row that stacks into a column below medium or expanded: two-column web sections on phones), `railWidth` and `railSide`, `as`.

`railWidth` (rows of two children) keeps one child at a fixed width while the other takes the rest: `narrow` 380 (`layout.stackRailNarrow`, a booking card), `wide` 420 (`layout.stackRailWide`, an organiser's rail), `sidebar` 240 (`layout.sidebar`, a rating beside its reviews) or `fit`, the rail's own width centred on the row (a field's submit button). `railSide` picks the rail: `end` (the last child) by default, or `start`. Pair a rail with `collapseBelow`; a collapsed rail row stacks in child order, so a start rail comes first.

## How it adapts
The section gap follows the size class. An `equal` row is a grid, so padding inside a child never widens its share. Fields in a row grow to fill it. A railed row top-aligns its two children in Flutter unless `align` says otherwise, where the web grid stretches them; a `fit` rail centres them on both.

The web's `stickyRail` (the rail pins below the top of the window while the page scrolls) has no Flutter prop: the component lexicon caps booleans and `wrap` and `equal` already take the two. A Flutter screen that needs a pinned rail scrolls the page child on its own instead.

## States and motion
Static.

<!-- generated:flutter:start -->
## Flutter

`catch.stack`:
- `CatchStack`
<!-- generated:flutter:end -->

## Replaces
Every hand-written flex box.
