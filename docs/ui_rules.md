---
doc_id: ui_rules
owner: ui_elevation_initiative
status: active
---

# Outmore UI rules

The one place the visual rules for the Flutter apps are written. If another
document, comment or older decision says something different, this page wins,
and the other text is fixed in the same change.

How it works:

- Screens are built only from `catch_ui` pieces. A screen never draws its own
  box, line, button, text style or color.
- Every rule names its check. A rule with no automated check says "by eye".
- Values come from tokens (`design/tokens/catch.tokens.json`). Numbers on this
  page are there so you can read it without opening the token file. If a
  number here and a token disagree, the token wins and this page is fixed.
- The audit measures every Host screen against these rules:
  `node tool/ui_capture/audit/run.mjs --app host`. `--app consumer` measures
  every guest app screen. Its thresholds live in one file,
  `tool/ui_capture/audit/audit_rules.json`. To change a rule, change this page
  and that file in the same pull request.
- Open breaks are the audit's findings, not a list in this page. Work to do is
  a GitHub Issue.

## A finished screen

A screen is finished when all twelve are true. Go through them on its
phone-size pictures before you open the pull request, and say there what you
checked by eye.

| | On a finished screen | Rule | Check |
|---|---|---|---|
| 1 | Every role has one look: one heading style, one row style per list. | R4, R6 | Audit `rowLook`; headings by eye |
| 2 | One filled button is in view, and it is the next thing to do. | R7 | Audit `primary2` and `primaryScreen`; the right action by eye |
| 3 | At most one switcher (a page's words, a segmented control or pick-one chips) sits above the content. The numbers that filter a list are not one. | R7 | Audit `switchers` |
| 4 | Sections are 28 apart. Everything starts on one of two left edges: 20 on the page, 36 inside a box. | R2 | Audit `gap`, `edge` and `boxEdge` |
| 5 | Each heading lines up with the text of its rows. | R2 | The `catch_section_adds_no_side_margin` lint and the screen sweep |
| 6 | The control fits the data. Dates, times, time zones and currencies are picked, never typed. On or off is a switch. | R7 | By eye |
| 7 | What you can tap looks tappable. What you can only read does not. | R6, R7 | By eye |
| 8 | Values and words are written for people: "1 day", not "1440 min"; "Which event?", not "Scope". | R12 | `copy:plain-words`; the rest by eye |
| 9 | Nothing is cut off, and no tile or button is left alone on a line. | R10 | Audit fit pass; a lone tile by eye |
| 10 | The first screenful uses eight text styles or fewer. | R4 | Audit `styles` |
| 11 | The loading, empty, error and long-name versions exist and look as finished as the main one. | R11 | Capture coverage; the look by eye |
| 12 | It looks like the same app as that app's best screens: Sales and Settings in Host, the event page in the guest app. | All | By eye |

## R1. Two registers

| Register | Where | Display type |
|---|---|---|
| App | The guest app, and guest-facing previews inside Host | The brand font (Archivo) at the display roles in R4 |
| Quiet | Host, everywhere else | The platform font at calmer sizes |

Host is a tool. In Host the brand font appears only on moment screens
(welcome, done, published) and inside previews of what a guest will see.
`HostPlatformApp` sets the quiet register once; a preview opts back with
`CatchRoot(register: CatchRegister.app)`. A screen never picks a font.

Check: audit `brandFont`.

## R2. Page

- White page. Content starts 20 from each side. A row that scrolls sideways
  starts there too and runs to the screen's edge (`CatchRail`).
- 28 between sections. 12 between things inside a section, and between boxes
  that belong together (`CatchStack`). The page sets the 28 itself
  (`CatchPageBody.sections`): a screen lists its sections and passes no gap.
  Several sections in one piece outside a page body, such as what an async
  read brings, stand in a `CatchStack(gap: CatchStackGap.section)`, which
  spaces them as the page around it does.
- In Host on a phone the first thing on a page starts 16 below what is seen
  above it, the title or the view switcher.
- One thing scrolls the page: the screen frame. `docs/app_architecture.md`
  owns the screen frame, the scroll owner and the body recipes.
- **Wide windows.** The sides grow to 32 from 600 wide and to 48 from 840, and
  sections stand 40 apart. A page runs to 1,080 and no wider, as on the web: its
  bar, its content and its dock stay one column in the middle. Only panes side by
  side use the whole window, and so do the other views of a screen with panes. The screen does it itself. Reading and forms stay in a centered column of 600
  (`lane`). The title card takes that column with the page, and a dock is never
  wider. From 960 what belongs beside the page stands in a second column of 360
  (`aside`); on a narrower window it follows below. Where something in it has to
  stand higher there, such as what needs the host now, the page lists its whole
  narrow order in `stacked`; no page asks for a width. Nothing is there only on
  a wide window. A list and the detail beside it each take their sides and gaps
  from their own width (`CatchPane`), so a list of 360 keeps 20 and 28.
- **A sheet is a small page.** `CatchSheet.sections` lists its sections, 28
  apart, and ends as a page does, with the one or two buttons of the dock. Its
  title is `title-bar` with an optional sentence and one link beside it. It
  runs to 600, in the middle of a wider window. What floats over a map keeps to
  380 there, at the start edge. A heading inside is as large as its rows, never larger than the title. The
  sheet grows with what it holds up to 90% of the screen. Then that scrolls and
  the buttons stay in view. A sheet that saves as you go ends in one outlined
  "Done". While its button works, a swipe, a tap outside and Back wait for
  the answer. A panel that floats has the same room on all four sides.
- A section's heading lines up with the text of its rows: at the page edge over
  a plain list, 16 in over a box.
- A section does not repeat a title the top bar or the selected tab already
  shows.
- A guest app screen shows a name, date or place once. The heading names the
  subject, so a bar title that says the same waits until the heading has
  scrolled away, and a picture never carries the name again. Rows and cards
  about other events or people name their own. Host is a tool: its tables and
  boards may repeat a value on every row, unless the heading already says it.

Check: the screen sweep (a section off its page edge); the
`catch_section_adds_no_side_margin` lint; audit `edge`, `gap`, `boxEdge` and `repeat`; the
scroll-owner lint; `packages/catch_ui/test/patterns/catch_page_body_test.dart` and
`packages/catch_ui/test/components/catch_sheet_test.dart`.

## R3. Top bar

- Every screen has one `CatchTopBar`. Its title is the bar title role, 20 / 600
  in the platform font, or `title-row` in the floating capsule of a pushed phone
  page. A screen never sets a title size or style.
- On a phone the page scrolls under the bar of a tab or a pushed page, and the
  page's title starts large (28) and shrinks into that bar. There are two
  layouts, and the screen frame draws both:
  - **Big title, same line.** The title stands large on the bar's own line and
    shrinks where it is. Every tab, and any pushed page with nothing to report.
  - **Title card.** The page's first card holds the title with a status, a
    number or the main action, and the bar shows only back and its actions. Once
    the title has scrolled under the bar, the small title appears there with one
    short fact under it. A pushed page passes `titleCard` for this. Up to two
    buttons, and never the only copy of something that needs an answer.
- A page with a heading of its own over a photo or a colour marks it with
  `CatchScreenTitleMarker`. The bar's title waits for that heading to go.
- On a phone a tab's small bar is one see-through, blurred strip of the page's
  ground with a hairline. A pushed page has no strip: back, the title and the
  actions float, each in its own see-through capsule, and the page fades out
  behind them. Both are solid with high contrast. The height never changes as
  the page moves, and with reduced motion the title changes size at once.
- A chat uses `CatchScreen.thread`, so its messages run under the pieces, and
  passes `identity`: the avatar and the name are one button that opens the
  person. No separate profile icon. The avatar is always a circle, for an event
  or a group too: it fits the round end of its capsule.
- **What holds for the whole app is the bar's last line**, such as being
  offline: an icon and a word or two in the color of its tone, then a few words
  or one link. It is text on the bar's own ground, never a box or a strip of its
  own, under the title or the pages and in line with them. Over a photo the bar
  takes its ground from the start, so the words stay easy to read.
- A bar or a pane's header has one "…" menu, last of its small actions. The
  menu has sections of up to five: what is the reader's own, then what changes
  the page for everyone, with the action that cannot be undone last and red.
  What only some people may do is a section of it, never a second menu.
- A `step`, `live` or `moment` bar stays still with the small title, and so does
  the bar over a body that scrolls itself and the one-row bar of a wide window.
- The bar has six kinds, chosen by what the screen is: `tabHome` (a tab's
  root), `tool` (a pushed working screen), `subject` (one event, person or
  form), `step` (one step of a flow), `live` (during an event, on ink) and
  `moment` (welcome, done, published).
- A tab root has nothing at its start. A pushed screen starts with back; a
  covering one with close.
- Only a message that stands where no page is has no bar: the app still
  starting, or a link that leads nowhere. It says itself where to go on.
- The small context line above the title names the parent record, or the step
  ("Step 2 of 3") with the progress line under the bar. No context line on a
  tab root or a moment.
- Every control in a bar is the same see-through capsule with a thin line, 48
  tall: back, close, icons and labels, on every bar and window. One icon is a
  circle. Icons share a capsule with the label after them, and a second label
  has its own. A label is ink text in `label-action`. The bar draws them all and
  fills none: the one solid button on a page is its dock's.
- On a wide window `CatchPaneHeader` is the top bar of its pane: the same back,
  the same actions. What decides something, such as accepting a document, is a
  button in the pane itself, under what it is about.
- The title gives way last. When it and the labels do not both fit on a phone,
  a labeled action with a glyph shows the glyph, then the title takes a second
  line, and then it moves to lines of its own under the actions. So "Set up"
  stays on one line. Only in a bar that floats does a label wrap and a title
  get cut. At large text every title takes up to four lines,
  and the small lines above and under it two. On a wide window what stands
  before the title goes first.
- `design/components/guidelines/catch.top_bar.md` describes each kind.

Check: audit `header` and `bar20`; the top bar contract check; a debug build
and every test and capture fail on a header with two "…" menus;
`packages/catch_ui/test/patterns/catch_screen_title_test.dart`.

## R4. Text

Only these roles. A screen asks for a role through `CatchText`; it never
builds a text style.

| Role | Size / weight | Used for |
|---|---|---|
| `display-lg` | 48 / 760 | Moment lines |
| `display-title` | 38 / 760 | Subject names, large numbers |
| `display-section` | 30 / 760 | Spotlight headlines |
| `display-sm` | 24 / 760 | Section titles, numbers in tiles |
| `display-xs` | 20 / 760 | The smallest brand-font line |
| bar title | 20 / 600 | The top bar title; drawn at 28 at the top of a phone page (R3) |
| `title-bar` | 17 / 700 | Titles of sheets, cards and questions (not the top bar) |
| `title-row` | 16 / 600 | The first line of a row |
| `body-input` | 16 / 400 | Typed and picked values in fields, what a menu offers |
| `body` | 15 / 400 | Sentences, values at the end of a row |
| `body-small` | 14 / 400 | Dense secondary text, the sentence under the title of a sheet, a question or a message, the line in the top bar about the whole app |
| `body-meta` | 13 / 400 | Second line of a row, hints, captions, field support text |
| `label-button` | 15 / 600 | Large buttons, the title of a message over the page |
| `label-action` | 14 / 600 | Small buttons, chips, field labels, text links |
| `label-kicker` | 13 / 600 | Kickers, tile labels |
| `label-top-bar-context` | 13 / 600 | The context line above the bar title |
| `body-top-bar-status` | 13 / 400 | The status line under the bar title |
| `label-badge` | 12 / 700 | Badges, counts, tab bar labels |
| `label-code` | 13 / 500, tracked | Codes |

The one exception: the labels of a phone's bottom bar are 12 / 600, and 12 / 700
on the tab that is open. `CatchLayout.tabBarLabelFontSize` and
`CatchNavigationButton` set them, and nothing else may take them.

The display roles are the brand font, floor 20. Everything else is the
platform font. `display-hero` (80) and `display-xl` (64) exist for the website
and are not used on phone screens. `body-lead` (19 / 400) is for what a person
says about themselves: an answer on their profile, the line under their name.
Nothing else in the apps uses it.

In the quiet register the display roles paint in the platform font instead:

| Asked for | Paints in Host |
|---|---|
| Section titles and headings (`display-xs`, `display-sm`, `display-section`) | 20 / 600, the bar title style |
| Subject names and numbers (`display-title`, metric tiles) | 28 / 600, tabular figures |
| The largest lines (`display-lg` and up; live screens) | 38 / 600, tabular figures |

Rows follow the phone they are on in both apps, and so do Host's section
headings. A guest app heading keeps the brand font at `display-section`:

| Text | iPhone | Android |
|---|---|---|
| Row title | 17 / 600 | 16 / 400 |
| Value at the row's end | 17 / 400, on the title's line | 14 / 400, centered on the row |
| Second line | 15 / 400 | 14 / 400 |
| Section heading (Host) | 17 / 600, quieter ink | 14 / 500, quieter ink |
| Link beside a heading | 17 / 400 | 14 / 500 |

- One thing stands beside a heading, in one size: a link that opens a screen,
  a link that acts here, or a fact. What can be tapped is ink, what can only be
  read is grey, and the chevron alone says that it opens (iPhone).
- In the guest app a title that stands alone, such as a ticket's or a notice's,
  stays 600 on Android. Only a list's rows go lighter.
- Weights are 400, 600, 700 and 760 only. 500 is for `label-code` and, on
  Android, for headings in Host and the link beside any heading.
- Nothing is set below 12.
- A chosen chip or tab does not change weight; the fill shows the choice.

Check: audit `size`, `weight`, `textPair` (a size and weight no role has
together), `bar20`, `styles`; the raw text style lints.

## R5. Blocks

`CatchSurface` is the only piece that draws a filled box.

| Block | Looks like | Use |
|---|---|---|
| Plain | No box | A page's opening text |
| Tile | Grey fill, 20 corners (16 on Android), no outline, no shadow | A group of related facts or one task |
| Nested | A tile inside a tile or a spotlight: 16 corners. Straight on a floating block a tile keeps its 20 | One level only |
| Notice | The pale tint of its tone, 16 corners, its icon first. In a grey box no tint and no box: the icon alone has the color | A message about what is around it: help, a warning, a result, why a save failed |
| Spotlight | A format color or ink, 24 corners | The one thing that matters most; one per screen |
| Floating | White with a shadow, 24 corners | Sheet, dialog, tab bar, menu, a message over the page, the dock's card on a wide window. A sheet is square where it meets the bottom of the screen |

- **Both apps box everything.** Every group of rows or numbers sits in a grey box,
  and a row on its own is its own box. `CatchSection` and the rows
  draw it, so a screen never asks for it. What already has a shape stays as it is:
  a spotlight, a map, a notice, a field, a choice.
- Text under a section heading is boxed too, so headings always line up with
  what is below them.
- On iPhone a list is one box with lines between its rows. On Android each row
  is its own piece, 2 apart, with 16 corners at the ends of the list and 4
  between rows. Paragraphs that follow each other share a piece.
- A number has its label over it and sits in a box: a grey tile on the page, an
  inner box inside a card, a sheet or a format color. `CatchMetricTile` sees
  where it is, and `CatchMetricSection` lays several out.
- Never a box inside a box of the same grey, nor one with a tint or a color of
  its own.
- In a box only a thing of its own has a box again: a field, figures, a message
  shown word for word, a code to scan, a photo.
- A spotlight holds the thing itself: the person to find, the ticket, the score.
  It never announces it, and the block below does not say it again.
- A tile is never empty. With no data it shows one line of text or is left
  out.
- Corners are 0, 4 (only between a list's rows on Android), 6 (only on a
  small piece inside a control or a loading line, 36 tall at most), 10, 16, 20,
  24 or a pill. Nothing else. A photo or a map has a tile's corners.

Check: audit `corner`, `spot2`, `nest3`, `nestSame`, `nestBox` and `looseRow`; an empty
tile by eye.

## R6. Rows

Things set side by side as equals must be the same kind; anything that isn't
one of the row's defined parts gets its own line. A row's parts are an optional
start, its text, and exactly one end:

- **Nothing**: the row is not tappable.
- **Opens**: a chevron. Android shows none, as its own lists do.
  No button repeats what the tap does.
- **Value**: a count, an amount, a time or a status; then a chevron if the row
  also opens.
- **Action**: one small button for something other than opening the row (check
  in, let in, collect). At most 12 characters, and no chevron.
  A row has a button only for what the page is for. Undo, remove and revoke
  come after a tap on the row, or in its menu.
- **Control**: a switch, checkbox or stepper.

Text never loses room to the end: a
title wraps to a second line before it is cut, and an end that would take more
than half the width drops under the text.

Nine kinds of row use those parts. A row that fits none of them is a design
question, not a new mix.

| Row | Start | Text | End |
|---|---|---|---|
| Link | Optional icon | Title and at most one badge, support | Optional value, chevron |
| Person | Avatar | Name and one badge, support; under it a second action about the same person, such as Call | Chevron, after one short value (a time or an amount) if there is one; or one action; or a checkbox, where several people are picked |
| Event | Date tile | Title, support, an optional meter as wide as the text | Status word, chevron, or one action |
| Review | None | Reviewer or event, the words, the organizer's reply | The stars in words, then a chevron if it opens |
| Setting | None | Title, support | Switch |
| Count | None | Title, support | Stepper |
| Choice | Optional icon | Title, support | A ring, filled on the answer that holds |
| Task | Optional status dot | Title, support | Chevron or one action |
| Fact | Optional icon | Label, an optional note | Value; no tap. With one action (copy, export, open file), the value goes under the label |

- The title is `title-row` and the support line `body-meta`; Host has its own
  sizes (R4). The support line wraps to two
  lines, and is not cut with "…" at 390 wide.
- Lines appear only between the rows of one list.
- A row that deletes has its title in the danger ink and no icon, and it is the
  last row of its group.
- A question with one answer is a section: its heading is the question, and each
  answer is a choice row in the one box. What is chosen never fades. When the
  answer cannot change, one line under the box says why. Cards are for things
  compared side by side: a format, a day, a room.
- A settings page is titled groups of link, setting, count, choice and fact
  rows, and nothing else: a long list of answers or a text box opens from a link row.
  Leaving (Sign out, Disconnect) is the one button under the groups. In Flutter
  that is `CatchSettingsBody`.
- A fact about a row goes in its support text ("26 booked · 4 waiting"). The end
  holds one short status or count.
- Several tasks of one kind are one row with a count that opens the list.
- The dot of a task row says where it stands: neutral a plain fact, success
  done, warning needs a look, danger failed or stopped, info on its way. In one
  list every row has a dot or none has.
- A list that has more ends in one row that brings it, inside the list's box:
  `CatchSection.more`. It says what comes ("Show 12 more"), and it is where
  loading and a failure to load show. Never a button under the list.
- One list, one row kind. A list does not mix a tall,
  featured form of a row with a compact one.
- A row takes a tap anywhere between the sides of its box, and fills that width
  while it is pressed.
- The chosen row of a list beside its detail is a nested tile, 4 in from the
  sides of its box, so the box keeps its corners.
- The time of a plan step has a column of its own before the dot; at large text
  it stands over the title.
- Titles in one list start at the same place. An event without a date keeps the
  date tile, with an icon in it (`CatchIndexRowDate.none`).
- The last row of a list may act on the list itself: bring more of it, or add to
  it. A link that opens the whole list on another page goes beside the heading.

Check: the kit exports only these rows, so another mix does not compile;
audit `rowLook` and the fit findings on row second lines; the row kinds by eye.

## R7. Controls

- **Buttons.** The place decides the height, never the screen: 48 on the page,
  in a block and in the dock; 36 at the end of a row, in a notice and in a row
  of tools, always on the tile fill, with no outline and never primary. A top
  bar and a pane's header draw their own (R3). Corners 10. Kinds: primary
  (filled), secondary, quiet, danger, and light for use on color.
- **Over a photo or a map** a control is a circle or a pill, 48 tall like a top
  bar's: `CatchIconActionVariant.float`, `CatchButton.floating`.
- **A quiet button is words without a box.** Alone on its line its words start
  where the content starts, and they stand 16 from a button beside them. Its
  press tint reaches 8 past the words.
- **A row of tools** stands above a list that has no search field:
  `CatchToolRow`, with a `CatchToolButton` for each tool (the order, the
  filters, picking several), a `CatchToolMenu` that names the view, and then
  the chips that filter with one tap. What the page is for is never a tool.
- **A button's label never shrinks.** A button that fills its width first gives
  up some of the space beside the label, down to 12 on each side. A label still
  too long takes a second line.
- **A button fills a column of up to 600.** In a wider one it is as wide as its
  words, at least 200, and stands at the start edge. The button does it itself.
- **Two buttons side by side are a `CatchActionRow`.** A main action has a quiet
  one beside it, as in the dock, and the two stand at the edges of their column
  however wide it is; two that weigh the same share the row
  (`CatchActionRow.equal`). They stack as soon as one label would not fit on its
  line. The `catch_button_row_measures_labels` lint refuses a row made by hand.
- **The dock** has no surface and no line on a phone. The page scrolls under it
  and fades into its own ground above the buttons. One action is full width, up
  to the 600 of a page of reading.
  With two, the secondary is text on the page's start edge and the primary
  sits at the end edge at its label's width. A sheet ends in the same buttons.
- **One bar at the bottom.** On a phone, a Host page with back or close and its
  own dock, or a chat with its message box, hides the tab bar until you leave
  it. A tab's first screen keeps the tab bar, and the rail and sidebar never
  hide.
- **The message box** is the last thing in a chat, and nothing sits on it as a
  card. Its corners are 20 however many lines it holds, and its buttons stay
  at the last line. A choice about the next message is an icon in the box.
  While it is on, a line above the box says what will happen, with a close to
  take it back, and it is over once the message is sent.
- One primary button per block, and none in a row. A question fills one of its
  answers: the one that answers it, or the first red one. Another red answer
  has an outline and red words.
- The action that makes something names it: "New event", "Add person", never
  "New" or "Add" alone. An action few people need, such as an export, goes in
  the bar's "…" menu (R3). "…" always opens that menu, never anything else.
- **Chips.** 36 tall pill, as tall as the tools beside it, `label-action`, no
  shadow. A chip filters a list or picks several, and does nothing else. One
  answer to a question is a choice row (R6).
- **Answers.** An answer about one person or thing, such as Came or Didn't come,
  is `CatchAnswerInput`: two to four buttons of one width, 36 tall with corners
  of 10 and 8 apart, in the row button's fill, and the given answer in ink.
  Pressing the given answer again does something only where the page says so. A
  label that doesn't fit goes two to a line, or one, before a word is cut.
  Reactions to a message are answers too: up to six emoji, each as wide as it
  needs, and the reader's own in ink.
- **Switches.** The phone's own, in ink: 51 × 31 on iPhone, 52 × 32 on Android
  and the web. There is no other size.
- **Fields.** An outlined box with 10 corners. The label sits above in
  `label-action`; the value is `body-input`; hints, errors and counters are
  `body-meta`. A control that is no box, such as a strip of days or a row of
  choices, is a field too: `CatchControlField` gives it the same label, help
  and error in the same places.
- **Optional.** A label says "Optional" only in a form where something must be
  filled in. Where nothing must be, no label says it.
- **Search.** A search field is a rounded box like every field. A list that can
  be filtered opens its filters from the grey Filter button inside its search
  field: no separate filter icon, no filter row. A wide window that puts the
  search in the top bar keeps the filter icon beside it.
- A list gets a search field when it can outgrow two screens. The field is the
  list's first row.
- **One floating action.** A page has at most one: an ink pill with a glyph and
  a word, in the screen frame's `floatingAction` slot. The frame centers it
  above the tab bar, the dock or the home indicator, and the last row scrolls
  clear of it.
- A choice that reveals more fields has a short label naming the decision,
  and says what it does in its support text. A validation error opens
  whatever hides the field it belongs to: a collapsed group or another step.
- A choice that can't change anymore keeps its chosen option as clear as before.
  Only the options nobody chose fade, and a line says why it is fixed.
- **One job, one control.** What a tap does picks the control, so two of the
  same look never stand over each other:

  | A tap | Control |
  |---|---|
  | Opens another page of one screen | The screen's pages as words, with a line under the open one. `CatchViewScreen` draws them; no screen draws its own |
  | Filters a list that splits into two to four groups worth counting | The list's numbers (`CatchMetricPicker`). One is always chosen, the list's heading says which, and the same numbers never stand beside it again |
  | Filters a list any other way, or picks several | Chips. More than four groups go in the Filter of the search field |
  | Filters a list by a label most of its people don't have | A link at the end of the list's heading, which opens the labels |
  | Answers for one person or thing: Yes, Maybe, No | Answer buttons (`CatchAnswerInput`) |
  | Makes something happen | A button, a link beside a heading, a row that opens, or a line in the "…" menu |
  | Shows another view of one list, under the screen's pages | A `CatchToolMenu` that names the view and opens the others |
  | Sets what a map measures, such as the distance around you | `CatchToolMenu.floating`, which names the value and opens the others |
  | Turns one thing on or off | Switch |
  | Sets one thing with two to four short values, in a form or on a page: a period, a list or a map, a meal | Segmented control. It filters nothing |
  | Picks one option that needs a sentence | Choice rows (`CatchChoiceRow`, R6) |
  | Picks one of anything else | A field that opens a list (`CatchChoiceField`) |
  | Nothing: it only says something | Text, or a badge for a status (R8) |

  In a form a segmented control sits in a `CatchControlField`. When a choice is
  the whole screen, tapping an answer goes on at once, with no Next button.
- **Peer views.** On a phone, a screen's peer views swipe sideways as well as
  switch by tap. Wide windows switch at once with no swipe. A drag from the
  leading edge of a pushed page always goes back.
- Painted size and tap area are different things: a 36 button still has a 44
  tap area.

Check: audit `btnH`, `chipH`, `corner`, `primary2`, `primaryScreen`,
`switchers` and `controlSize`; the
hand-built control lints, with `catch_more_icon_uses_action_menu` for "…"; the
type of the frame's `floatingAction` slot; the tab bar by
`apps/host/test/routing/host_shell_dock_test.dart`; a chat in any frame but
`CatchScreen.thread` fails in debug builds and tests; peer
views by `packages/catch_ui/test/patterns/catch_view_screen_test.dart`; where search and
Filter go, by eye.

## R8. Badges

- 22 tall pill, `label-badge`, pale tint, no outline. The neutral badge takes
  its fill from what it sits on, so it stays visible on a tile and on color.
- One meaning per tone. Neutral: a plain fact. Success: done or good. Warning:
  needs a look. Danger: failed or stopped. Info: on its way, or from elsewhere.
  Social: new.
- Solid is for the strongest badge in a block, or a badge on a photo. A dashed
  edge with no fill means still waiting, such as no reply yet.
- A badge marks the exception. The normal case has none, and a row has at most
  one: five green "Yes" pills say less than one "No".
- Three words at most. Dates, times and sentences are plain text beside the
  title, not a badge.
- On one line. Once the phone's text is set above 1.3 times its size, a badge
  may take a second line, so no word is cut. The kit does this by itself.

Check: audit `badgeH`, `outline`, `badgeSentence`.

## R9. Color, lines, shadows

- The base is black and white. Format color is the only chroma.
- Format color at full strength appears on the spotlight, the date tile and
  the format dot only. Never as a button fill on white.
- Status color is a pale tint, or `body-meta` text.
- Lines: between list rows only. Outlines: on controls only. Shadows: on
  floating things only.
- Every color is a token.

Check: audit `outline`, `shadow`; the raw color lints.

## R10. Fit

- Nothing is clipped or cut with "…" at 390 or 320 wide, or at text scale 1.3.
- Size by constraints, not fixed heights and widths, so text can grow.
- Nothing is hidden under the tab bar or the dock at the end of the scroll.

Check: audit fit pass at 390, 320 and `--text-scale 1.3`.

## R11. States

- Every screen that loads data has a loading, an empty and an error state.
  All three keep the same screen frame and top bar as the loaded screen.
- Loading has the shape of the page it becomes. `CatchDataBody` draws it from
  the page's own sections (`CatchAsyncBody` for one read), so a screen never
  draws a loading layout. Only a page's first empty or failed state centers;
  under a header it follows the header.
- An empty and a failed page look like siblings: an icon in a grey circle, a
  `title-bar` title, a sentence in `body`, one 48 button. Only the failure's
  icon is red. The title of a failure names what didn't load.
- Empty is one sentence and one action. A missing value does not change what
  a block looks like.
- What isn't there is empty, not failed. A page for something that was removed,
  or that someone may not see, has the grey circle and a way back. Red says
  that something broke and that trying again may help.
- **What went wrong shows where it happened.** A whole page: the failed page. One
  list or section: its last row, with Try again. A save or a send: a danger
  notice above the button. One field: the line under it. The whole app, such as
  being offline: the last line of the top bar (R3). It is said once: while a
  failed read shows on the screen, the line doesn't repeat it.
- While the phone is offline, `CatchErrorState` and `CatchLocalizedErrorBanner`
  say so by themselves: "Check your internet and try again". A failure whose cause
  is known, such as a refusal, passes its own `icon` and keeps its words.
- **While something saves, only its button changes.** The spinner stands where
  the label was, so the button keeps its size. Everything else keeps its look
  and waits: it takes no taps, but the page still scrolls and the back button
  works. Fading says "you can't change this", so a moment's wait fades nothing.
  A `CatchScreen` that scrolls its body does this by itself while an action of
  its dock is `loading`. Work that goes on beside the person, such as an upload
  or a save in the background, passes `pageWaits: false` to the dock.
- A notice (`CatchNotice.inline`) says one thing, stays as long as it is true
  and has two buttons at most, which it draws itself.
- A message over the page (`CatchNotice`) tells what just happened, such as
  "Link copied", and leaves by itself after a few seconds. So nothing that
  someone still has to do is said only there.
- The notice, the message over the page and the line in the top bar take the
  same colors and icons from their tone (`CatchNoticeTone`).
- A detail screen whose title loads late is handed the known name when it
  opens, so loading and error never show the parent list's title.

Check: capture coverage under `tool/ui_capture/capture_coverage`.

## R12. Words

American English. Sentence case. No dating language. Fictional names in
samples and tests. Text a person typed keeps its own case; never uppercase it
to fit a role.

- **Say it the way a host or guest would.** None of our own words, such as
  provider, roster, scope or eligible. The full list, with what to say
  instead, is `tool/copy/plain_words.json`.
- **One sentence before the action.** The rest goes behind a link, or goes.
- **A heading says what is in its box**, and each thing is said once.
- **An error names what failed and what to do**: "Your changes weren't saved.
  Try again." Only something that is really gone is called unavailable. An
  empty page says what will be here and offers the one thing that starts it.
- **A button says what will happen**, and the same act has the same words
  everywhere.
- **An event is "the event", never "the night".** It can be a morning run.
  "Night" is only a time of day, or part of a kind of event's name: quiz night.
- **Values read as a person says them**: ₹12,499, 1 day, 10 to 15 Dec. Never a
  code, an ID or a list of raw tags.
- **Dates are day first**, with the month as a word and no comma after the
  weekday: 12 Dec, Sat 12 Dec, 12 Dec 2026, 12 Dec, 6:30 PM.
  `AppTimeFormatters` writes them.
- **Confirmed or verified.** A phone or an email is confirmed when somebody typed
  the code we sent. Verified is only for the badge, where we checked who
  somebody is.
- Words about consent, privacy, refunds, payments and IDs can carry a promise.
  Make them plainer only if the promise stays the same.

Checks: `node tool/copy/check_plain_words.mjs` counts the messages that still
use a word on the list and fails when there are more;
the `catch_dates_are_day_first` lint reports a date a screen puts together itself.
The rest by eye.

## R13. Motion

Motion and haptics go through `CatchMotion` and the kit's haptic helpers. A
screen has no raw duration, no `Hero` and no direct `HapticFeedback` call.

- A light tick says that a finger changed a choice that stays on screen: a
  switch, a checkbox, an option, a segment, a tab, a step of a stepper or
  slider, a star score, a picked value. The kit's control ticks by itself,
  once per change.
- A page opens and closes as the phone's own pages do, so on an iPhone a swipe
  from the edge goes back. A route has no transition of ours.
- A menu fades in from its control. A dialog and a sheet move as the phone's do.
- Nothing ticks for a button, a row that opens something, typing, or a tap
  that changes nothing.

Check: the raw motion lints, and `catch_bottom_sheet_policy_test.dart` for a
page, dialog or sheet opened by hand and for `Hero`. Haptics by eye.

## Changing the kit

- Add a piece or a variant only when no existing piece fits. Say why in the
  pull request.
- A new piece, variant, field mode or slot lands with its Widgetbook story
  and a behavior test in the same pull request.
- A change to a painted value changes the token, this page and
  `audit_rules.json` together.

## Where each rule is enforced

| What | Where |
|---|---|
| Raw colors, raw text styles, hand-built controls, gutters, the scroll owner | The lints in `packages/catch_ui_lints`. `node tool/ci/check_flutter_workspace_analysis.mjs` runs them on your code; `docs/testing/catch_ui.md` explains the gates |
| Every number on this page, on every Host and guest app screen | The UI audit (`--app host`, `--app consumer`) and `tool/ui_capture/audit/audit_rules.json` |
| What each piece is for and its options | The piece's doc comment and `design/components/guidelines/*.md` |
| Which screens exist, their layout family and states | `design/screens/registry` and `design/screens/README.md` (adding a route) |
| Which screens are captured | `tool/ui_capture/capture_coverage` |
| The screen frame, scrolling, layering and naming | `docs/app_architecture.md` |

## The loop

1. Run the audit on main. Keep the run.
2. Fix the worst thing: a kit piece if many screens share the break, the
   screen if only it breaks.
3. Run the audit again with `--baseline <full path of the first run>`. No
   screen may get worse without a reason in the pull request.
4. A change to how screens look carries before and after images.

## History

The decisions behind these values are in
`docs/plans/ui_system_blueprint_and_conformance_audit.md` (D22 for type,
radius and button values; the owner decisions of 20 and 22 Dec 2026 for the
bar title and Host's platform font). That document is a record. It is not a
second rulebook.
