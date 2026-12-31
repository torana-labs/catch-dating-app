On and off for a setting that applies at once.

**Registry:** `catch.toggle` · Flutter and React: `CatchToggleInput` · In this system: `Catch.Switch`

## When to use
Use for settings that take effect immediately. For choices that are saved with a form, use Check.

## What you provide
`on` or `defaultOn`, `onChange`, `label`, `busy`, `disabled`.

## How it adapts
It is the phone's own switch, 51 × 31 on iPhone and 52 × 32 on Android; the web draws the same at 52 × 32. There is no other size. Ink track on day, paper track with a dark thumb on night. Off, Android's has an outline and a smaller, darker thumb, as that phone draws it.

## States and motion
Tap it or drag the thumb. It moves as the phone's own switches do, with one light tick, and keeps still when the phone asks for less motion.

<!-- generated:flutter:start -->
## Flutter

`catch.toggle`:
- `CatchToggleInput`
<!-- generated:flutter:end -->

## Replaces
47 hand-drawn switches.
