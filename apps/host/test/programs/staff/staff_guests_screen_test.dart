import 'dart:async';

import 'package:catch_host_app/programs/program_workspace_controller.dart';
import 'package:catch_host_app/programs/staff/staff_guests_screen.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;

// The desk screen evaluates duties against wall-clock time; fixtures must
// expire in the real future rather than a fixed epoch.
final _now = DateTime.now();
final _later = DateTime.now().add(const Duration(days: 2));

Map<String, Object?> _access({
  required String role,
  List<Map<String, Object?>> duties = const [],
}) => {
  'programId': 'p-1',
  'organizerId': 'o-1',
  'title': 'Mehta wedding',
  'kind': 'wedding',
  'status': 'active',
  'timezone': 'Asia/Kolkata',
  'actorRole': role,
  'duties': duties,
  'grantExpiresAtMillis': role == 'staff'
      ? _later.millisecondsSinceEpoch
      : null,
  'capabilities': <String>[],
  'pickupPoints': <Map<String, Object?>>[],
  'hotels': <Map<String, Object?>>[],
  'functions': [
    {
      'functionId': 'fn-1',
      'name': 'Sangeet',
      'venueName': 'Ballroom',
      'startsAtMillis': _later.millisecondsSinceEpoch,
      'endsAtMillis': _later
          .add(const Duration(hours: 3))
          .millisecondsSinceEpoch,
      'checkInEnabled': true,
      'status': 'scheduled',
      'expectedCount': 12,
      'checkedInCount': 0,
    },
  ],
  'vehicleClasses': <Map<String, Object?>>[],
};

Map<String, Object?> _duty(String duty) => {
  'duty': duty,
  'pickupPointIds': <String>[],
  'hotelIds': <String>[],
  'functionIds': <String>[],
  'expiresAtMillis': _later.millisecondsSinceEpoch,
};

final _guestPage = ProgramGuestListPage(
  programId: 'p-1',
  guests: [
    ProgramGuestRow.fromMap({
      'guestId': 'g-1',
      'displayName': 'Rohan Sharma',
      'householdId': null,
      'groupIds': <String>[],
      'invitationStatus': 'invited',
      'rsvpStatus': 'pending',
      'revision': 1,
    }),
  ],
  households: const [],
  functionGuests: const [],
  groups: const [],
);

List<Override> _deskOverrides(
  Map<String, Object?> access, [
  ProgramGuestListPage? guests,
]) => [
  programWorkEntryProvider('p-1', null).overrideWith(
    (ref) async => (
      value: ProgramWorkAccess.fromCallableData(access),
      snapshotAt: null,
      snapshotExpiresAt: null,
    ),
  ),
  programGuestListProvider(
    'p-1',
  ).overrideWithValue(AsyncData(guests ?? _guestPage)),
  programGuestGroupListProvider('p-1').overrideWithValue(const AsyncData([])),
  programHouseholdListProvider('p-1').overrideWithValue(const AsyncData([])),
];

/// A server that holds each link until the test answers it.
class _Workspace extends ProgramWorkspaceController {
  _Workspace(this.asked);

  final Map<String, Completer<void>> asked;

  @override
  Future<({String token, DateTime expiresAt})> issueHouseholdRsvpLink({
    required String programId,
    required String householdId,
  }) async {
    await (asked[householdId] = Completer<void>()).future;
    return (token: 'synthetic', expiresAt: _later);
  }
}

