Small round labels you tap to filter a list or to pick several.

**Registry:** `catch.chip` · Flutter and React: `CatchChip` · In this system: `Catch.Chip`

## When to use
Use chips to filter a list or to pick several. A chip never answers for a person, makes something happen, switches the view, picks exactly one, or only says something: R7 in `docs/ui_rules.md` names the control for each.

## What you provide
`label`, `kind`, `selected`, `size` (web only: md 38, sm 32; in Flutter every chip is 36), `dot` (a format), `colourWhenSelected`, `leadingIcon`, `leading`, `count`, `onPressed`, `onRemove`, `href`.

## How it adapts
White with no outline on a tile; translucent white on a coloured spotlight; night look on dark. A format chip can fill with its event colour when selected; a check then takes the dot's place, at the same width.

## States and motion
Rest, hover, pressed (scale 0.97), focus, selected (fill eases 160 ms), disabled.

<!-- generated:flutter:start -->
## Flutter

`catch.chip`:
- `CatchChip.selectable`
- `CatchChip.choice`
- `CatchChip.removable`
- `CatchChip.filter`
`catch.chip.field`:
- `CatchChoiceInput`
- `CatchChoiceInput.described`
- `CatchChoiceInput.segmented`
- `CatchChoiceInput.form`
<!-- generated:flutter:end -->

## Replaces
234 hand-drawn chips in 55 looks; catch.chip.field groups.
