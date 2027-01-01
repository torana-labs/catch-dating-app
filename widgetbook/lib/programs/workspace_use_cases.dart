import 'package:catch_host_app/programs/planner/parts/program_guest_groups_section.dart';
import 'package:catch_host_app/programs/planner/program_guests_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_group_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_guest_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_household_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_phone_field.dart';
import 'package:catch_host_app/programs/planner/widgets/program_saved_replies_sheet.dart';
import 'package:catch_host_app/programs/planner/widgets/program_saved_reply_sheet.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/page_preview.dart';
import '../utility/fixtures.dart';

const _organizerId = 'org_kapoor';
const _programId = 'program_kapoor_shah';
const _functionId = 'fn_sangeet';

final _now = DateTime(2026, 2, 14, 14, 30);

final _program = OrganizerProgramSettings(
  organizerId: _organizerId,
  programId: _programId,
  kind: ProgramKind.wedding,
  title: 'Kapoor–Shah Wedding',
  timezone: 'Asia/Kolkata',
  status: ProgramStatus.active,
  startsAt: _now,
  endsAt: _now.add(const Duration(days: 3)),
  capabilities: const ['arrivalsTransport'],
  revision: 3,
);

final _functions = [
  OrganizerFunctionDetail(
    functionId: _functionId,
    name: 'Sangeet',
    startsAt: _now.add(const Duration(hours: 3)),
    endsAt: _now.add(const Duration(hours: 6)),
    venueName: 'The Lakeshore Ballroom',
    status: ProgramFunctionStatus.scheduled,
    invitationMode: 'selectedGuests',
    checkInEnabled: true,
    expectedCount: 12,
    checkedInCount: 4,
    dressCode: 'Festive',
    revision: 2,
  ),
  OrganizerFunctionDetail(
    functionId: 'fn_ceremony',
    name: 'Ceremony',
    startsAt: _now.add(const Duration(days: 1, hours: 2)),
    endsAt: _now.add(const Duration(days: 1, hours: 5)),
    venueName: 'Lakeside Pavilion',
    status: ProgramFunctionStatus.scheduled,
    invitationMode: 'allGuests',
    checkInEnabled: false,
    revision: 1,
  ),
];

final _stations = [
  const ProgramStation(
    pickupPointId: 'pp_del_t3',
    label: 'Delhi IGI Terminal 3',
    kind: 'airport',
    iataCode: 'DEL',
    terminal: 'T3',
    meetingZone: 'Pillar 12 arrivals forecourt',
    instructions: 'Greeter holds a "Kapoor–Shah" placard.',
    active: true,
    revision: 4,
  ),
  const ProgramStation(
    pickupPointId: 'pp_ndls',
    label: 'New Delhi Railway Exit 4',
    kind: 'railway',
    active: false,
    revision: 1,
  ),
];

final _hotels = [
  const ProgramHotel(
    hotelId: 'hotel_harbourview',
    name: 'Harbourview Palace',
    address: '2 Sardar Patel Marg, Chanakyapuri',
    receptionContact: '+91 11 2611 0202',
    active: true,
    revision: 6,
  ),
];

final _detail = OrganizerProgramDetail(
  program: _program,
  functions: _functions,
  pickupPoints: _stations,
  hotels: _hotels,
  counts: const {
    'guests': 4,
    'households': 2,
    'inboundLegs': 3,
    'activeStaff': 2,
  },
);

ProgramGuestRow _guest(
  String id,
  String name, {
  String? householdId,
  List<String> groupIds = const [],
}) => ProgramGuestRow(
  guestId: id,
  displayName: name,
  householdId: householdId,
  groupIds: groupIds,
  invitationStatus: 'invited',
  rsvpStatus: 'attending',
  revision: 1,
);

final _guestPage = ProgramGuestListPage(
  programId: _programId,
  guests: [
    _guest(
      'g_rohan',
      'Rohan Sharma',
      householdId: 'hh_sharma',
      groupIds: const ['grp_groom'],
    ),
    _guest('g_nisha', 'Nisha Rao', householdId: 'hh_rao'),
    _guest('g_priya', 'Priya Kapoor'),
  ],
  households: const [
    ProgramHouseholdRow(
      householdId: 'hh_sharma',
      label: 'Sharma household',
      memberGuestIds: ['g_rohan'],
      revision: 1,
    ),
    ProgramHouseholdRow(
      householdId: 'hh_rao',
      label: 'Rao household',
      memberGuestIds: ['g_nisha'],
      revision: 1,
    ),
  ],
  functionGuests: const [
    ProgramFunctionGuestRow(
      guestId: 'g_rohan',
      functionId: _functionId,
      invited: true,
      rsvpStatus: 'attending',
      attendanceStatus: 'expected',
      partySize: 3,
    ),
    ProgramFunctionGuestRow(
      guestId: 'g_nisha',
      functionId: _functionId,
      invited: true,
      rsvpStatus: 'maybe',
      attendanceStatus: 'expected',
    ),
    ProgramFunctionGuestRow(
      guestId: 'g_priya',
      functionId: 'fn_ceremony',
      invited: true,
      rsvpStatus: 'pending',
      attendanceStatus: 'expected',
    ),
  ],
  groups: const [
    ProgramGuestGroupRow(
      groupId: 'grp_groom',
      label: "Groom's side",
      dimension: 'side',
      memberCount: 1,
      revision: 1,
    ),
    ProgramGuestGroupRow(
      groupId: 'grp_college',
      label: 'College friends',
      dimension: 'relation',
      memberCount: 0,
      revision: 1,
    ),
  ],
);

