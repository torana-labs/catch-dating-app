A number with a label: booked, checked in, revenue, teams.

**Registry:** `catch.metric_strip` · Flutter and React: `CatchStat` · In this system: `Catch.Stat`

## When to use
A number always sits in a box, with its label over it: a grey tile on the page, an inner box inside a card, a sheet or a format color. In Flutter the tile sees what it sits on, so there is nothing to pick. On the web use `layout="inline"` inside spotlights and posters. Put several in a `CatchMetricSection`; never lay them out in rows by hand.

Where a list splits into two to four groups, its numbers are the filter: a `CatchMetricPicker` over the list, one always chosen with an ink outline. Booked 34, Asked 3, Waitlist 8, Cancelled 2. The list’s heading says what is chosen, and the same numbers are not shown a second time.

## What you provide
`label` in sentence case (Still to come), `value`, `note` with `noteTone`; on the web also `layout` (tile, inline) and `meter`.

## How it adapts
A `CatchMetricSection` puts up to three tiles on a phone's line and more on a wide one, never one alone: four are two and two, five are two and three. Tiles on one line are the same height, and in the Host app no taller than the tallest needs. Inner boxes are a faint shade of the ink around them, pad 10 and stand 8 apart, so three still share a card's line on the narrowest phone. A `CatchMetricPicker` puts all its numbers on one line, and takes two where a label would not fit. `layout="fact"` is a small tile whose value is words (When · Tue 3 Nov · 7:30 PM), for the facts row on event pages.

## States and motion
Numbers can tick up on first view (set by the app; reduced motion shows the final value).

<!-- generated:flutter:start -->
## Flutter

`catch.metric_strip`:
- `CatchMetricTile.stat`
<!-- generated:flutter:end -->

## Replaces
HostStat and the metric strips.
