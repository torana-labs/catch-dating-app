The bottom action bar: one primary action with a secondary action or a summary beside it.

**Registry:** `catch.bottom_action · catch.club_dock` · Flutter and React: `CatchDock` · In this system: `Catch.Dock`

## When to use
Use one dock per screen for the step's main action (Save, Book, Continue). Put a price or date in `summary` on booking screens of the apps.

## What you provide
In the apps: `primary`, `secondary`, `summary` (or a child), `placement` (auto, bar, card). On the web: children, or `recipe="pane"` with `primary`, `secondary`, `danger`, `note` and `next`.

## How it looks
A bar has no surface and no line. The page scrolls under it and fades into its own ground over 40 px, solid from 8 px above the buttons down to the edge of the screen (`CatchDockTokens`). One action fills the row. With two, the secondary is text that starts on the page's content edge, and the primary sits at the trailing edge at its label's width, from 150 px to 60% of the row. When large text leaves no room for both, the primary takes the full width and the secondary the line above.

## How it adapts
A bar on phones and tablets; a floating card on desktops (the event page booking card). On the web, **pane** is the decision bar at the foot of a detail pane (Admin reviews): a note, a quiet danger action, a secondary and the primary, with what comes next; it stays in view while the pane scrolls.

## States and motion
Rises with the keyboard; hides on scroll down and returns on scroll up (app shells).

<!-- generated:flutter:start -->
## Flutter

`catch.bottom_action`:
- `CatchDock`
- `CatchDock.custom`
<!-- generated:flutter:end -->

## Replaces
HostBottomBar, the booking dock and the organiser follow dock.
