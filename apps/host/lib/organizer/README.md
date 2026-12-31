<!-- GENERATED FROM design/features/host_feature_responsibilities.json. DO NOT EDIT. -->

# Host Organizer

Own the organizer as an operating entity: profile and media, publication readiness, defaults, Live Guide, team and host identity, payouts, insights, preview, and account-level controls.

## Ownership

- Primary route: `hostOrganizerScreen` (`/host/organizer`)
- Target root: `apps/host/lib/organizer`
- Migration status: target boundary defined; implementation still lives in listed legacy Host roots
- Responsibility contract updated: 2026-09-22

Current implementation roots:

- `apps/host/lib/organizer`
- `apps/host/lib/organizer/payments`
- `apps/host/lib/insights`

## This feature owns

- Own the /host/organizer destination, organizer selection, Edit, Insights, Preview, and settings spokes.
- Own organizer identity, type, contact data, media, publication coaching, and event defaults.
- Own team membership, ownership transfer, professional host profile, and hosted-organizer navigation.
- Own payout-account setup/status surfaces and organizer analytics query controls.
- Own account exit and organizer-level settings that do not belong to an event, audience, or communication workflow.

## This feature does not own

- Event inventory, Event Create internals, Event Manage mutations, or Today attention policy.
- Customer/audience membership, form authoring, message delivery, or shared public organizer-detail behavior.
- Provider-hosted onboarding internals, analytics computation, or backend authorization rules.

## Routes

Owned routes:

- `hostOrganizerScreen` — `/host/organizer`
- `hostOrganizersScreen` — `/host/organizers`
- `hostOrganizerEventDefaultsScreen` — `/host/organizers/event-defaults`
- `hostOrganizerLiveGuideScreen` — `/host/organizers/live-guide`
- `hostOrganizerTeamScreen` — `/host/organizers/team`
- `hostOrganizerPaymentsScreen` — `/host/organizers/payments`
- `hostOrganizerSalesScreen` — `/host/organizers/sales`

Typed handoffs:

- `hostCreateOrganizerScreen` — `/host/organizers/create-organizer`
- `hostEventsScreen` — `/host/events`
- `hostAppEventManageScreen` — `/host/organizers/:organizerId/events/:eventId/manage`
- `hostOrganizerDetailScreen` — `/host/organizers/:organizerId`

## Key code owners

| Owner | Source | Responsibility |
|---|---|---|
| `OrganizerScreen` | `apps/host/lib/organizer/organizer_screen.dart` | Actions: sign_in, retry_organizer_workspace, switch_organizer, open_organizer_setting. |
| `OrganizerPageEditScreen` | `apps/host/lib/organizer/page_edit_screen.dart` | Actions: update_organizer, update_organizer_media. |
| `OrganizerPageNotesScreen` | `apps/host/lib/organizer/page_notes_screen.dart` | Actions: pin_page_note, remove_page_note. |
| `OrganizerPageNoteScreen` | `apps/host/lib/organizer/page_note_screen.dart` | Actions: add_page_note. |
| `OrganizerWebAddressScreen` | `apps/host/lib/organizer/web_address_screen.dart` | Actions: add_web_address, check_web_address, remove_web_address, open_web_address, copy_web_address_record. |
| `OrganizerSettingsScreen` | `apps/host/lib/organizer/settings_screen.dart` | Actions: open_legal_link, request_account_deletion, sign_out. |
| `HostProfileEditScreen` | `apps/host/lib/organizer/profile_edit_screen.dart` | Actions: save_host_profile. |
| `OrganizerAgentsScreen` | `apps/host/lib/organizer/agents_screen.dart` | Actions: approve_agent_request, decline_agent_request, open_agent_activity, disconnect_agent, copy_agent_address. |
| `OrganizerAgentActivityScreen` | `apps/host/lib/organizer/agent_activity_screen.dart` | Actions: load_more_agent_activity. |
| `HostOrganizerEditController` | `apps/host/lib/organizer/edit/host_organizer_edit_controller.dart` | Actions: update_organizer, update_organizer_media. |
| `hostOrganizerScope` | `apps/host/lib/organizer/organizer_controller.dart` | Actions: retry_organizer_setting. |
| `HostOrganizerDefaultsSaver` | `apps/host/lib/organizer/edit/host_organizer_defaults_saver.dart` | Actions: save_event_defaults. |
| `HostInsightsScreen` | `apps/host/lib/insights/host_insights_screen.dart` | Actions: retry_insights, select_insights_range, open_insights_event_report. |
| `HostEventReportScreen` | `apps/host/lib/insights/host_event_report_screen.dart` | Actions: share_event_report, open_event_reviews, invite_event_guests, choose_event_guests, download_event_csv. |
| `OrganizerTeamScreen` | `apps/host/lib/organizer/team_screen.dart` | Actions: add_host, remove_host, transfer_organizer_ownership. |
| `OrganizerPaymentsScreen` | `apps/host/lib/organizer/payments_screen.dart` | Actions: connect_razorpay, refresh_razorpay, disconnect_razorpay, pay_bill. |
| `HostEventDefaultsScreen` | `apps/host/lib/events/event_defaults_screen.dart` | Actions: save_event_defaults, retry_event_defaults_save. |
| `OrganizerLiveGuideScreen` | `apps/host/lib/organizer/live_guide_screen.dart` | Actions: save_event_defaults. |
| `HostTeamManagementController` | `apps/host/lib/organizer/team/host_team_management_controller.dart` | Actions: add_host, remove_host, transfer_organizer_ownership. |
| `HostProfileController` | `apps/host/lib/organizer/host_profile_controller.dart` | Actions: create_host_profile, save_host_profile. |
| `AuthSessionController` | `packages/catch_pages/lib/account/auth_session_controller.dart` | Actions: sign_out. |
| `HostShellScreen` | `apps/host/lib/routing/shell/host_shell_screen.dart` | Actions: switch_organizer. |

