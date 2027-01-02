WHAT IS LEFT OF THE 174 POINTS on 2 January, 17:00 UTC, after everything that was handed over until then. The number in front is the point's place in issue 3484. Your message says which job is yours; this is the list behind it. Look at a line before you change it: some were found by reading only.

FOR EVERYBODY
- Order: a lost second tap (115) before everything else, then a failure that is missing or in the wrong place, then looks.
- Hand over in parts, by 21:00 UTC tonight for the fifth set.

CREATE
- One controller instead of eighteen in `live/assistance` and `live/rehearsal` (see your message).
- 80: three places still open the date and time picker by hand: `organizer_moment_edit_screen.dart:685`, `event_assistance_late_join_form.dart:88`, `event_assistance_runtime_limits_section.dart:178`. They are a `CatchDateField` with a `CatchTimeField`, each with its own failure. If all three need both, the two fields are one piece.
- 39: `door_scan_body.dart:68` still uses `CatchSheet.contained`.

START AND LIVE: 40, the type scale (taken, see your message).

PAGES
- A renewal's payment page that can't be opened again says nothing. Message on an organizer's page, pressed before the profile has loaded, can send a finished guest to the setup. Two WhatsApp stops that both fail show only the last.
- 51: the picture `public_profile_block_confirmation`. 39: `event_map_card.dart:68` keeps its sheet.

CHATS: 103, a message is held instead of a "…" beside each (waits for the owner).

LOOK: 44, two chips in `explore_body`. 129: a venue's name on a map pin is one line of 160, then "…".

PLANNER: 25, one table still floats, `program_guests_desktop_body:103`. Three whole-page empty states with their own buttons. The gap at the heading of the car company's bill. Picking a room while a move is on its way.

WORDS: 101, "This didn’t load" in `coreAppErrorMessagePageNotLoaded` names nothing; find the pages that still show it. 169 and 170: see the slow read in your message.

CHECKS: the 8 dropped taps, the 6 failures that leave, 125 (raw Material controls that the table doesn't name: `RefreshIndicator`, `ExpansionTile`, `CupertinoPicker`, `SnackBar`), 48 (pictures at 1,024 that fail because Firebase isn't set up in them).

KIT: `CatchAccordionController`, one reader left or none. Two places in the kit read `DateTime.now()` for the year. A time breaks between "10:58" and "AM" in a big title. A heading's action of two lines at double text is centered. A typed reply is cut in the one-line message field.

WEBSITE AND ADMIN
- 112: `EventScreenPage.tsx:49` shows an event that is gone as empty. 156: on the live page the first hello, the rounds and the scores stand under the card (`EventRuntimePage.tsx:655-730`). 147 and 174: `eventRuntime.ts:69-76`, `EventRuntimePage.tsx:726`; "Tonight" in 12 places.
- 100: an empty page has the gray circle, and a failed page uses the failed piece (about 50, most in Admin). 102: a page waits in the shape of what comes. 103: `CatchRail.module.css` says it bleeds and doesn't. 107: numbers in tiles stand level. 111: 24 website and 32 Admin files fade fields while they save. 128: chip, tabs, switch.
- 93: six labels over a control (`WalkthroughSlotGrid.tsx:30, 41`, `NoShowCalculator.tsx:89, 96`, `OrganizerReviewsSection.tsx:61`, `HouseholdRsvpPage.tsx:92`). 89: days and minutes typed as numbers (`EventPlanEditors.tsx:58, 131-135`, three Admin screens). 163: `ClaimPageSections.tsx:181`, `salesDemoContinuation.ts:44`.
- 164 in Admin: `OrganizerBillsWorkspace.tsx:89` calls payments "tickets", `:103` says "in billAmount" aloud, `FinanceScreen.tsx:226` rounds a small month to 0. 165: raw dates in three Admin screens. 168: `eventRehearsal.ts` and about 90 Admin sentences. 171: about 30 raw values. 172: `listingRequest.ts:123`, `playbook-supper-club.json:133`, `marketingConsent.ts:14`.
- 32: 397 of 1,037 generated token names are read by no web file. Generated names don't count; leave them.
