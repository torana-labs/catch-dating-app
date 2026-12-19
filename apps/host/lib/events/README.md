<!-- GENERATED FROM design/features/host_feature_responsibilities.json. DO NOT EDIT. -->

# Host Events

Provide the durable event and program inventory plus lifecycle workspace entry: upcoming schedule, history, bounded pagination, create, repeat, and manage navigation independent of Today’s operational queue.

## Ownership

- Primary route: `hostEventsScreen` (`/host/events`)
- Target root: `apps/host/lib/events`
- Migration status: implemented as a destination-owned vertical slice
- Responsibility contract updated: 2026-09-22

Current implementation roots:

- `apps/host/lib/events`

## This feature owns

- Own the /host/events route, its authentication and organizer-selection states, and the complete event inventory composition.
- Own independent active-schedule and history pagination, partial history recovery, cursor de-duplication, and stable session boundaries.
- Group events by lifecycle without duplicating Today’s command-centre policy.
- Own entry to create, repeat, event detail, and event manage flows while those destination features retain their mutations.
- Retain past events and future events outside Today’s time-sensitivity horizon.
- List private organizer programs as identifiable date-range and function-count rows alongside events, with bounded cursor pagination and exact-ID confirmation after creation.
- Own the Event-or-Program entry choice and the recoverable Program create flow while the existing Program workspace retains constituent function management.

## This feature does not own

- The attention policy, local attendance outbox merge, or Dress Rehearsal entry point.
- Event creation form state, Event Manage mutations, booking decisions, or Event Success runtime behavior.
- Constituent Program function, guest, team, lodging, transport, or operational workspace behavior.
- CRM, Forms, Inbox, Organizer, or global shell state.

## Routes

Owned routes:

- `hostEventsScreen` — `/host/events`

Typed handoffs:

- `hostCreateEventScreen` — `/host/organizers/:organizerId/create-event`
- `hostCreateProgramScreen` — `/host/organizers/:organizerId/create-program`
- `hostAppEventManageScreen` — `/host/organizers/:organizerId/events/:eventId/manage`
- `hostAppEventDetailScreen` — `/host/organizers/:organizerId/events/:eventId`
- `hostProgramWorkspaceScreen` — `/host/programs/:programId`

## Key code owners

| Owner | Source | Responsibility |
|---|---|---|
| `HostEventsTabScreen` | `apps/host/lib/events/events_screen.dart` | Upcoming, Drafts and Past as views of one screen, named in the link as view. Actions: retry_host_home, create_organizer, create_event (New and saved drafts), manage_event. |
| `HostEventsBody` | `apps/host/lib/events/events_body.dart` | One view of Events: Upcoming, Drafts or Past; the screen header switches them. Actions: retry_host_events, open_program. |
| `HostEventWorkspaceScreen` | `apps/host/lib/events/event_workspace_screen.dart` | Actions: repeat_event. |
| `hostEventsController` | `apps/host/lib/events/events_controller.dart` | Events, drafts, history and programmes for one organizer. Actions: retry_host_events (retryHostEventsReads). |
| `HostEventsTimelineController` | `apps/host/lib/events/presentation/host_events_timeline_controller.dart` | Actions: load_more_schedule, load_more_history, retry_event_history. |
| `HostShellScreen` | `apps/host/lib/routing/shell/host_shell_screen.dart` | Actions: switch_organizer. |
| `HostProgramCreateScreen` | `apps/host/lib/programs/planner/program_create_screen.dart` | Recoverable organizer-scoped Program creation route entered from Events. |
| `ProgramCreate` | `apps/host/lib/programs/programs/presentation/program_create_controller.dart` | Generated notifier for one account and organizer's Program creation: draft recovery from the command journal, exact saved-row confirmation and actor fences. |

## Shared dependencies

- `packages/catch_events/lib/data/event_repository.dart` — The shared repository owns canonical event queries; Events owns inventory pagination and display policy.
- `packages/catch_programmes/lib/parts/host_events_program_tile.dart` — The programmes context's Program row, with its date range, function count and lifecycle, which the Events inventory draws.
- `apps/host/lib/routing/shell/host_shell_screen.dart` — The shell owns global destination navigation and organizer scope.
- `apps/host/lib/programs/programs` — The Program domain retains creation orchestration and existing workspace behavior while Events owns the consolidated inventory entry point.

## Data contracts

- `contracts/callable_responses/organizer_program_list_response.schema.json`
- `contracts/callables/create_organizer_program_payload.schema.json`
- `contracts/callables/list_organizer_programs_payload.schema.json`
- `contracts/firestore/events.schema.json`
- `contracts/firestore/organizer_programs.schema.json`
- `contracts/firestore/organizer_team_memberships.schema.json`
- `contracts/firestore/organizers.schema.json`

## Focused tests

- `apps/host/test/hosts/events/events_bodies_test.dart`
- `apps/host/test/hosts/events/events_controllers_test.dart`
- `apps/host/test/hosts/host_events_timeline_controller_test.dart`
- `apps/host/test/programs/program_create_controller_test.dart`
- `apps/host/test/programs/program_create_provider_test.dart`

## Maintenance

Do not edit this file directly. Update `design/features/host_feature_responsibilities.json`, then run:

```sh
node tool/design/build_host_feature_responsibilities.mjs
node tool/design/build_host_feature_responsibilities.mjs --check
```

The generator cross-checks the Host shell order, typed route contract, Dart symbols, data-contract paths, and focused tests.
