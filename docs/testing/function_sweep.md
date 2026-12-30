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
- once more a moment later, if the call works and carries a repeat id
  (`requestId` and the like), as an app does when its answer never arrives;
- with every record it reads in its oldest form (required fields only), and
  with each record it changes missing.

It also holds each Function to its access policy
([Backend operation catalog](../backend_operation_catalog.md)): it fails when
one of these people gets in whom the policy doesn't name. `ADMITS` in
`verdict.cjs` says who that is for each policy, so a new policy needs a line
there. [What this doesn't show](#what-this-doesnt-show) lists the limits.

A refusal that says why is fine. These are not:

| Fault | Usual cause |
| --- | --- |
| It crashes, or answers only `internal` | An expected case throws a plain `Error`. Throw an `HttpsError` the person can act on. |
| A query has no index | Production refuses it. Add the index to `firestore.indexes.json`. |
| It stores a record outside its contract | Part of a record was saved where none existed, or the contract is wrong. |
| It takes over 20 seconds | |
| It refuses the same request sent again, or does the work twice | The saved request is compared with a clock reading in it, or the revision is checked before asking whether this change is already saved. Give the first answer again. |
| It crashes when a provider is down or refuses | A bare `fetch` or SDK call. Use `fromOutside`. |

Nothing leaves the machine: network calls stop at the edge. That is a provider
on a bad day, so the Function must say who isn't answering; it is then called
again with the provider answering "no". A crash in either case fails the check.
Wrap calls to a service we don't run in `fromOutside`
(`functions/src/platform/callables/outsideService.ts`).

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

Every step that works is sent again too, and must get an answer and make nothing
new. `ONCE_ONLY` in `sweep.cjs` names the calls whose id isn't a repeat id, with
the reason.

Before each step, someone signed out and a passer-by send the very same call,
unless the policy or `reviewed.json` lets them in, and must be refused. The call
is about to work for the right person, so only who is asking can be wrong.

A story can also use a Function through its web address, as an outside program
does. `stories/assistant.cjs` connects an assistant and uses every tool a host
can give it, so a new tool fails there until a step uses it.

A story can also stand in for what the emulator doesn't have. All of it is
undone when the story ends:

- `provider(host, answer)` answers for a provider we call;
- `providers.openStripe()` and the others in `providers.cjs` answer in the
  shapes a provider documents and keep what they were told, so a story can pay
  and refund. What one doesn't know, it refuses by name: add it there;
- `later(10, "reconcilePublicEventPayments")` lets ten minutes pass and starts
  that timer;
- `settings(values)` sets environment settings;
- `swap(target, name, replacement)` replaces one method;
- `refuses(name, person, payload, words)` is a step that must be refused, with
  those words.

A story that gets answers from outside is then told again, once without each
answer, as if the service did its work and the line dropped before we heard. The
person must be told who isn't answering, and the same request sent again must
finish the story. A web hook or a timer is sent or started again, as it is in
production. A step that must not be sent twice says so with `unsure` and its
words for that. `stories.cjs --losing` does this by hand.

Prefer a story to an entry under `unreached`.

## Jobs nobody starts

About 300 Functions run on a timer or when a record changes. Nobody is there
to see one stop, so its work would quietly never happen. `jobs.cjs` runs them:

- each timer today, and 2, 40 and 400 days from now;
- each record job with its record made, deleted and changed one field at a time;
- each of these twice, since both kinds may be delivered twice.

The stories run them too: after every step, whatever the changed records would
start in production starts, and what those jobs change starts the next ones.

A job fails the check when it stops, stores a record outside its contract,
writes an error to the log, does its work twice, or gives up on a provider that
is down while nothing would start it again. `jobFaults` in `reviewed.json` holds
what a person has judged right; an entry that no longer happens fails as well.

```bash
node functions/test/sweep/jobs.cjs --only=expireEventWaitlistOffers
node functions/test/sweep/stories.cjs --jobs --file=booking
```

Two mistakes to avoid when writing one:

- **One bad record stops the rest.** A timer finds the same records every time,
  so go through them with `eachRecord` (`functions/src/platform/records`).
- **The log hides the error.** `{error}` in a log comes out as `{}`. Log
  `errorFacts(error)`; the linter insists.

The three jobs that start when a file is uploaded, and the plain web addresses,
are not run here.

## What this doesn't show

- **Which staff.** There is one staff person, who holds every role, so a wrong
  list in `adminRoles(...)` passes. Review the list against the handler.
- **Groups of one callable's own.** `confirmed(...)` and `custom(...)` accept
  any guest, host, owner or staff; only strangers and people signed out must be
  refused.
- **The wrong member of the team.** Stories try outsiders only. That a host
  can't do what only the owner may is checked where the sweep itself gets in.
- **Which link.** Whoever holds a link gets in; that a wrong link is refused
  belongs in the handler's own tests.

## Running it

Build first (`npm --prefix functions run build`), start the Firestore emulator
and set `FIRESTORE_EMULATOR_HOST`. One Function takes a few seconds:

```bash
node functions/test/sweep/sweep.cjs --only=myFunction --out=/tmp/sweep.json
```

CI runs all of them in three parts (`functionSweep1` to `functionSweep3`) with
the other emulator tests. All three together take about 90 seconds on a laptop.
The jobs (`jobSweep`) and the stories take about a minute each.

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
