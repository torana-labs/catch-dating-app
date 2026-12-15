The scrolling content of a screen: gutters and the gap between sections.

**Registry:** `catch.screen_body` · Flutter and React: `CatchPageBody` · In this system: `Catch.ScreenBody`

## When to use
Put sections straight inside. Use `lane` for reading and forms.

## What you provide
`lane`, `rhythm` (section, tight, none), `bleed`. Flutter calls the rhythm `gap` and the bleed `gutter: false`.

`lane` is off by default, so the sections fill the gutters. Turn it on and each section is capped at the 600 reading lane (`layout.paneLane`) and centred once the window is wider than that.

## How it adapts
Gutters 20 / 32 / 48 (`layout.gutterCompact`, `gutterMedium`, `gutterExpanded`) and section gaps 28 / 40 by size class. Flutter reads the size class from the nearest `CatchRoot`; outside a root the gutters stay at the compact 20.

## States and motion
Pull to refresh in apps.

<!-- generated:flutter:start -->
## Flutter

`catch.screen_body`:
- `CatchPageBody`
- `CatchPageBody.formStep`
- `CatchPageBody.screen`
- `CatchPageBody.sliver`
- `CatchPageBody.slivers`
<!-- generated:flutter:end -->

## Replaces
Hand-set gutters and section gaps.
