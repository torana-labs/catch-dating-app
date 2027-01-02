The top of every screen, in seven variants: six for the apps and **site** for the website (wordmark, page links that fold away on phones, and an action such as Get the app).

**Registry:** `catch.top_bar` · Flutter and React: `CatchTopBar` · In this system: `Catch.TopBar`

## When to use
Every bar title is semibold in the platform font: `titleTopBar` (20) on a tab and on the wide row, and `title-row` (17) in the floating capsule of a pushed phone page, which has less room. At the top of a phone page either is drawn at 28 and shrinks as the page scrolls. The screen frame does this; a caller never sizes a title. Pick the variant by depth and surface:

- **tab-home**: a tab's own screen. The title is the tab's name (Today, Events, People; Organizer takes the organizer's name). Nothing at its start and no kicker: the Organizer tab's icon already says who the app acts as.
- **tool**: a pushed screen. On a phone it has no bar, only pieces floating over the page: back, the title and the actions, each in a capsule. A screen about someone (a chat) passes `identity`, which puts their avatar beside the title, always in a circle, and makes the two one button. Back at the start; the optional context line (`kicker`) above the title names the event, form or program the screen belongs to, never the organizer; `status` reads under the title.
- **subject**: a pushed screen over a hero photo, a poster or a full-screen map. Its pieces float over the photo, and the title's capsule arrives as the page's own heading (`CatchScreenTitleMarker`) goes under it; a map has no heading, so its title shows from the start.
- **step**: a step in a flow. Its position is the context line and a segmented meter runs under the row.
- **live**: a night console. The live badge leads the trailing items; the status line carries the count.
- **moment**: a full-screen moment. Close alone, at the start.

**Every control is the same.** Back, close, icons and labels are 48 tall in one bordered, see-through capsule, on every variant and window. One icon is a circle. Icons that belong together share a capsule, with the label after them; a second label has its own. The bar draws them all: a screen cannot pick a color, a height or a shape. Nothing in a bar is filled. The one solid button on a page is the one at its foot (`CatchDock`), such as Publish.

Back and close are always on the left. At the end: toolbar icons (`CatchIconAction.toolbar`), then `action` if there is a second label, then the main `button` last, ending on the page's content edge. A label that is the current choice, such as a city, takes a chevron (`picks`). The title gives way last: when it and the labels do not both fit, measured at the reader's text size, the button shows its icon if it was given one (the label becomes its tooltip and spoken name), then the title takes a second line, and then it moves to lines of its own under the actions. Only in a floating bar, whose title has a capsule, does a label wrap and the title get shortened. At large text a title takes up to four lines and the lines above and under it two. On a wide window the breadcrumb is left out before the title is shortened. A screen whose own row takes the bar's place, such as a search field over a map, starts it with `CatchTopBarBackAction`, the same circle. More than two items go behind the overflow menu. A bar has one, last of the small actions: commands only some people have are a section of it, not a second menu.

**What holds for the whole app is its last line.** Being offline, or a part that didn't load, is text on the bar's own ground, under the title or the view switcher and in line with them: an icon and a word or two in the color of its tone, then a few words or one link. The bar reads it itself; a screen passes nothing. Over a hero the bar shows its ground from the start, so the words are easy to read, and the hero's own words start below them.

## What you provide
`variant`, `title`, `kicker` (the context line), `status`, `back` (label, href or onPressed, `close`), `action`, `button`, `actions` (or children), `step`, `live`; for site, `links` and `homeHref`. The bar's sizes and gaps are `CatchTopBarTokens`; its type is `titleTopBar`, `labelTopBarContext` and `bodyTopBarStatus`, each its own role so the bar can change alone. PaneHeader, the same row for one pane, takes `count`, `note` (the summary line), `position` ("1 of 23" with previous and next), `views` (a select: waiting, mine, done) and `filters` (chips with counts and search, as a second row), all as data, so no screen builds a queue header. Placed straight in ScreenBody it heads the whole page and every pane under it: an insights page is a PaneHeader, a row of Stats, then a feed PaneLayout.

## How it adapts
On a phone, a tab-home or tool bar lies over the page, which scrolls under it. At the top of the page the title is large, on the bar's own line. After 44 px of scroll it is at its own size: on a tab over a see-through, blurred strip with a hairline, and on a pushed page in its own capsule, with the page fading out behind the pieces. A message thread (`CatchScreen.thread`) runs under the pieces too, with its title small from the start; any other body that scrolls itself starts below them. Where the page starts with a title card (`CatchScreen.titleCard`), the card holds the title and the bar shows none until the card's title has gone under it; then the small title rises into place with the bar's `status` under it. Its height never changes. A step or live bar, and a tab's bar over a body that scrolls itself, stay above the body and gain a hairline once it scrolls. It sits under the status bar on phone frames. On tablets and desktops every variant becomes the same 56 px bar: back, a one-line title of the same size with its context line as a breadcrumb and its status after it, and the same capsules. It lines up with the navigation’s header and every pane header.

## States and motion
The title follows the finger: it has no timing of its own. Switching views glides it to the new view's place in 160 ms. With reduced motion it changes at once, and with high contrast the strip and the capsules are solid.

<!-- generated:flutter:start -->
## Flutter

`catch.top_bar`:
- `CatchTopBar`
<!-- generated:flutter:end -->

## Replaces
HostBackBar, HostHeader, HostStepHeader, live headers and 23 hand-drawn back bars.
