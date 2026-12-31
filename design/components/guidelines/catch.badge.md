Passive labels that carry status: paid, so far, live, imported from, new.

**Registry:** `catch.badge` · Flutter and React: `CatchBadge` · In this system: `Catch.Badge`

## When to use
Choose the tone from what the badge means, never from the screen: `neutral` a plain fact, `success` done or good, `warning` needs a look, `danger` failed or stopped, `info` on its way or from elsewhere, `social` new. **Soft** badges use the pale tints; **solid** neutral is ink, for the strongest label in a block or a badge on a photo. Three words at most; dates, times and sentences are text beside the title.

## What you provide
`label`, `tone` (neutral, success, warning, danger, info, social), `emphasis` (soft, solid, outline: a dashed edge for something still waiting, such as no reply), `icon`, `dot` (`true` or `"live"`), `format`. The badge is 22 tall in one text role, with no outline, and picks its own colors.

## How it adapts
A soft neutral badge turns white on a tile or a coloured spotlight; a format badge takes the event colour around it.

## States and motion
Static; a live dot pulses every 1.6 s.

<!-- generated:flutter:start -->
## Flutter

`catch.badge`:
- `CatchBadge`
- `CatchBadge.functional`
- `CatchBadge.solid`
- `CatchBadge.live`
- `CatchBadge.onDark`
- `CatchBadge.privacy`
- `CatchBadge.optional`
<!-- generated:flutter:end -->

## Replaces
201 hand-drawn badges in 38 looks; old tones brand → neutral, gold → warning, or success when it was praise, affinity → social.
