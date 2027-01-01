A titled group of rows, which owns the lines between them.

**Registry:** `catch.section · catch.section_stack` · Flutter and React: `CatchSection` · In this system: `Catch.Section`

## When to use
Wrap every list in a Section. Put rows straight inside; never wrap one in side padding, a card or an outline. In both apps every section boxes its rows by itself, under a heading that lines up with the text in the box: one box with lines on iPhone, one piece per row on Android. Photos, maps, tiles and options keep their own shape: give their section `dividers="none"`. One small form that repeats down a page (a profile prompt) sits in a block of its own: on the web `container="tile"`, in the apps a `CatchSurface` around the section.

## What you provide
`title`, `kicker`, `count`, `action` (the one thing beside the title, in one size: a link that opens a screen such as "All 4", in ink with a chevron; a link that acts in place, in ink, with a spinner in its place while it is `busy`; or a fact such as "3 before doors", in grey with nothing to tap) and `note` (the same fact, as plain text; with an action it stands under the title), `dividers` (between, all, none), `container` (plain or tile, on the web), `timeline` (joins the rows’ leading markers with a line: a run of show, messages in order), `empty`, `more` (the apps: the rest of the list, as its last row: "Show 12 more", "Show fewer"; it shows loading and a failure too), `footer`, `columns` (2 or 3: one long list flowing down into columns, with no lines; one column on phones), children. `SectionHeader` is exported for headers without a list.

A part of a page that didn't load is a section with no rows whose `more` carries the `error` and a "Try again". The rest of the page stays.

## How it adapts
The title is a responsive section title: 24 on phones and tablets, 30 on desktops; in Host it is 17 on iPhone, the size of a row's title, and 14 on Android, both in the quieter ink. A link or note that would squeeze the title drops under it. Inside a tile the lines inset with the rows. Rows meet at a hairline; anything else in a section (chips, a note, a map, text) gets 12 px before and after from the section, so content never sits flush against its neighbour; in the apps it is 16, the same as at the box's sides. A list holding a selected row is a pick list, like the sidebar: no lines, rows 2 px apart, no chevrons, the choice as a pill. On phones, with nothing selected, the same list keeps its lines.

## States and motion
Static; rows animate in.

<!-- generated:flutter:start -->
## Flutter

`catch.section`:
- `CatchSection`
`catch.section_stack`:
- `CatchSectionList`
- `CatchSectionList.inset`
- `CatchSectionList.responsive`
<!-- generated:flutter:end -->

## Replaces
Every hand-built section title, "All" link and list. `dividers` is where your rule 7 call lands.
