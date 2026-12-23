The top of every screen, in seven variants: six for the apps and **site** for the website (wordmark, page links that fold away on phones, and an action such as Get the app).

**Registry:** `catch.top_bar · catch.step_header` · Flutter and React: `CatchTopBar` · In this system: `Catch.TopBar`

## When to use
Every bar has one title size, `titleTopBar` (20, semibold, the platform font), on a tab's own screen and a pushed one, on phones and the wide row alike. Large type belongs to branded surfaces (posters, the public organizer page, onboarding), in the body, never the bar. Pick the variant by depth and surface:

- **tab-home**: a tab's own screen. The title is the tab's name (Today, Events, People; Organizer takes the organizer's name). Nothing at its start and no kicker: the Organizer tab's icon already says who the app acts as.
- **tool**: a pushed screen. A bare back glyph at the start; the optional context line (`kicker`) above the title names the event, form or program the screen belongs to, never the organizer; `status` reads under the title.
- **subject**: a pushed screen over a hero photo or poster. Transparent, its controls on translucent circles, until the body scrolls.
- **step**: a step in a flow. Its position is the context line and a segmented meter runs under the row.
- **live**: a night console. The live badge leads the trailing items; the status line carries the count.
- **moment**: a full-screen moment. Close alone, at the start.

Back and close are always on the left. At the end: toolbar glyphs (`CatchIconAction.toolbar`, a bare glyph in the bar), then the labelled action last, as plain ink text with no fill, outline or icon; its label ends on the page's content edge. The title is always the heaviest thing in the bar, and on a phone it gives way last: when it and the labels do not both fit, measured at the reader's text size, the button shows its glyph if it was given one (the label becomes its tooltip and spoken name), then a label left takes a second line, and only then is the title shortened. More than two items go behind an overflow menu.

## What you provide
`variant`, `title`, `kicker` (the context line), `status`, `back` (label, href or onPressed, `close`), `action`, `button`, `actions` (or children), `step`, `live`; for site, `links` and `homeHref`. The bar's sizes and gaps are `CatchTopBarTokens`; its type is `titleTopBar`, `labelTopBarContext` and `bodyTopBarStatus`, each its own role so the bar can change alone. PaneHeader, the same row for one pane, takes `count`, `note` (the summary line), `position` ("1 of 23" with previous and next), `views` (a select: waiting, mine, done) and `filters` (chips with counts and search, as a second row), all as data, so no screen builds a queue header. Placed straight in ScreenBody it heads the whole page and every pane under it: an insights page is a PaneHeader, a row of Stats, then a feed PaneLayout.

## How it adapts
Inside AppShell it learns when the body has scrolled: it gains a hairline, and subject bars turn solid and show their title. It sits under the status bar on phone frames. On tablets and desktops every variant becomes the same 56 px bar: back, a one-line title of the same size with its context line as a breadcrumb and its status after it, and the same text actions. It lines up with the navigation’s header and every pane header.

## States and motion
Title fade 160 ms on scroll.

<!-- generated:flutter:start -->
## Flutter

`catch.top_bar`:
- `CatchTopBar`
`catch.step_header`:
- `CatchStepHeader`
<!-- generated:flutter:end -->

## Replaces
HostBackBar, HostHeader, HostStepHeader, live headers and 23 hand-drawn back bars.
