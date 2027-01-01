What a list or screen says when there is nothing to show, or when loading failed.

**Registry:** `catch.empty_state · catch.error_state` · Flutter and React: `CatchEmptyState` · In this system: `Catch.EmptyState`

## When to use
Say what will appear and how to get it. Errors say what to try.

## What you provide
`kind` (empty, error, offline, no-results, done for a cleared queue), `icon`, `title`, `body`, `action`.

## How it adapts
Works on white and on tiles. In the apps an empty and a failed state share one layout: the icon in a grey circle, the title at 17, a sentence at 15 in the quieter ink, and one large button. Only a failure's icon is red.

## States and motion
Static.

<!-- generated:flutter:start -->
## Flutter

`catch.empty_state`:
- `CatchEmptyState`
`catch.error_state`:
- `CatchErrorState`
<!-- generated:flutter:end -->

## Replaces
Hand-drawn "Nothing yet" blocks.
