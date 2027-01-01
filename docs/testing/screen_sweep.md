---
doc_id: testing_screen_sweep
owner: release_operations
status: active
---

# The screen sweep

Part of the testing guide: [TESTS.md](../../TESTS.md). Its backend half is the
[Function sweep](function_sweep.md).

The sweep opens every page of Admin and of the website in a real browser and
uses it the way a person would. The page is the built app. The answers come from the real,
compiled Functions over the Function sweep's practice world on an emulator, so
a page and its backend are tested together. A new route is swept the day it is
added.

## What it does

On each page it:

- opens it and waits for it to finish loading;
- presses every row and control, including those inside the dialogs that opens;
- fills in every form and presses again;
- loads it again once for each Function it calls, with that call held and then
  failed.

These fail the check:

| Fault | Usual cause |
| --- | --- |
| A crash or console error | |
| The server answers with an error | For the website, its own words are printed under the list. |
| A Function refuses what the page sent by itself | The page and the contract disagree, or it asks for a record that isn't there. |
| "Loading" that never ends | A failed load has no message, or a load that is switched off counts as pending. Use `isLoading`, not `isPending`, for a query with `enabled`. |
| It claims there is nothing before the answer came, or after it failed | `data ?? []` drawn without checking whether the load worked. |
| Nothing shows when a load fails | |
| A link that goes nowhere, a control something covers | |
| `undefined`, `NaN` or `Invalid Date` on the page | |

The website is the production build with its own server. Its public pages are
built from the practice records, and its links (an RSVP, an offer, a rehearsal,
a demo) come from the sweep's [stories](function_sweep.md), told first. Where a
page reads the database itself, it reads the practice records under
`firestore.rules`.

A Function refusing what a person typed is fine. Every call is undone when it
ends, so pressing Delete or Send is safe, and nothing leaves the machine.

## Running it

Build the Functions (`npm --prefix functions run build`), start the Firestore
emulator and set `FIRESTORE_EMULATOR_HOST`. One area takes under a minute:

```bash
node functions/test/screens/admin.cjs --only=/safety --shots=/tmp/shots
```

The website needs its own build, for a practice project that exists nowhere:

```bash
node functions/test/screens/buildWebsite.cjs
node functions/test/screens/website.cjs --only=/organizers --shots=/tmp/shots
```

`--press=off` or `--fail=off` skips that half, and `--out=report.json` keeps
everything it saw, and `--log` says how long each website page took. CI runs
Admin in four parts and the website in three, beside their other checks.

## When it fails

Fix the page, then look for the same mistake elsewhere. If the practice world
is what's wrong, correct it in `functions/test/screens/records.cjs`. A new kind
of Admin detail page needs a sample id in `SAMPLE_IDS`; a new kind of website
page needs an address in `samplesFrom`, or in `LINKS` if a call hands it out.

`functions/test/screens/reviewed.json` holds what a person has judged right,
each with its reason. It is not a way to make a failure go away.

## The two apps

The same check runs over every route of the consumer app and of Outmore Host,
as Flutter widget tests. The app is the real one, with its router, providers
and repositories. `packages/catch_test_support/lib/practice_backend/` answers
its Firestore and Function calls from the real Functions, `firestore.rules` and
`firestore.indexes.json` on the emulator. The routes come from each app's
`router_topology_*.json`, so a new route is swept the day it is added; one with
a new kind of id fails until `records.cjs` has a sample for it.

Some addresses show a different screen by how they end, such as `?view=` or
`?tab=`. `host_screens.dart` and `consumer_screens.dart` list those endings from
the app's own enums, and `*_views_test.dart` fails when a new one is not listed.

On each route it opens the screen, makes each load fail once, and presses every
control, including those in what that opens. Besides the faults above, these
fail:

| Fault | Usual cause |
| --- | --- |
| Something did not load and the screen says nothing | The app frame's "Some of this didn't load" band covers a part drawn as empty. The screen should say so itself where it can. |
| A press was refused and nothing on screen changed | A write whose error nobody shows. |
| A control has no name | A press surface without a `semanticLabel`. A screen reader says only "button". |
| Nothing is said when photos or files are not allowed | A pick whose error nobody shows. The picker always refuses here. |
| A section starts further in, or further out, than its page | Side padding around a `CatchSection`. The page or the sheet sets the margin; a section adds none. |
| A crash | A page opened by a link has nothing behind it, so go back with `canPop()` or a fallback. |

A refusal the app shows is an answer. No trigger runs here, so once a press has
saved something, what goes wrong next counts only if it also does on a fresh
screen.

```bash
cd apps/host
CATCH_SCREENS_DO=open,fail,press CATCH_SCREENS_ONLY=/host/forms \
  flutter test -j 5 test/screens
```

`CATCH_SCREENS_DO` defaults to `open`. `CATCH_SCREENS_OUT=found.jsonl` collects
what was found instead of failing. `CATCH_SCREENS_TEXT=2` draws text at twice
its size, which finds rows that run off the edge. Without an emulator the tests
are skipped. The merge queue runs all of both apps for every change that touches
Flutter, and opens every screen once more at twice the text size. A word cut in
two fails too.

It cannot check the camera, push notifications, real payments, maps or how a
screen looks.
