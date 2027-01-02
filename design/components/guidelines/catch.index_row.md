One row for every list: events, people, guests, settings, tasks, notifications, plan steps, scores and bills.

**Registry:** `catch.index_row` · React: `CatchIndexRow`; Flutter: the rows by job below · In this system: `Catch.ListRow`

## When to use
Use inside a Section (or any `.c-list`) so lines come out right. Pick the leading slot that says what the row is about (a date tile for events, an avatar for people, an icon for settings and notices, a marker for tasks, a time for plan steps, a rank for scores) and one end for what you can do or read.

A row has named parts in fixed places: an optional leading part, the text, and exactly one end. Things set side by side as equals must be the same kind; anything that isn't one of the row's defined parts gets its own line. The ends:

| End | Draws | Use |
|---|---|---|
| `none` | Nothing | The row is not tappable |
| `opens` | A chevron, always; a spinner while `busy` | Tapping the row opens something |
| `value` | A count, an amount, a time or a status, then a chevron if the row also opens. It sits on the title's line at the title's size, in the quieter ink | The row says one short thing |
| `action` | One small button, no chevron | Something other than opening the row: check in, let in, collect. While it is being done, `busy` puts a spinner in the label's place |
| `control` | A kit switch, checkbox or stepper | The row is a setting or a count, or one of several to pick |
| `answer` | Two to four answer buttons (`CatchAnswerInput`) | The row is answered in place: came or didn't; yes, maybe or no |

A choice row (`CatchChoiceRow`) draws its own ring there, filled on the answer that holds.

A button that does what tapping the row does is not an action: the row `opens`. The end never squeezes the text; it drops under it when it would take more than half the width, or when a value would wrap the title. A second line is one size smaller; color, not size, says what matters most. The line between two rows starts where their text starts. A `progress` meter runs the full width of the text under both, so the meters of a list line up. A row that signs someone out opens nothing: use a button.

## Rows named by job (Flutter)
R6 in `docs/ui_rules.md` names nine rows. Reach for the one that says what the row is for; it brings the right start and end, so a mix outside the table cannot be written. They are the only rows of the apps: what they are drawn with, `CatchIndexRow`, is internal to the kit.

| Row | For | Give it |
|---|---|---|
| `CatchLinkRow` | Something that opens: a page, a sheet, a picker | `title`, `onTap`; `support`, `icon`, `iconTone`, `value`, `badge`, `unread`, `busy`, `destructive` |
| `CatchPersonRow` | One person in a list | `name`; `imageUrl`, `square`, `support` or `preview`, `badge`, `unread`, `onTap`, `value`, `action` (one button or a `CatchRowEndAnswer`), `secondAction`, `selected` |
| `CatchEventRow` | One event in a list | `title`, `date`, `onTap`; `support`, `meter`, `status` or `action`, `selected` |
| `CatchSettingRow` | One thing that is on or off | `title`, `value`, `onChanged`; `support`, `busy` |
| `CatchCountRow` | One number to set | `title`, `value`, `onChanged`; `support`, `min`, `max`, `step` |
| `CatchChoiceRow` | One answer to a question that takes one answer, under the others | `title`, `selected`, `onTap`; `support`, `icon` |
| `CatchTaskRow` | One thing that waits for someone | `title`, `onTap`; `support`, `tone`. `CatchTaskRow.action` takes one button in place of the tap |
| `CatchFactRow` | A label and its value, only to read | `label`, `value`; `support`, `icon`, `rank`, `badge`, `meter`, `selected`, `action` for Copy, Export or Open file |
| `CatchReviewRow` | One review, only to read or to open | `title`, `stars`, `onTap`; `support`, `body`, `date`, `badge`, `reply` |
| `CatchTimelineList` | The steps of a plan, joined by a line | `steps`: each a `title`, a `status`; `time`, `subtitle`, `meta`, `onTap`, `tone` |

- A question of its own on a page is a section: its title is the question and each answer a `CatchChoiceRow`. In a list of settings it is a link row whose `value` is the chosen answer.
- A question that cannot change keeps its chosen answer at full strength and says why in the section's `footer`, in one line.
- In one list give every link row an icon or none, so the titles line up.
- `onTap: null` or `onChanged: null` means "not now". The row keeps its shape while a save is on its way. A person or an event without a tap is only to read, so it shows no chevron.
- A paragraph is text in the section, not a row.

## What you provide (React)
`title`, `subtitle`, `body` (wrapping text such as a review), `meta` with `metaTone`, `progress`; leading `avatar`, `date`, `icon` + `iconTone`, `marker`, `time` (beside the title, with the lines under it at full width; before a marker, in a column of its own), `rank` or any `leading`; `badge` after the title, or under it where the two do not fit on one line, so a badge never cuts the title; at the end `status`, `value`, `trailing` or children, `action`, `chevron`; `density` (compact 10, regular 12 by default, roomy 14); `wrap` (titles wrap instead of ending in …); `childrenSlot` (trailing, or below: chips or a strip of badges under the text); `unread`, `selected`, `done`, `disabled`; `href` or `onPress`.

## How it adapts
Icon tiles turn white on a tile; everything flips on night. Rows that link show a chevron unless they have another control.

## States and motion
Rest, hover layer, focus ring, selected (a grey block), unread (bold title and a coral dot), done (muted title), disabled. New rows slide in over 240 ms.

<!-- generated:flutter:start -->
## Flutter

`catch.index_row`:
- `CatchIndexRow`
<!-- generated:flutter:end -->

## Replaces
HostEventRow, HostGuestRow, HostPersonRow, HostSettingRow, HostTaskRow, AppNoticeRow, roster_row, notification_row, meta_row and 398 hand-drawn rows.
