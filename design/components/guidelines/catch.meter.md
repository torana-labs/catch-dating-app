Progress, steps and shares on a rounded track.

**Registry:** `catch.mini_bar_chart` · Flutter and React: `CatchMeter (was CatchBarIndicator)` · In this system: `Catch.Meter`

## When to use
Use **progress** for how far along something is, **segments** for steps of a night or a setup flow, **stack** for shares of a whole. On the web, **cap** marks a limit (the Catch bill against ₹10,000).

## What you provide
`value`, `max`, `kind`, `parts`, `thickness` (6, 8), `fill`, `label` (required, read aloud), `showLabel`. Web only: thickness 4, `format`, `limit`.

## How it adapts
The track is grey on white, white on a tile, translucent white on colour and dim on night. A stack's muted share is the track's grey on white, and a darker grey on a tile so it still shows.

## States and motion
The fill eases over 500 ms when the value changes.

<!-- generated:flutter:start -->
## Flutter

`catch.meter`:
- `CatchMeter`
<!-- generated:flutter:end -->

## Replaces
172 hand-drawn bars in 22 looks.
