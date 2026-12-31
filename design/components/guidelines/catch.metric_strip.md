A number with a label: booked, checked in, revenue, teams.

**Registry:** `catch.metric_strip` · Flutter and React: `CatchStat` · In this system: `Catch.Stat`

## When to use
Use tiles for a row of key numbers on a dashboard; use `layout="inline"` inside spotlights and posters. Put several in a `CatchMetricSection`; never lay them out in rows by hand.

## What you provide
`label`, `value`, `note` with `noteTone`, `layout` (tile, inline), `meter`.

## How it adapts
A `CatchMetricSection` puts up to three tiles on a phone's line and more on a wide one, never one alone: four are two and two, five are two and three. Tiles on one line are the same height, and in the Host app no taller than the tallest needs. Tiles follow the tile rules; inline stats take the ink of what they sit on. `layout="fact"` is a small tile whose value is words (When · Tue 3 Nov · 7:30 PM), for the facts row on event pages.

## States and motion
Numbers can tick up on first view (set by the app; reduced motion shows the final value).

<!-- generated:flutter:start -->
## Flutter

`catch.metric_strip`:
- `CatchMetricTile.stat`
<!-- generated:flutter:end -->

## Replaces
HostStat and the metric strips.
