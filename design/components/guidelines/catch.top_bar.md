The top of every screen, in seven variants: six for the apps and **site** for the website (wordmark, page links that fold away on phones, and an action such as Get the app).

**Registry:** `catch.top_bar` · Flutter and React: `CatchTopBar` · In this system: `Catch.TopBar`

## When to use
Every bar has one title role, `titleTopBar` (20, semibold, the platform font), on a tab's own screen and a pushed one, on phones and the wide row alike. At the top of a phone page the same title is drawn at 28 and shrinks into the bar as the page scrolls. The screen frame does this; a caller never sizes a title. Pick the variant by depth and surface:

- **tab-home**: a tab's own screen. The title is the tab's name (Today, Events, People; Organizer takes the organizer's name). Nothing at its start and no kicker: the Organizer tab's icon already says who the app acts as.
- **tool**: a pushed screen. A bare back glyph at the start; the optional context line (`kicker`) above the title names the event, form or program the screen belongs to, never the organizer; `status` reads under the title.
- **subject**: a pushed screen over a hero photo or poster. Transparent, its controls on translucent circles, until the page's own heading (`CatchScreenTitleMarker`) reaches it.
- **step**: a step in a flow. Its position is the context line and a segmented meter runs under the row.
- **live**: a night console. The live badge leads the trailing items; the status line carries the count.
- **moment**: a full-screen moment. Close alone, at the start.

Back and close are always on the left. At the end: toolbar glyphs (`CatchIconAction.toolbar`, a bare glyph in the bar), then the labelled action last, as plain ink text with no fill, outline or icon; its label ends on the page's content edge. The title is always the heaviest thing in the bar, and on a phone it gives way last: when it and the labels do not both fit, measured at the reader's text size, the button shows its glyph if it was given one (the label becomes its tooltip and spoken name), then a label left takes a second line, and only then is the title shortened. More than two items go behind an overflow menu.

## What you provide
`variant`, `title`, `kicker` (the context line), `status`, `back` (label, href or onPressed, `close`), `action`, `button`, `actions` (or children), `step`, `live`; for site, `links` and `homeHref`. The bar's sizes and gaps are `CatchTopBarTokens`; its type is `titleTopBar`, `labelTopBarContext` and `bodyTopBarStatus`, each its own role so the bar can change alone. PaneHeader, the same row for one pane, takes `count`, `note` (the summary line), `position` ("1 of 23" with previous and next), `views` (a select: waiting, mine, done) and `filters` (chips with counts and search, as a second row), all as data, so no screen builds a queue header. Placed straight in ScreenBody it heads the whole page and every pane under it: an insights page is a PaneHeader, a row of Stats, then a feed PaneLayout.

## How it adapts
On a phone, a tab-home or tool bar lies over the page, which scrolls under it. At the top of the page the bar has no ground and its title is large, on the same line. After 44 px of scroll the title is at its own size over a see-through, blurred strip with a hairline. Where the page starts with a title card (`CatchScreen.titleCard`), the card holds the title and the bar shows none until the card's title has gone under it; then the small title rises into place with the bar's `status` under it. Its height never changes. A subject bar turns solid as the page's heading reaches it and takes the title once that heading has gone. A step or live bar, and a bar over a body that scrolls itself, stay above the body and gain a hairline once it scrolls. It sits under the status bar on phone frames. On tablets and desktops every variant becomes the same 56 px bar: back, a one-line title of the same size with its context line as a breadcrumb and its status after it, and the same text actions. It lines up with the navigation’s header and every pane header.

## States and motion
The title follows the finger: it has no timing of its own. Switching views glides it to the new view's place in 160 ms. With reduced motion it changes at once, and with high contrast the strip is solid.

<!-- generated:flutter:start -->
## Flutter

`catch.top_bar`:
- `CatchTopBar`
<!-- generated:flutter:end -->

## Replaces
HostBackBar, HostHeader, HostStepHeader, live headers and 23 hand-drawn back bars.
