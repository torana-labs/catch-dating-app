WHAT IS LEFT OF THE 174 POINTS, sorted by who mends it. Read on 2 January against `d51e90f417` (people: 1 to 87 with pictures at 390 and 1024; travel: 88 to 174 in the code). The number in front is the point's place in issue 3484. Check a line before you change it: some were found by reading only.

FOR EVERYBODY
- Order: a lost second tap (115) before everything else, then a failure that is missing or in the wrong place, then looks.
- 115 means: while one change saves, a second, DIFFERENT change is dropped although the control looks as if it can be pressed. Helpers: `WritesInTurn` (`packages/platform/lib/persistence/writes_in_turn.dart`) and `SavedWhenLeft`. Each place gets a test that changes two things quickly.
- Hand over in parts. What is in my hands within about an hour goes into the fourth set, the rest into the fifth.

DECIDED TODAY
- 12. Two buttons side by side are one kit piece with two forms: a main action with a quiet one beside it (as in the dock), and two equal ones. They share the line while both labels fit, else they stand one over the other. Buttons builds it from `CatchActionRow`; then every `CatchStack(direction: row)` and `Wrap` that holds buttons goes, and a lint keeps it so.
- 61. A page whose body is panes has one left edge: the bar starts where the first pane's words start. Fields does it in the kit (`CatchPaneLayout` with `CatchTopBar`), no screen passes anything.
- 62. A button that fills its row does so up to a column of 600. In a wider column it is as wide as its words (at least 200) and stands at the start edge. Buttons does it in the kit, no screen passes anything.
- 74. A row in a box takes the tap over the whole width of its box, its padding of 16 included, and its pressed ground fills that width. A row without a box takes it from edge to edge of its pane. Rows does it in the kit.
- 128. Something chosen that can't be changed keeps its look and only stops reacting.

CREATE (`create`, `events`, `door`, `live/assistance`, `live/rehearsal`)
- 115: the ten places and `event_defaults_saving.dart:138` from my message.
- 89: `event_assistance_runtime_limits_section.dart:142` "Seconds between tries", 1 to 3600, typed as a bare number; `hosted_event_membership_rules_section.dart:127`.
- 109: `door_screen.dart:361`, a failure that leaves by itself and isn't red, so the counter misses it.
- 12, after the kit piece: `door_scan_body:73`, `event_rehearsal_runtime_outcomes_section:36`, `event_assistance_queue_sheet:73`.
- 39: `door_scan_body` still uses `CatchSheet.contained`.
- 78: `host_luma_connection_sheet:151` draws its own event row.
- 80: `event_assistance_runtime_limits_section` and `event_assistance_late_join_form` open the time picker by hand: `CatchTimeField`.
- 81: the contract is given once by the form (`CatchFormScope`), nine places in `live/assistance` and `live/rehearsal`.
- 31: the play arrow means "practice" in `events_menu:47` and "take up again" in `host_operational_roster_section:133`.
- 95, 102, 105, 112, 118: as in my message.

START AND LIVE (`today`, `insights`, `live/formats`, `live/matches`, `live`)
- 101: eight `formats_*_body.dart` say "This didn't load" without saying what.
- 89: `formats_courts_setup_body.dart:86`. 111: `host_event_live_location_field.dart:93` fades the field while it saves.
- 31: the flag closes a run in `formats_run_body:226` and sweeps in `formats_crawl_body:208`; it belongs to "report".
- 84: lengths over an hour in minutes: `live_need_row:40`, `event_contest_labels:85`, `matches_body:622` and `:624`, `host_insights_body:72`. Use `duration(minutes)`.
- 80: `matches_plan_sheet` opens the time picker by hand. 12, after the kit piece: `matches_plan_sheet:65`, `host_event_report_body:128`.
- 81: three contract places in `live/formats`. 60: `host_event_plan_tournament` has 2 between two sections.
- 40: more than eight text styles on the first screenful: about 20 live pictures, 4 of Today, 6 reports. First see whether one kit piece causes most of them.
- 164: a team member who may not see money reads "Ticket sales ₹0, from 12 payments" in the event report. Without that permission the line goes.

PAGES (guest app, except Explore, chats and the profile)
- 115: `messaging_permissions_screen:166`, `host_membership_section:79`, the companion's wingman `:132`, `companion_matches_live_section:65`, `organizer_identity_section:386`, `cross_paths_event_consent_section:68`, `event_assignment_feature_choices_section:114`, `event_entry_section:71`, `organizer_about_section:114`, `event_success_room_map:384`.
- 102 and 105: `event_assignment_feature_choices_section:158`, `event_assignment_feature_sheet:26`, `event_message_sender_section:39`, `event_photos_live_section:49`.
- 51: the picture `public_profile_block_confirmation` shows its question over an empty gray page.
- 60: `event_photos_section`, `event_booking_dock`. 63: `your_plans_body:114` stretches its switch. 39: `event_map_card`.
- 69: the guest's own rounds are words, not the schedule list: `event_success_companion_moment_lead:76, 123, 130`, `event_success_attendee_reveal_surface:163, 217`.
- 12, after the kit piece: `dashboard_home_body:144`, `event_joined_celebration_screen:143`, `event_message_sender_section:81`, `event_page_section:182`.
- 31: the magic wand is the event guide (`event_page_section:375`) and "filter by answers" in Host; the guide keeps it.
- 163: the "CTH-…" code on a guest's ticket is the same for every guest (`event_success_companion_shared.dart:46`). Show no code where there is no signed one.
- 40: dashboard 8 pictures, event page 6.

