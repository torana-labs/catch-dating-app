Checkboxes and radio buttons with a label and an optional note, for forms.

**Registry:** `catch.checkbox` · Flutter and React: `CatchCheckboxInput` · In this system: `Catch.Check`

## When to use
Use checkboxes for independent yes/no answers and radios for one pick in a short list. For big, tappable options use a choice card. In Flutter, `CatchCheckboxInput.mark` is the box alone, for a row that already names what it picks.

## What you provide
`kind`, `label`, `note`, `mixed`, `error`, plus the usual input props.

## How it adapts
Night look on dark screens.

## States and motion
The tick draws in over 160 ms with a spring.

<!-- generated:flutter:start -->
## Flutter

`catch.checkbox`:
- `CatchCheckboxInput`
- `CatchCheckboxInput.mark`
<!-- generated:flutter:end -->

## Replaces
Form checkboxes on the web form and booking questions.
