Picks one of a few. In the apps it has two looks: the pages of a screen are words with a line under the open one, and a setting is a pill track.

**Registry:** `catch.tab_rail` · Flutter and React: `CatchPageTabBar` · In this system: `Catch.Segmented`

## When to use
**Pages** (`CatchPageTabBar.pages`) are the views of one screen: Overview and Guests; Now, Guests, Scores, Room. `CatchViewScreen` draws them under the title and no screen draws its own. **Segmented** sets one thing with two to four short values: a period, a list or a map. In a form it also answers a question: nothing is chosen until someone picks (`answer` on the web, a null `selected` in Flutter), and options that do not fit stand one to a line. Neither filters a list: numbers over the list do (`CatchMetricPicker`), else chips, else Filter in the search field. Use navigation for moving between screens.

## What you provide
`items` (value, label, count), `value` or `defaultValue`, `onChange`, `label`; the pill track also takes `size` (md 40, sm 32) and `fill`.

## How it adapts
Words stand 24 apart at the row title’s size and start at the page’s edge; when they do not fit they scroll, and the open one stays in view. The pill track is white on a tile and night on dark. Its options never clip: on the web, a track that does not fit scrolls with a fade and keeps the chosen one in view.

## States and motion
The line and the pill slide over 240 ms, and follow the finger when a phone swipes between pages. In the apps Tab reaches each option and draws a ring inside it; Enter or Space chooses it.

<!-- generated:flutter:start -->
## Flutter

`catch.tab_rail`:
- `CatchPageTabBar.pages`
- `CatchPageTabBar.segmented`
<!-- generated:flutter:end -->

## Replaces
HostSegmented and the live console tabs.
