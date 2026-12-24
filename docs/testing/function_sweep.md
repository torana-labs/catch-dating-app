---
doc_id: testing_function_sweep
owner: release_operations
status: active
---

# The Function sweep

Part of the testing guide: [TESTS.md](../../TESTS.md).

The sweep calls every callable Function the way real people would and fails on
anything that breaks. A new Function is swept the day it is added: nobody has
to write a test for it first.

## What it does

It fills an emulator with a **practice world**: one sample record of every
collection, built from the contracts in `contracts/firestore`, all belonging to
the same few sample people. It then calls each Function:

- as someone signed out, a stranger, a guest, a host, an owner and staff;
- with the least its input contract allows, the most, and each optional field
  and each listed value on its own;
- twice at the same moment;
- with every record it reads in its oldest form (required fields only), and
  with each record it changes missing.

It also holds each Function to its access policy
([Backend operation catalog](../backend_operation_catalog.md)): it fails when
anyone gets in whom the policy doesn't name. `ADMITS` in `verdict.cjs` says who
that is for each policy, so a new policy needs a line there.

A refusal that says why is fine. These are not:

| Fault | Usual cause |
| --- | --- |
| It crashes, or answers only `internal` | An expected case throws a plain `Error`. Throw an `HttpsError` the person can act on. |
| A query has no index | Production refuses it. Add the index to `firestore.indexes.json`. |
| It stores a record outside its contract | Part of a record was saved where none existed, or the contract is wrong. |
| It takes over 20 seconds | |
| It crashes when a provider is down or refuses | A bare `fetch` or SDK call. Use `fromOutside`. |

Nothing leaves the machine: network calls stop at the edge. That is a provider
on a bad day, so the Function must say who isn't answering; it is then called
again with the provider answering "no". A crash in either case fails the check.
Wrap calls to a service we don't run in `fromOutside`
(`functions/src/shared/outsideService.ts`).

The index check also runs under every other emulator test
(`enforceIndexes.preload.cjs`), since the emulator itself never asks for one.

## Ways in

Many Functions work only when records agree with each other, such as a claim
that is waiting for review. `ways_in.json` keeps one working setup per
Function. The explorer finds them by watching what a Function reads and
changing one thing at a time:

```bash
node functions/test/sweep/explore.cjs --only=myFunction --budget=2000 --out=/tmp/found.json
node functions/test/sweep/saveWaysIn.cjs /tmp/found.json
```

## Stories

Some work only makes sense in order: a message can't be approved before it is
drafted. A story in `functions/test/sweep/stories/` does such work from start to
finish through the real Functions, each answer feeding the next call, and every
step has to succeed:

```bash
node functions/test/sweep/stories.cjs --only="a quote" --log
```

Prefer a story to an entry under `unreached`.

## Running it

Build first (`npm --prefix functions run build`), start the Firestore emulator
and set `FIRESTORE_EMULATOR_HOST`. One Function takes a few seconds:

```bash
node functions/test/sweep/sweep.cjs --only=myFunction --out=/tmp/sweep.json
```

CI runs all of them in three parts (`functionSweep1` to `functionSweep3`) with
the other emulator tests. All three together take about 90 seconds on a laptop.

## When it fails

Fix the Function, then look for the same mistake elsewhere: most faults come in
families. `reviewed.json` holds what a person has judged right, each with its
reason:

- `strangers`, `signedOut`: Functions that answer more people than their policy
  names, such as one that tells a stranger they have no booking.
- `inStories`: Functions only a story gets into. The story test checks the list.
- `unreached`: Functions the practice world can't get into yet, with what stops
  them. The sweep still checks that they refuse properly.
- `faults`: known answers with their reason, and what removes the entry.

Add to `reviewed.json` only when the behavior is right. It is not a way to make
a failure go away.
