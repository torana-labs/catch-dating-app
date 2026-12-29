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

- White page. Content starts 20 from each side.
- 28 between sections. 12 between things inside a section.
- One thing scrolls the page: the screen frame. `docs/app_architecture.md`
  owns the screen frame, the scroll owner and the body recipes.
- A section does not repeat a title the top bar or the selected tab already
  shows.
- A guest app screen shows a name, date or place once. The heading names the
  subject, so a bar title that says the same waits until the heading has
  scrolled away, and a picture never carries the name again. Rows and cards
  about other events or people name their own. Host is a tool: its tables and
  boards may repeat a value on every row.

Check: the screen sweep (a section off its page edge); the
`catch_section_adds_no_side_margin` lint; audit `edge`, `gap` and `repeat`; the
scroll-owner lint.

## R3. Top bar

- Every screen has one `CatchTopBar`. Its title is always the bar title role:
  20 / 600 in the platform font. A screen never sets a title size or style.
- The bar has six kinds, chosen by what the screen is: `tabHome` (a tab's
  root), `tool` (a pushed working screen), `subject` (one event, person or
  form), `step` (one step of a flow), `live` (during an event, on ink) and
  `moment` (welcome, done, published).
- A tab root has nothing at its start. A pushed screen starts with a bare back
  glyph; a covering one with close. No outlined back or close button.
- The small context line above the title names the parent record, or the step
  ("Step 2 of 3") with the progress line under the bar. No context line on a
  tab root or a moment.
- No filled or outlined button in the bar: the title is the heaviest thing in
  it. A labeled action is ink text in `label-action`, last in the bar, ending
  on the page's edge. Other bar actions are bare glyphs, before it.
- The title gives way last. When it and the labels do not both fit on a phone,
  a labeled action with a glyph shows the glyph, then a label takes a second
  line, and only then is the title shortened.
- `design/components/guidelines/catch.top_bar.md` describes each kind.

Check: audit `header` and `bar20`; the top bar contract check.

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
| bar title | 20 / 600 | The top bar title |
| `title-bar` | 17 / 700 | Sheet and card titles (not the top bar) |
| `title-row` | 16 / 600 | The first line of a row |
| `body-input` | 16 / 400 | Typed and picked values in fields |
| `body` | 15 / 400 | Sentences, values at the end of a row |
| `body-small` | 14 / 400 | Dense secondary text |
| `body-meta` | 13 / 400 | Second line of a row, hints, captions, field support text |
| `label-button` | 15 / 600 | Large buttons |
| `label-action` | 14 / 600 | Small buttons, chips, field labels, text links |
| `label-kicker` | 13 / 600 | Kickers, tile labels |
| `label-top-bar-context` | 13 / 600 | The context line above the bar title |
| `body-top-bar-status` | 13 / 400 | The status line under the bar title |
| `label-badge` | 12 / 700 | Badges, tab bar labels |
| `label-code` | 13 / 500, tracked | Codes |

The display roles are the brand font, floor 20. Everything else is the
platform font. `display-hero` (80), `display-xl` (64) and `body-lead` (19)
exist for the website and are not used on phone screens.

In the quiet register the display roles paint in the platform font instead:

| Asked for | Paints in Host |
|---|---|
| Section titles and headings (`display-xs`, `display-sm`, `display-section`) | 20 / 600, the bar title style |
| Subject names and numbers (`display-title`, metric tiles) | 28 / 600, tabular figures |
| The largest lines (`display-lg` and up; live screens) | 38 / 600, tabular figures |

- Weights are 400, 600, 700 and 760 only. 500 is for `label-code` alone.
- Nothing is set below 12.
- A chosen chip or tab does not change weight; the fill shows the choice.

Check: audit `size`, `weight`, `bar20`; the raw text style lints.

## R5. Blocks

`CatchSurface` is the only piece that draws a filled box.

| Block | Looks like | Use |
|---|---|---|
| Plain | No box | Text and lists on the page |
| Tile | Grey fill, 20 corners, no outline, no shadow | A group of related facts or one task |
| Nested | A tile inside a tile: 16 corners | One level only |
| Spotlight | A format color or ink, 24 corners | The one thing that matters most; one per screen |
| Floating | White with a shadow, 24 corners | Sheet, tab bar, menu, the dock's card on a wide window |

- A tile does not hold a list of two or more rows of people or events. Lists
  sit on the page.
- A tile is never empty. With no data it shows one line of text or is left
  out.