CHATS AND MESSAGES
- 115: `event_chat_controller.dart:418` (a reaction), `messaging_screen.dart:268`. 109: `compose_screen.dart:295`.
- 80: `event_chat_screen` opens the date picker by hand. 60: `chat_share_card`. 12, after the kit piece: `suvbot_dock:98`.
- 118: messages keep a fixed 20 in a wide pane.

LOOK (Explore, profile, maps)
- 109: `explore_screen.dart:513`, `explore_map_screen.dart:465`, `profile_screen.dart:149`, `organizer_screen.dart:46`.
- 19: `bodyLead`, `CatchPolaroid` 12/600. 44: the two chips in `explore_body`. 129: a venue's name on a map pin is one line of 160, then "…". 40: Explore, 7 pictures.

ROWS (planner)
- 74 in the kit, as decided. 25: one table still floats, `program_guests_desktop_body:103`. 42: two small gray headings, `program_share_body:55`, `program_lodging_body:464`.
- 115: `program_function_body.dart:111`. 111: `program_create_body.dart:114-172` fades the whole form, `program_import_screen.dart:311`.
- 80: a time zone is `TimeZoneField` (`packages/platform/lib/forms`): `program_create_body:167`, `program_details_body:198`. 89: `program_details_body:279`. 81: `program_details_body`.
- 84: `program_body:303` and `:307`. 31: the flag in `program_inbox_body:341` and `program_assistant_body:377`. 60: `program_reconcile_body`. 65: `group_thread_row:41`.

FORMS: my message of 11:30, and 12 after the kit piece (`form_section_sheet:155`, `form_question_sheet:294`), 31 (`form_settings_screen:253` play, `responses_filter_sheet:143` magic wand), 62 (`form_preview_body`), 63 (`form_preview_body:276`), 171 (`form_automations_body.dart:160` "3h").

MONEY (organizer payments, memberships, sales)
- 115: `payment_details_section.dart:296` (six places; its saver can queue already), `memberships_screen.dart:54`, `payments_body.dart:66`.
- 164: `setup_payments_body.dart:128` tells everybody "5%… ₹10,000", Nepal too; `sales_screen.dart:104`, the chart shows one currency without saying so. 89: trial days in `host_membership_plan_screen.dart:499`.
- For the server round: two currencies of one event are added together (`eventSetupViewStore.ts:50` and the report's SQL); partial refunds count for website payments but not for payments in the app; `billSources.ts:22` leaves out only Nepal's currency; the report blanks the amount but not the number of payments (`hostAnalytics.ts:687`).

WORDS
- 168: `copy/structured_domain_copy_en.json:1353-1477`, 32 sentences of advice in the event report ("Low assignment coverage means attendees…"), and "pod" in the group setup. 160: the same file, `:185`, `:186`, `:585`.
- 169: about 11 headings that say something else than what stands under them. 170: about 12 doubled words. 115: `page_edit_body.dart:83`. 102 and 105: `page_proof_sheet.dart:111`.

PEOPLE: its own list, and 115 in `automations_screen.dart:128`, 111 in `person_menu.dart:48`.

FIELDS
- 61 and `event_defaults_body:242` (time zone) as decided. 94: "Optional" stands beside its label whenever both fit, also at large text (`catch_field_label_text.dart:56`). 91: the web's letter count starts only near the limit, as in the apps. 128: a ticked box and a switch that is on. 123: about 100 options nobody passes, most gone with the old piece.

BUTTONS: 12 and 62 as decided. 19: `CatchNavigationButton` is 12/600. 79: `CatchButton.text`.

CHECKS: 125, about 15 raw Material controls that the table doesn't name (`RefreshIndicator`, `ExpansionTile`, `CupertinoPicker`, `SnackBar`). 127: a new count of cut words at large text. 48: 15 pictures at 1024 fail, 9 of them because Firebase isn't set up in them. 101: a rule that refuses "This didn't load" without a name. 103: nothing.

WEBSITE AND ADMIN
- 112: `EventScreenPage.tsx:49` shows an event that is gone as empty. 156: on the live page the first hello, the rounds and the scores stand under the card (`EventRuntimePage.tsx:655-730`). 147 and 174: `eventRuntime.ts:69-76`, `EventRuntimePage.tsx:726`; "Tonight" in 12 places.
- 100: an empty page has the gray circle, and a failed page uses the failed piece (about 50, most in Admin). 102: a page waits in the shape of what comes. 103: `CatchRail.module.css` says it bleeds and doesn't. 107: numbers in tiles stand level. 111: 24 website and 32 Admin files fade fields while they save. 128: chip, tabs, switch.
- 93: six labels over a control (`WalkthroughSlotGrid.tsx:30, 41`, `NoShowCalculator.tsx:89, 96`, `OrganizerReviewsSection.tsx:61`, `HouseholdRsvpPage.tsx:92`). 89: days and minutes typed as numbers (`EventPlanEditors.tsx:58, 131-135`, three Admin screens). 163: `ClaimPageSections.tsx:181`, `salesDemoContinuation.ts:44`.
- 164 in Admin: `OrganizerBillsWorkspace.tsx:89` calls payments "tickets", `:103` says "in billAmount" aloud, `FinanceScreen.tsx:226` rounds a small month to 0. 165: raw dates in three Admin screens. 168: `eventRehearsal.ts` and about 90 Admin sentences. 171: about 30 raw values. 172: `listingRequest.ts:123`, `playbook-supper-club.json:133`, `marketingConsent.ts:14`.
- 32: 397 of 1,037 generated token names are read by no web file. Generated names don't count; leave them.
