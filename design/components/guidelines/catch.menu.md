Overflow actions behind a "More" button.

**Registry:** `catch.menu` · Flutter and React: `CatchMenu` · In this system: `Catch.Menu`

## When to use
Put rare or destructive actions here; keep the main action on the screen. A header has one overflow menu, and "…" is its only icon. It has sections of up to five: what is the reader's own, then what changes things for everyone, with the action that cannot be undone last and red.

## What you provide
`items` (label, icon, danger, onPressed), `label`, `defaultOpen`.

## How it adapts
A sheet on phones, a popover on wider screens. An overflow menu opens beside its button at every width and always stays inside the page.

## States and motion
Scales from its button over 160 ms.

<!-- generated:flutter:start -->
## Flutter

`catch.menu`:
- `CatchMenu`
- `CatchMenu.anchored`
<!-- generated:flutter:end -->

## Replaces
Overflow actions across the host screens.
