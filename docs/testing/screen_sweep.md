---
doc_id: testing_screen_sweep
owner: release_operations
status: active
---

# The screen sweep

Part of the testing guide: [TESTS.md](../../TESTS.md). Its backend half is the
[Function sweep](function_sweep.md).

The sweep opens every page of Admin in a real browser and uses it the way a
person would. The page is the built app. The answers come from the real,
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
| A Function refuses what the page sent by itself | The page and the contract disagree, or it asks for a record that isn't there. |
| "Loading" that never ends | A failed load has no message, or a load that is switched off counts as pending. Use `isLoading`, not `isPending`, for a query with `enabled`. |
| It claims there is nothing before the answer came, or after it failed | `data ?? []` drawn without checking whether the load worked. |
| Nothing shows when a load fails | |
| A link that goes nowhere, a control something covers | |
| `undefined`, `NaN` or `Invalid Date` on the page | |

A Function refusing what a person typed is fine. Every call is undone when it
ends, so pressing Delete or Send is safe, and nothing leaves the machine.

## Running it

Build the Functions (`npm --prefix functions run build`), start the Firestore
emulator and set `FIRESTORE_EMULATOR_HOST`. One area takes under a minute:

```bash
node functions/test/screens/admin.cjs --only=/safety --shots=/tmp/shots
```

`--press=off` or `--fail=off` skips that half, and `--out=report.json` keeps
everything it saw. CI runs all of Admin in four parts beside the other Admin
checks.

## When it fails

Fix the page, then look for the same mistake elsewhere. If the practice world
is what's wrong, correct it in `functions/test/screens/records.cjs`. A new kind
of detail page needs a sample id in `SAMPLE_IDS`.

`functions/test/screens/reviewed.json` holds what a person has judged right,
each with its reason. It is not a way to make a failure go away.