- Corners are 0, 10, 16, 20, 24 or a pill. Nothing else.

Check: audit `corner`, `spot2`, `nest3`, `nestSame`, `listInTile`; an empty
tile by eye.

## R6. Rows

Things set side by side as equals must be the same kind; anything that isn't
one of the row's defined parts gets its own line. A row's parts are an optional
start, its text, and exactly one end:

- **Nothing**: the row is not tappable.
- **Opens**: a chevron, always. No button repeats what the tap does.
- **Value**: a count, an amount, a time or a status; then a chevron if the row
  also opens.
- **Action**: one quiet chip for something other than opening the row (check
  in, let in, collect). At most 12 characters, and no chevron.
- **Control**: a switch, checkbox or stepper.

In Flutter the end is `CatchIndexRow.end`. Text never loses room to the end: a
title wraps to a second line before it is cut, and an end that would take more
than half the width drops under the text.

Six kinds of row use those parts. A row that fits none of them is a design
question, not a new mix.

| Row | Start | Text | End |
|---|---|---|---|
| Link | Optional icon | Title, support | Optional value, chevron |
| Person | Avatar | Name and one badge, support | Chevron or one action |
| Event | Date tile | Title, support, an optional meter as wide as the text | Status word, chevron |
| Setting | None | Title, support | Switch, stepper or small chips |
| Task | Status dot | Title, support | Chevron or one action |
| Fact | None | Label | Value; no tap |

- The title is `title-row`. The support line is `body-meta`, wraps to two
  lines, and is not cut with "…" at 390 wide.
- Lines appear only between the rows of one list.
- One list, one row kind and one density. A list does not mix a tall,
  featured form of a row with a compact one.

Check: `CatchIndexRow` requires `end:`, so a row without one does not compile;
audit fit findings on row second lines; the row kinds by eye.

## R7. Controls

- **Buttons.** Height follows the place: 48 on the page, in a block and in the
  dock; 36 in a row, where it is the row's action chip: tile fill, no outline,
  never primary. A top bar has text actions, not buttons (R3). Corners 10.
  Kinds: primary (filled), secondary, quiet (text), danger, and light for use
  on color.
- **The dock** has no surface and no line on a phone. The page scrolls under it
  and fades into its own ground above the buttons. One action is full width.
  With two, the secondary is text on the page's start edge and the primary
  sits at the end edge at its label's width.
- **One bar at the bottom.** On a phone, a Host page with back or close and its
  own dock hides the tab bar until you leave it. A tab's first screen keeps the
  tab bar, and the rail and sidebar never hide.
- One primary button per block, and none in a row.
- **Chips.** 38 tall pill, `label-action`, no shadow. Chips filter or pick
  several.
- **Fields.** An outlined box with 10 corners. The label sits above in
  `label-action`; the value is `body-input`; hints, errors and counters are
  `body-meta`.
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
- **One job, one control.** A segmented control switches between views of one
  list. Chips filter or multi-pick. Choice cards pick one option that needs a
  sentence of explanation. A switch turns one thing on.
- **Peer views.** On a phone, a screen's peer views swipe sideways as well as
  switch by tap. Wide windows switch at once with no swipe. A drag from the
  leading edge of a pushed page always goes back.
- Painted size and tap area are different things: a 36 chip still has a 44
  tap area.

Check: audit `btnH`, `chipH`, `corner`, `primary2`, `primaryScreen`; the
hand-built control lints; the type of the frame's `floatingAction` slot; peer
views by `packages/catch_ui/test/patterns/catch_view_screen_test.dart`; where search and
Filter go, by eye.

## R8. Badges

- 22 tall pill, `label-badge`, pale tint, no outline. The neutral badge takes
  its fill from what it sits on, so it stays visible on a tile and on color.
- Three words at most. Dates, times and sentences are plain text beside the
  title, not a badge.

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
- Empty is one sentence and one action. A missing value does not change what
  a block looks like.
- A detail screen whose title loads late is handed the known name when it
  opens, so loading and error never show the parent list's title.

Check: capture coverage under `tool/ui_capture/capture_coverage`.

## R12. Words

American English. Sentence case. No dating language. Fictional names in
samples and tests. Text a person typed keeps its own case; never uppercase it
to fit a role.

## R13. Motion

Motion and haptics go through `CatchMotion` and the kit's haptic helpers. A
screen has no raw duration, no hand-made `Hero` and no direct
`HapticFeedback` call.

Check: the raw motion lints; `Hero` and haptics by eye.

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
