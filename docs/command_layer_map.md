---
doc_id: command_layer_map
owner: recursive_audit_loop
status: active
---

# Command Layer Map

Which surface calls which product command, which shared modules each command
stands on, and which older paths still repeat a command's job. The command
contract itself (envelope, receipts, effect classes) lives in
[Backend Operation Catalog](backend_operation_catalog.md#product-commands);
this page is the map reviewers check a change against.

## The rule

One capability has one backend implementation (owner decision, 18 Nov 2026;
issue #2058). A surface (website try-it, Catch Host, the `catch` CLI, AI
tools for connected agents, later WhatsApp) calls the command listed in
`contracts/commands/catalog.json`. It never adds its own callable, parser,
page reader, AI client or write path for the same job. Shared plumbing lives
in one module each, listed below.

## Surfaces, commands and shared modules

Solid lines are live callers on main. Dashed lines are listed in the catalog
or built but not called yet.

```mermaid
flowchart LR
  subgraph Surfaces
    W[Website try-it]
    H[Catch Host]
    C[catch CLI]
    T[AI tools]
  end
  subgraph Commands
    WE[workspace.ensure]
    OI[organizer.import-from-link]
    EI[event.import-from-link]
    ED[event.plan]
    FI[form.import-from-link]
    GI[guests.import-list]
    SI[sales.import-past]
    PK[promotion.create-kit]
    NP[night.plan]
  end
  subgraph Shared
    ENV[envelope.ts + commandReceipts]
    WS[workspace.ts + workspaceExpiry/Disposal]
    LR[linkRead.ts: Supply Intake reads]
    PR[pageRead.ts: budgets, do-not-list, page fetch]
    SUP[listingSuppressions registry]
    AI[aiFallback core: policy, ledger, cache, audit]
    AIX[aiPage / aiForm / mappingFallback]
    GIC[guestImport + hostRosterIntake core]
    FRM[formImport + organizerForms]
    EVT[progressiveSetup event service]
    INV[inviteLinks]
    NPL[nightPlan + planSetup]
    SR[pastSalesReport + commercialTerms]
  end
  W --> WE & OI & EI & GI & SI & PK & NP
  W -. owner preview .-> FI
  H --> GI
  H -.-> WE & OI & EI & FI & SI & PK & NP
  C --> WE & OI & EI & FI & GI & SI & PK & NP
  T --> ED
  T -.-> Commands
  Commands --> ENV
  WE --> WS
  OI & EI --> LR
  LR --> PR
  LR --> SUP
  FI --> PR
  PR --> SUP
  FI --> FRM
  EI & ED --> EVT
  GI --> GIC & EVT
  SI --> GIC & SR & EVT
  PK --> INV
  NP --> NPL & EVT
  OI & EI & FI & GI & SI --> AIX
  AIX --> AI
```

## Live callers by command

The catalog lists `website`, `catch_host` and `cli` for every command except
three. Connected agents and the website call `event.plan`; only connected
agents call `message.event-update` and `groups.sort-answers`. The table records
who calls each one on main.

| Command | Callable | Website try-it | Catch Host | `catch` CLI |
|---|---|---|---|---|
| `workspace.ensure` | `ensureTryItWorkspace` | yes | no (calls `createOrganizer`, which shares `stageOwnedOrganizerCreate`) | yes |
| `organizer.import-from-link` | `importOrganizerFromLink` | yes | no | yes |
| `event.import-from-link` | `importEventFromLink` | yes | no | yes |
| `event.plan` | `planEvent` | yes; a person changes any part of the plan on `/host/events/review/` | no (calls `createPrivateEventSetup`, which shares `progressiveSetup`, and the plan and form services) | no |
| `event.approve-plan` | `approveEventPlan` | yes; a person approves what `event.plan` saved | no (publishes through `setEventPublication`'s and `publishOrganizerForm`'s handlers) | no |
| `message.event-update` | `prepareEventUpdate` | no; agents only preview it, and a person approves it on `/host/agents/` | no (sends through `sendEventBroadcast`, which Catch Host calls) | no |
| `groups.sort-answers` | `sortTypedAnswers` | no; agents only preview it, and a person approves it on `/host/agents/` | no (saves through `configureEventAssignmentFeatures`, which Catch Host calls) | no |
| `form.import-from-link` | `importFormFromLink` | owner preview only, until the staging check passes | no | yes |
| `guests.import-list` | `importGuestList` | yes | yes | yes |
| `sales.import-past` | `importPastSales` | yes | no | yes |
| `promotion.create-kit` | `createPromotionKit` | yes | no (calls `createEventInviteLink`, which shares `inviteLinks`) | yes |
| `night.plan` | `planNight` | yes | no (calls `saveEventSuccessPlanSetup`, which shares `planSetup`) | yes |

Organizers' connected agents (surface `agent`, #3132) reach the catalog through
the MCP door in `functions/src/surfaces/website/commands/agentDoor`. Its tool list is generated
from the catalog and offers only the commands and `reads` whose `scope` the
agent's grant holds. `reads` lists what an agent may look up. A read is not a
command: it changes nothing and has no envelope. The same rule holds for it:
it returns what the Host app shows that member, from the app's own query or
server read. `operations/src/command-tools`, the provider-neutral adapter for
other AI clients, is called only by its tests. A command
lists `agent` only once the door calls it, and only `organizer_manager`
commands may: try-it commands write into the caller's own workspace.
`operations/scripts/check-command-catalog.mjs` enforces both. No WhatsApp path
calls a command yet.

## Shared modules: one each

| Concern | The one module | Notes |
|---|---|---|
| Envelope, replay, receipts | `functions/src/platform/commands/envelope.ts` on `platform/records/commandReceipts.ts` | Apply reuses the preview's idempotency key. |
| Try-it workspace and expiry | `surfaces/website/commands/workspace.ts`, `workspaceExpiry.ts`, `workspaceDisposal.ts` | 30 days after the last command, unless the owner has signed in to Catch Host. |
| Link reads through Supply Intake | `surfaces/website/commands/linkRead.ts` | Organizer and event imports. |
| Link reads outside Supply Intake | `domain/supply/pageRead.ts` | Form import, Luma claim check; budgets also spent by `linkRead.ts`. |
| Do-not-list | `platform/listingSuppressions/registry.ts` | Checked before any read. |
| AI reads | `commands/aiFallback` (runner, ledger, policy) | Callers: `aiPage.ts`, `domain/forms/formImport/aiForm.ts`, `domain/bookings/guestImport/mappingFallback.ts`. Off until switched on. |
| Guest rows | `domain/bookings/guestImport/*` + `domain/bookings/hostRosterIntakeCore` | Every guest file goes through one review session. |
| Event drafts | `domain/events/progressiveSetup/service.ts` | Same path the Host app uses. |
| Unclaimed-organizer match | `organizers/phoneLeads` (`findClaimableOrganizers`) | The only phone-to-organizer read; claims still go through `requestOrganizerClaim`. Catch Host setup step one calls both through `OrganizerClaimsRepository`. Off until switched on (`shadow_profiles.md`). |

## Known duplicates

Ranked by risk. Retire an old path only behind the seam: a deployed callable
stays until no supported app build calls it.

| What is done twice | Where | Plan | Status |
|---|---|---|---|
| Catch Host guest import split across two callables | `packages/catch_audience/lib/data/host_roster_intake_repository.dart`, `functions/src/domain/bookings/hostRosterIntakeApply.ts` | App revise and apply move onto `guests.import-list`; the old callable stays for older builds | Done in #2249; the old callable stays until older builds fall below the support floor |
| Older app builds write `eventSuccessPlans` directly | `firestore.rules` (`match /eventSuccessPlans`) repeats `planSetup` checks | Close client create and update once older builds fall below the support floor | Needs support floor |
| Two Anthropic clients, four spend ledgers | `domain/programmes/assistant/provider.ts` and `budget.ts`; `aiFallbackUsage`; sales provider grants; `supplyIntakeUsage` | Move the assistant onto the operations provider with federation tokens; one reserve-then-settle ledger shape | Open |
| Host fee figures typed twice | `website/src/content/pricing.ts` vs `commercialTerms` used by `sales.import-past` | Generate the website figures from commercial terms, or check they match | Open |
| Structure defaults computed twice | `packages/catch_formats/lib/domain/event_success_structure.dart` and `functions/src/domain/live/eventSuccess/nightPlan.ts` | App asks `night.plan` for a preview | Open |
| Guest rows without review | `importEventAttendees` still accepts file-format rows | Restrict to manual adds; files go through `guests.import-list` | Open |
| Client-less application import | `previewOrganizerApplicationImport`, `importOrganizerApplications` (own CSV mapping) | Delete, or route through the guest-import core | Deleted in #2243; importing past responses is rebuilt on native forms (#2062) |

## Before adding a capability

1. Search the catalog and this map. If a command already does the job, call it.
2. If a surface needs something the command lacks, extend the command (a new
   input mode, an optional response field) rather than adding a callable.
3. New response fields are optional, so older clients keep validating.
4. Reads of outside pages go through `linkRead.ts` or `pageRead.ts`; AI reads
   go through the `aiFallback` core; guest rows go through the guest-import
   core.
5. Keep the catalog's `surfaces` truthful and update the tables above in the
   same PR.
6. Give the command a `scope` from the catalog's `scopes`. Add a new scope only
   with the first command that needs it, with the title and description the
   agent consent screen shows, and mark it `sensitive` when it covers contact
   details or money.
