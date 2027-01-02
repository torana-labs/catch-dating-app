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
- `CatchStack.gridLine`
- `CatchStack.rail`

`CatchStack.rail(side:)` is two children on one line: the one on `side` keeps its own width, as the web's `railWidth="fit"` does, and the other takes the rest. The web's other rail widths, `collapseBelow`, `minShare` and `stickyRail` are the web's own: no app screen needs them.
<!-- generated:flutter:end -->

## Replaces
Every hand-written flex box.