## Shared dependencies

- `packages/catch_organizers/lib/data/organizers_repository.dart` — Transitional Organizer repository alias remains the canonical Flutter read/write seam during the domain cutover.
- `packages/catch_payments/lib/data/host_payment_account_repository.dart` — Provider-neutral payout account persistence and callable orchestration.
- `apps/host/lib/routing/shell/host_shell_screen.dart` — The shell owns global destination navigation and organizer scope.

## Data contracts

- `contracts/callable_responses/decide_agent_approval_response.schema.json`
- `contracts/callable_responses/disconnect_agent_response.schema.json`
- `contracts/callable_responses/get_organizer_crm_summary_response.schema.json`
- `contracts/callable_responses/list_agent_activity_response.schema.json`
- `contracts/callable_responses/list_agent_approvals_response.schema.json`
- `contracts/callable_responses/list_agent_connections_response.schema.json`
- `contracts/callables/add_organizer_manager_payload.schema.json`
- `contracts/callables/create_razorpay_host_payment_account_payload.schema.json`
- `contracts/callables/create_stripe_host_onboarding_link_payload.schema.json`
- `contracts/callables/decide_agent_approval_payload.schema.json`
- `contracts/callables/disconnect_agent_payload.schema.json`
- `contracts/callables/host_analytics_query_payload.schema.json`
- `contracts/callables/list_agent_activity_payload.schema.json`
- `contracts/callables/list_agent_approvals_payload.schema.json`
- `contracts/callables/list_agent_connections_payload.schema.json`
- `contracts/callables/refresh_razorpay_host_payment_account_payload.schema.json`
- `contracts/callables/refresh_stripe_host_payment_account_payload.schema.json`
- `contracts/callables/remove_organizer_manager_payload.schema.json`
- `contracts/callables/transfer_organizer_ownership_payload.schema.json`
- `contracts/callables/update_organizer_payload.schema.json`
- `contracts/firestore/contact_permissions.schema.json`
- `contracts/firestore/event_attendees.schema.json`
- `contracts/firestore/host_analytics_snapshots.schema.json`
- `contracts/firestore/host_profiles.schema.json`
- `contracts/firestore/organizer_payment_connections.schema.json`
- `contracts/firestore/organizer_team_memberships.schema.json`
- `contracts/firestore/organizers.schema.json`
- `contracts/storage/organizer_logo_images.schema.json`
- `contracts/storage/organizer_photos.schema.json`

## Focused tests

- `apps/host/test/organizer/edit/host_organizer_defaults_saver_test.dart`
- `apps/host/test/organizer/selection/host_organizer_identity_switcher_test.dart`
- `apps/host/test/organizer/team/host_team_management_controller_test.dart`
- `apps/host/test/organizer/team_screen_test.dart`
- `packages/catch_payments/test/domain/host_payment_account_test.dart`
- `apps/host/test/insights/host_insights_body_test.dart`
- `apps/host/test/insights/host_event_report_body_test.dart`
- `apps/host/test/insights/host_insights_controller_test.dart`
- `apps/host/test/organizer/organizer_screen_test.dart`
- `apps/host/test/organizer/page_edit_test.dart`
- `apps/host/test/organizer/settings_screen_test.dart`
- `apps/host/test/organizer/team_settings_memberships_test.dart`
- `apps/host/test/organizer/payments_body_test.dart`
- `apps/host/test/events/event_defaults_details_test.dart`
- `apps/host/test/events/event_defaults_retry_test.dart`
- `apps/host/test/organizer/agents_screen_test.dart`
- `apps/host/test/organizer/web_address_screen_test.dart`

## Maintenance

Do not edit this file directly. Update `design/features/host_feature_responsibilities.json`, then run:

```sh
node tool/design/build_host_feature_responsibilities.mjs
node tool/design/build_host_feature_responsibilities.mjs --check
```

The generator cross-checks the Host shell order, typed route contract, Dart symbols, data-contract paths, and focused tests.
