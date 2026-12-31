---
doc_id: testing_planted_faults
owner: release_operations
status: active
---

# Planted faults

Part of the testing guide: [TESTS.md](../../TESTS.md).

A test can run a line of code without checking what it does. To find those
lines, `tool/audit/planted_faults.mjs` makes a small mistake on purpose, runs
the tests that can reach it, and puts the line back. A mistake no test notices
marks code nothing really checks.

## Every week

`planted-faults.yml` plants 32 mistakes on Saturday morning, on machines of its
own. Nothing in the repository, the database or a deployed environment changes.
It keeps one issue, "Backend mistakes no test would notice", and closes it when
every listed mistake is noticed. Mistakes already listed are tried again first,
so one stays on the list until it is dealt with, and new ones fill the rest.

For each one:

- **Someone would feel it.** Add the case that would have caught it, against
  the code people really use.
- **It changes nothing for anyone.** Add it to
  `tool/audit/planted_faults_reviewed.json` with the reason. The entry stops
  applying when the line changes.
- **Nobody needs the code.** Remove it.

## The mistakes

It turns a condition around, swaps equal and not equal, lets either of two
conditions do, drops a write, counts one off, returns the opposite answer, or
loses a fallback. It leaves out mistakes that are nearly always harmless, such
as moving a limit from "under 60" to "60 or under".

For each one it runs, nearest first: up to 40 unit tests, up to 6 database
tests, and [the Function sweep](function_sweep.md) for up to 8 Functions the
line can reach. A test that also fails without the mistake doesn't count.

## On your own machine

```bash
npm --prefix functions run build
firebase emulators:exec --project demo-catch-planted --only firestore "node tool/audit/planted_faults.mjs --plant 5"
```

Stopping it halfway can leave a mistake in `functions/lib`; build again. The
same `--seed` plants the same mistakes.

## What this doesn't show

It covers the backend only, a small sample at a time, and only mistakes on one
line. A noticed mistake says some test failed, not that its message was clear.
