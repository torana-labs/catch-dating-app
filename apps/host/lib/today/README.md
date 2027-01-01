<!-- GENERATED FROM design/features/host_feature_responsibilities.json. DO NOT EDIT. -->

# Host Today

Act as the organizer command centre: show the live or next event, surface every authoritative time-sensitive task inside the policy horizon, and route the host to the safest immediate action.

## Ownership

- Primary route: `hostTodayScreen` (`/host/today`)
- Target root: `apps/host/lib/today`
- Migration status: implemented as a destination-owned vertical slice
- Responsibility contract updated: 2026-09-22

Current implementation roots:

- `apps/host/lib/today`

## This feature owns

- Own the /host/today route, its authentication and organizer-selection states, and its provider-free body composition.
- Listen to the organizer's live and coming events, the featured event's roster and roster labels, and read the thirty-day host report through its cache, independently of the Events inventory controller.
- Listen to the server-evaluated attention rows and their evaluation schedule under manager rules, compute coverage from the generated policy catalog, and merge device-local attendance retry or conflict work.
- Own the one list of what a person has to do for an organizer outside its events: refunds to make, the bill, agents' requests, payments, WhatsApp, the web address and the optional setup. The Organizer tab marks its pages from the same list.
- Order work by urgency, consequence, deadline, and stable identity without inferring mandatory tasks from missing optional data.
- Own typed handoffs to the door, messages, the live console, Events, Event Manage, Audience Responses, Inbox, Payouts, organizer insights and event creation.
- Keep incomplete attention sources visible so the screen cannot claim a false all-clear.
- Offer a new host the setup steps the server says are not done (first person, a finished practice event, the public page for its owner) last, under When you have time, each opening the screen that does it, until they are done or hidden on this device.
- List what this host left unfinished, each opening where it stopped, except while an event is live: the event drafts on this phone and saved for the team, and the connections they started.

## This feature does not own

- The durable event inventory, history pagination, event creation internals, or event-management mutations.
- CRM segmentation, form authoring, messaging workflows, organizer settings, payout onboarding behavior, or rehearsal runtime internals.
- A generic notification feed, a setup step whose read is missing or failed, or speculative reminders derived from null setup fields, unread messages, aggregate counts, or zero staff grants.

## Routes

Owned routes:

- `hostTodayScreen` — `/host/today`

Typed handoffs:

- `hostEventsScreen` — `/host/events`
- `hostAppEventManageScreen` — `/host/organizers/:organizerId/events/:eventId/manage`
- `hostApplicationDetailScreen` — `/host/audience/applications/:applicationId`
- `hostAudienceScreen` — `/host/audience`
- `hostInboxScreen` — `/host/inbox`
- `hostOrganizerPaymentsScreen` — `/host/organizers/payments`
- `hostEventRehearsalStartScreen` — `/host/organizers/:organizerId/rehearsals/new`
- `hostAddCustomerScreen` — `/host/audience/people/new`
- `hostOrganizerScreen` — `/host/organizer`
- `hostOrganizerSalesScreen` — `/host/organizers/sales`
- `hostOrganizerBillScreen` — `/host/organizers/bill`
- `hostOrganizerMessagingScreen` — `/host/organizer/:organizerId/messaging`

## Key code owners

| Owner | Source | Responsibility |
|---|---|---|
| `HostTodayScreen` | `apps/host/lib/today/host_today_screen.dart` | Actions: sign_in, open_operational_event, open_attention_task, open_door, message_guests, open_live_console. |
| `HostTodayBody` | `apps/host/lib/today/host_today_body.dart` | Structural owner. |
| `hostTodayController` | `apps/host/lib/today/host_today_controller.dart` | Structural owner. |
| `HostShellScreen` | `apps/host/lib/routing/shell/host_shell_screen.dart` | Actions: switch_organizer. |

## Shared dependencies

- `packages/catch_events/lib/data/event_repository.dart` — Shared canonical event reads; Today owns only its bounded projection.
- `packages/catch_bookings/lib/data/host_attendance_outbox.dart` — Device-local absolute attendance operations are intentionally merged after the server projection.
- `packages/catch_insights/lib/domain/host_attention_item.dart` — The insights context's attention projection, which Today's attention list draws.
- `packages/catch_insights/lib/data/host_attention_repository.dart` — The insights context's attention reads, which Today's feed loads.
- `apps/host/lib/routing/shell/host_shell_screen.dart` — The shell owns global destination navigation and organizer scope.

## Data contracts

- `contracts/catalogs/host_attention_policies.json`
- `contracts/firestore/event_assistance_cases.schema.json`
- `contracts/firestore/events.schema.json`
- `contracts/firestore/organizer_attention_items.schema.json`
- `contracts/firestore/organizer_attention_schedules.schema.json`
- `contracts/operations/event_assistance_delivery_work.schema.json`
- `contracts/operations/work_item.schema.json`
- `contracts/shared/host_attention_common.schema.json`

## Focused tests

- `packages/catch_insights/test/domain/host_attention_item_test.dart`
- `apps/host/test/today/host_today_controller_test.dart`
- `apps/host/test/today/host_today_body_test.dart`
- `apps/host/test/today/host_todos_test.dart`
- `apps/host/test/today/host_today_setup_controller_test.dart`
- `apps/host/test/today/host_today_setup_screen_test.dart`
- `packages/catch_insights/test/parts/host_today_parts_test.dart`

## Maintenance

Do not edit this file directly. Update `design/features/host_feature_responsibilities.json`, then run:

```sh
node tool/design/build_host_feature_responsibilities.mjs
node tool/design/build_host_feature_responsibilities.mjs --check
```

The generator cross-checks the Host shell order, typed route contract, Dart symbols, data-contract paths, and focused tests.
