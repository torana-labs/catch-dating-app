Tappable cards for a few things a person compares side by side: pace groups, formats, days, tables.

**Registry:** `catch.option_card` · Flutter and React: `CatchChoiceTile` · In this system: `Catch.ChoiceCard`

## When to use
Use **tile** for a grid of picks, **day** for a date strip, **add** to add another. Pass a `format` so a picked tile fills with its event colour. The answers to a question (who can book, the refund rule) are not cards: they are `CatchChoiceRow`s under each other in one section, so the page shows one box and not a box per answer.

## What you provide
`title`, `subtitle`, `selected`, `onTap`. In the apps only: `variant` (tile, day, add), `format`, `icon`, `meta`, `trailing` and `emphasis`; web pages draw the leading-radio tile.

## How it adapts
White on a tile, translucent on colour, the raised night tile on dark (the live room).

## States and motion
Rest, hover, pressed (scale 0.99), focus, selected (2 px ink ring, or the event colour), attention (yellow ring), disabled. Disabled options fade; the chosen one never does, because it still holds.

<!-- generated:flutter:start -->
## Flutter

`catch.option_card`:
- `CatchChoiceTile`
<!-- generated:flutter:end -->

## Replaces
Pace cards, format picks, the day picker, ticket types, audience options, live room tables: 82 looks.
