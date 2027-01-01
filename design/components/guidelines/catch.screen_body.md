The scrolling content of a screen: gutters and the gap between sections.

**Registry:** `catch.screen_body` · Flutter and React: `CatchPageBody` · In this system: `Catch.ScreenBody`

## When to use
List the page's sections in `CatchPageBody.sections` (the apps). The page sets the space between them and a section with nothing to show leaves none, so what belongs together goes inside one section. Use `lane` for reading and forms, and `aside` for a second column on wide windows.

A page that reads data is a `CatchDataBody` (the apps): hand it where the data stands (loading, ready, empty, failed), its sections as a function of the value, and a sample value of the usual length. It draws the loading page from the same sections. `CatchAsyncBody` does it for one read.

A settings page is a `CatchSettingsBody` (the apps): titled groups of link, setting and fact rows, then one button that leaves (Sign out, Disconnect). It takes nothing else, so chips and text boxes open from a link row.

## What you provide
Sections, `lane`, `aside` (the apps), `rhythm` (section, tight, none), `bleed`.

## How it adapts
Gutters 20 / 32 / 48 and section gaps 28 / 40 by size class.

## States and motion
Pull to refresh in apps.

<!-- generated:flutter:start -->
## Flutter

`catch.screen_body`:
- `CatchPageBody`
- `CatchPageBody.sections`
- `CatchPageBody.formStep`
- `CatchPageBody.screen`
<!-- generated:flutter:end -->

## Replaces
Hand-set gutters and section gaps.