void main() {
  testWidgets(
    'the staff guest list hides coordinator mutations but keeps RSVP edits',
    (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const StaffGuestsScreen(programId: 'p-1'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: _deskOverrides(
            _access(role: 'staff', duties: [_duty('guestRelations')]),
          ),
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await pumpFeatureUi(tester);
      await tester.runAsync(flushTestEventQueue);
      await pumpFeatureUi(tester);
      expect(find.text('Rohan Sharma'), findsOneWidget);
      // Changing answers is the sanctioned staff write path.
      await tester.tap(
        find.byKey(const ValueKey<String>('staff-guests-guest-g-1')),
      );
      await pumpFeatureUi(tester);
      expect(
        find.byKey(const ValueKey<String>('host-programme-answers-sheet')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('host-programme-answer-fn-1-coming')),
        findsOneWidget,
      );
      Navigator.of(
        tester.element(
          find.byKey(const ValueKey('host-programme-answers-sheet')),
        ),
      ).pop();
      await pumpFeatureUi(tester);
      // Coordinator-only roster mutations stay hidden.
      expect(find.text('Add guests'), findsNothing);
      expect(find.text('New group'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'program coordinators retain roster mutations on the guest list',
    (tester) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const StaffGuestsScreen(programId: 'p-1'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: _deskOverrides(
            _access(role: 'staff', duties: [_duty('programCoordinator')]),
          ),
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await pumpFeatureUi(tester);
      await tester.runAsync(flushTestEventQueue);
      await pumpFeatureUi(tester);
      expect(find.text('Rohan Sharma'), findsOneWidget);
      expect(find.text('Add guests'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('two households are each sent their link, and what failed stays '
      'with its household', (tester) async {
    final asked = <String, Completer<void>>{};
    final shared = <String?>[];
    final guests = ProgramGuestListPage(
      programId: 'p-1',
      guests: [
        for (final family in ['rao', 'sen'])
          ProgramGuestRow.fromMap({
            'guestId': 'g-$family',
            'displayName': 'Guest $family',
            'householdId': family,
            'groupIds': <String>[],
            'invitationStatus': 'invited',
            'rsvpStatus': 'pending',
            'revision': 1,
          }),
      ],
      households: [
        for (final family in ['rao', 'sen'])
          ProgramHouseholdRow(
            householdId: family,
            label: 'Family $family',
            memberGuestIds: ['g-$family'],
            revision: 1,
          ),
      ],
      functionGuests: const [],
      groups: const [],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ..._deskOverrides(
            _access(role: 'staff', duties: [_duty('guestRelations')]),
            guests,
          ),
          programWorkspaceControllerProvider.overrideWith(
            () => _Workspace(asked),
          ),
          externalShareControllerProvider.overrideWithValue(
            ExternalShareController((params) async {
              shared.add(params.subject);
            }),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const StaffGuestsScreen(programId: 'p-1'),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.runAsync(flushTestEventQueue);
    await pumpFeatureUi(tester);
    Finder link(String family) => find.descendant(
      of: find.byKey(ValueKey<String>('staff-guests-household-$family')),
      matching: find.text('Share RSVP link'),
    );
    await tester.tap(link('rao'));
    await tester.pump();
    await tester.ensureVisible(link('sen'));
    await tester.tap(link('sen'));
    await tester.pump();
    expect(asked.keys, ['rao'], reason: 'the next one waits its turn');
    asked['rao']!.completeError(StateError('offline'));
    await pumpFeatureUi(tester);
    asked['sen']!.complete();
    await pumpFeatureUi(tester);
    expect(shared, hasLength(1));
    expect(
      find.descendant(
        of: find.byKey(const ValueKey<String>('staff-guests-household-rao')),
        matching: find.byType(CatchNotice),
      ),
      findsOneWidget,
    );
  });

  for (final scenario in <String, Map<String, Object?>>{
    'airport-only staff': _access(
      role: 'staff',
      duties: [_duty('airportGreeter')],
    ),
    'hotel-only staff': _access(role: 'staff', duties: [_duty('hotelDesk')]),
    'staff with no duty': _access(role: 'staff'),
    'expired guest relations duty': _access(
      role: 'staff',
      duties: [
        {
          ..._duty('guestRelations'),
          'expiresAtMillis': _now
              .subtract(const Duration(days: 1))
              .millisecondsSinceEpoch,
        },
      ],
    ),
    'expired staff grant': {
      ..._access(role: 'staff', duties: [_duty('guestRelations')]),
      'grantExpiresAtMillis': _now
          .subtract(const Duration(days: 1))
          .millisecondsSinceEpoch,
    },
    'manager': _access(role: 'manager'),
  }.entries) {
    testWidgets('${scenario.key} gets the correct guest list access', (
      tester,
    ) async {
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const StaffGuestsScreen(programId: 'p-1'),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          retry: (_, _) => null,
          overrides: _deskOverrides(scenario.value),
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
          ),
        ),
      );
      await pumpFeatureUi(tester);
      await tester.runAsync(flushTestEventQueue);
      await pumpFeatureUi(tester);
      if (scenario.key == 'manager') {
        expect(find.text('Rohan Sharma'), findsOneWidget);
        expect(find.text('Add guests'), findsOneWidget);
        expect(find.text('You don’t have the guest desk job'), findsNothing);
      } else {
        expect(find.text('Rohan Sharma'), findsNothing);
        expect(find.text('Add guests'), findsNothing);
        expect(find.text('You don’t have the guest desk job'), findsOneWidget);
        expect(
          find.text(
            'Ask the organizer to give you the guest desk or coordinator job.',
          ),
          findsOneWidget,
        );
        expect(find.text('No duties assigned'), findsNothing);
        expect(
          find.text(
            'Ask the organizer to grant you an airport, hotel or dispatch duty for this program.',
          ),
          findsNothing,
        );
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