class _DialogFrame extends StatelessWidget {
  const _DialogFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);
    return ColoredBox(
      color: t.ink.withValues(alpha: CatchOpacity.confirmDialogScrim),
      child: SizedBox(
        height: widgetbookUtilityDialogFrameHeight,
        child: Center(child: child),
      ),
    );
  }
}

@widgetbook.UseCase(
  name: 'Edit a guest',
  type: HostProgramGuestSheet,
  path: '[P1 product surfaces]/Program guests',
)
Widget hostProgramGuestSheetStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'HostProgramGuestSheet',
    contractId: 'component.host.programme.guests',
    children: [
      WidgetbookPageStateCard(
        label: 'households and groups',
        child: _DialogFrame(
          child: HostProgramGuestSheet(
            guest: _guestPage.guests.first,
            households: _guestPage.households,
            groups: _guestPage.groups,
            onSave: (_) async => null,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'New and existing household',
  type: HostProgramHouseholdSheet,
  path: '[P1 product surfaces]/Program guests',
)
Widget hostProgramHouseholdSheetStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'HostProgramHouseholdSheet',
    contractId: 'component.host.programme.guests',
    children: [
      WidgetbookPageStateCard(
        label: 'new household',
        child: _DialogFrame(
          child: HostProgramHouseholdSheet(
            guests: _guestPage.guests,
            households: _guestPage.households,
            onSave: (_) async => null,
          ),
        ),
      ),
      if (_guestPage.households.isNotEmpty)
        WidgetbookPageStateCard(
          label: 'existing household',
          child: _DialogFrame(
            child: HostProgramHouseholdSheet(
              guests: _guestPage.guests,
              households: _guestPage.households,
              household: _guestPage.households.first,
              onSave: (_) async => null,
            ),
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Phone with its country code',
  type: ProgramPhoneField,
  path: '[P1 product surfaces]/Program guests',
)
Widget programPhoneFieldStates(BuildContext context) =>
    WidgetbookPageCatalogFrame(
      title: 'ProgramPhoneField',
      contractId: 'component.host.programme.guests',
      children: [
        WidgetbookPageStateCard(
          label: 'India first',
          child: _DialogFrame(
            child: ProgramPhoneField(title: 'Phone', onChanged: (_) {}),
          ),
        ),
      ],
    );

const _savedReply = ProgramCannedReply(
  cannedReplyId: 'parking',
  label: 'Parking',
  variants: [
    ProgramCannedReplyVariant(
      language: ProgramAssistantLanguage.en,
      text: 'Park at the north gate. A buggy brings you to the lawn.',
    ),
  ],
  sortOrder: 0,
  archived: false,
  revision: 1,
);

@widgetbook.UseCase(
  name: 'Saved, none yet and not loaded',
  type: HostProgramSavedRepliesSheet,
  path: '[P1 product surfaces]/Program guests',
)
Widget hostProgramSavedRepliesSheetStates(BuildContext context) =>
    WidgetbookPageCatalogFrame(
      title: 'HostProgramSavedRepliesSheet',
      contractId: 'component.host.programme.guests',
      children: [
        for (final (label, replies, error) in [
          ('one saved', const [_savedReply], null),
          ('none yet', const <ProgramCannedReply>[], null),
          ('not loaded', null, StateError('offline')),
        ])
          WidgetbookPageStateCard(
            label: label,
            child: _DialogFrame(
              child: HostProgramSavedRepliesSheet(
                replies: replies,
                error: error,
                onOpen: (_) {},
                onNew: (_) {},
                onRetry: () {},
              ),
            ),
          ),
      ],
    );

@widgetbook.UseCase(
  name: 'New and existing saved reply',
  type: HostProgramSavedReplySheet,
  path: '[P1 product surfaces]/Program guests',
)
Widget hostProgramSavedReplySheetStates(BuildContext context) {
  Future<void> save({
    required String label,
    required List<ProgramCannedReplyVariant> variants,
    required bool archived,
    required int attempt,
  }) async {}
  return WidgetbookPageCatalogFrame(
    title: 'HostProgramSavedReplySheet',
    contractId: 'component.host.programme.guests',
    children: [
      WidgetbookPageStateCard(
        label: 'new',
        child: _DialogFrame(
          child: HostProgramSavedReplySheet(isNew: true, onSave: save),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'existing',
        child: _DialogFrame(
          child: HostProgramSavedReplySheet(
            isNew: false,
            label: _savedReply.label,
            variants: _savedReply.variants,
            onSave: save,
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'New and existing group',
  type: HostProgramGroupSheet,
  path: '[P1 product surfaces]/Program guests',
)
Widget hostProgramGroupSheetStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'HostProgramGroupSheet',
    contractId: 'component.host.programme.guests',
    children: [
      WidgetbookPageStateCard(
        label: 'new group',
        child: _DialogFrame(
          child: HostProgramGroupSheet(
            hotels: _hotels,
            onSave: (_) async => null,
            onDelete: () async => null,
          ),
        ),
      ),
      if (_guestPage.groups.isNotEmpty)
        WidgetbookPageStateCard(
          label: 'existing group',
          child: _DialogFrame(
            child: HostProgramGroupSheet(
              hotels: _hotels,
              group: _guestPage.groups.first,
              onSave: (_) async => null,
              onDelete: () async => null,
            ),
          ),
        ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Groups with hotels',
  type: ProgramGuestGroupsSection,
  path: '[P1 product surfaces]/Program guests',
)
Widget programGuestGroupsSectionStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'ProgramGuestGroupsSection',
    contractId: 'component.host.programme.guests',
    children: [
      WidgetbookPageStateCard(
        label: 'editable',
        child: ProgramGuestGroupsSection(
          groups: _guestPage.groups,
          hotels: _hotels,
          onEditGroup: (_) {},
        ),
      ),
      const WidgetbookPageStateCard(
        label: 'none yet, read-only',
        child: ProgramGuestGroupsSection(groups: [], hotels: []),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'One person',
  type: ProgramPersonRow,
  path: '[P1 product surfaces]/Program guests',
)
Widget programPersonRowStates(BuildContext context) {
  final guest = _guestPage.guests.first;
  return WidgetbookPageCatalogFrame(
    title: 'ProgramPersonRow',
    contractId: 'component.host.programme.guests',
    children: [
      WidgetbookPageStateCard(
        label: 'with a household and replies',
        child: ProgramPersonRow(
          person: HostProgramPerson(
            guest: guest,
            household: 'The Mehra family',
            groups: const ['Aditi’s side'],
            replies: const [
              HostProgramReply.coming,
              HostProgramReply.maybe,
              HostProgramReply.noReply,
            ],
          ),
          functions: const ['Mehendi', 'Sangeet', 'Haldi'],
          onTap: () {},
        ),
      ),
      WidgetbookPageStateCard(
        label: 'only a name, read-only',
        child: ProgramPersonRow(
          person: HostProgramPerson(
            guest: guest,
            groups: const [],
            replies: const [],
          ),
          functions: const [],
          onTap: null,
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Households worth making',
  type: ProgramHouseholdSuggestionsSection,
  path: '[P1 product surfaces]/Program guests',
)
Widget programHouseholdSuggestionsSectionStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'ProgramHouseholdSuggestionsSection',
    contractId: 'component.host.programme.guests',
    children: [
      WidgetbookPageStateCard(
        label: 'a shared last name',
        child: ProgramHouseholdSuggestionsSection(
          suggestions: const HostProgramState(
            status: HostProgramStatus.ready,
            guests: ProgramGuestListPage(
              programId: 'programme',
              households: [],
              functionGuests: [],
              groups: [],
              guests: [
                ProgramGuestRow(
                  guestId: 'neha',
                  displayName: 'Neha Mehra',
                  groupIds: [],
                  invitationStatus: 'notInvited',
                  rsvpStatus: 'pending',
                  revision: 1,
                ),
                ProgramGuestRow(
                  guestId: 'raj',
                  displayName: 'Raj Mehra',
                  groupIds: [],
                  invitationStatus: 'notInvited',
                  rsvpStatus: 'pending',
                  revision: 1,
                ),
              ],
            ),
          ).householdSuggestions,
          onCreate: (_) {},
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Guests with no household',
  type: ProgramNoHouseholdSection,
  path: '[P1 product surfaces]/Program guests',
)
Widget programNoHouseholdSectionStates(BuildContext context) {
  final state = HostProgramState(
    status: HostProgramStatus.ready,
    detail: _detail,
    guests: _guestPage,
  );
  return WidgetbookPageCatalogFrame(
    title: 'ProgramNoHouseholdSection',
    contractId: 'component.host.programme.guests',
    children: [
      WidgetbookPageStateCard(
        label: 'guests on their own',
        child: ProgramNoHouseholdSection(state: state, onOpenGuest: (_) {}),
      ),
    ],
  );
}
