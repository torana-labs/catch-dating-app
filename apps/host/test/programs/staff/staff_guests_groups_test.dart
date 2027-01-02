import 'package:catch_host_app/programs/staff/staff_guests_screen.dart';
import 'package:catch_l10n/generated/app_localizations.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Repository extends Fake implements ProgramSetupRepository {
  final saved =
      <({String? groupId, int? revision, String? hotelId, bool clear})>[];

  /// The server's group inventory; a save adds the group with no members.
  final groups = <ProgramGuestGroupRow>[];

  @override
  Future<List<ProgramGuestGroupRow>> listGuestGroups(String programId) async =>
      List.of(groups);

  @override
  Future<List<ProgramHouseholdRow>> listHouseholds(String programId) async =>
      const [];

  final guests =
      <
        ({
          String name,
          String? household,
          List<String>? groups,
          String? phone,
          String? backup,
          String? email,
        })
      >[];

  @override
  Future<ProgramMutationResult> updateGuest({
    required String programId,
    required ProgramGuestRow guest,
    required String displayName,
    required String? phoneE164,
    required String? backupPhoneE164,
    required String? email,
    required String? householdId,
    required List<String> groupIds,
  }) async {
    guests.add((
      name: displayName,
      household: householdId,
      groups: groupIds,
      phone: phoneE164,
      backup: backupPhoneE164,
      email: email,
    ));
    return ProgramMutationResult(
      entityId: guest.guestId,
      revision: 2,
      alreadyApplied: false,
    );
  }

  @override
  Future<ProgramMutationResult> upsertGuestGroup({
    required String programId,
    required String label,
    required String dimension,
    String? groupId,
    int? expectedRevision,
    int? sortOrder,
    String? hotelId,
    bool clearHotel = false,
  }) async {
    saved.add((
      groupId: groupId,
      revision: expectedRevision,
      hotelId: hotelId,
      clear: clearHotel,
    ));
    if (groupId == null) {
      groups.add(
        ProgramGuestGroupRow(
          groupId: 'new-group',
          label: label,
          dimension: dimension,
          memberCount: 0,
          revision: 1,
          hotelId: hotelId,
        ),
      );
    }
    return ProgramMutationResult(
      entityId: groupId ?? 'new-group',
      revision: (expectedRevision ?? 0) + 1,
      alreadyApplied: false,
    );
  }
}

const _household = ProgramHouseholdRow(
  householdId: 'h-1',
  label: 'The Mehra family',
  memberGuestIds: <String>[],
  revision: 1,
);

ProgramWorkAccess _manager() => ProgramWorkAccess.fromCallableData({
  'programId': 'program',
  'organizerId': 'o-1',
  'title': 'Synthetic wedding',
  'kind': 'wedding',
  'status': 'active',
  'timezone': 'Asia/Kolkata',
  'actorRole': 'manager',
  'duties': <Map<String, Object?>>[],
  'grantExpiresAtMillis': null,
  'capabilities': <String>[],
  'pickupPoints': <Map<String, Object?>>[],
  'hotels': [
    {'hotelId': 'hotel-1', 'name': 'Lakeview'},
  ],
  'functions': <Map<String, Object?>>[],
  'vehicleClasses': <Map<String, Object?>>[],
});

Widget _app(
  _Repository repository, {
  List<ProgramGuestGroupRow> groups = const [],
  List<ProgramGuestRow> guests = const [],
}) => ProviderScope(
  retry: (_, _) => null,
  overrides: [
    // Root test fixtures replace dependencies without creating app scopes.
    // ignore: riverpod_lint/scoped_providers_should_specify_dependencies
    programSetupRepositoryProvider.overrideWithValue(repository),
    // ignore: riverpod_lint/scoped_providers_should_specify_dependencies
    programWorkEntryProvider('program', null).overrideWith(
      (ref) async =>
          (value: _manager(), snapshotAt: null, snapshotExpiresAt: null),
    ),
    // ignore: riverpod_lint/scoped_providers_should_specify_dependencies
    programGuestListProvider('program').overrideWith(
      (ref) async => ProgramGuestListPage(
        programId: 'program',
        guests: guests,
        households: const [_household],
        functionGuests: const [],
        groups: groups,
      ),
    ),
    // ignore: riverpod_lint/scoped_providers_should_specify_dependencies
    programHouseholdListProvider(
      'program',
    ).overrideWith((ref) async => const [_household]),
  ],
  child: MaterialApp(
    theme: AppTheme.light,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const StaffGuestsScreen(programId: 'program'),
  ),
);

Future<void> _enter(WidgetTester tester, String key, String text) async {
  final field = find.descendant(
    of: find.byKey(ValueKey<String>(key)),
    matching: find.byType(TextField),
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('a new group takes a hotel from the programme', (tester) async {
    final repository = _Repository();
    await tester.pumpWidget(_app(repository));
    await pumpFeatureUi(tester);
    await tester.ensureVisible(find.text('New group'));
    await tester.tap(find.text('New group'));
    await pumpFeatureUi(tester);
    await _enter(tester, 'host-programme-group-label', 'Bride side');
    await pumpFeatureUi(tester);
    await _tap(tester, 'host-programme-group-dimension');
    await tester.tap(find.byKey(const ValueKey<Object?>('side')));
    await pumpFeatureUi(tester);
    await _tap(tester, 'host-programme-group-hotel');
    await tester.tap(find.byKey(const ValueKey<Object?>('hotel-1')));
    await pumpFeatureUi(tester);
    await _tap(tester, 'host-programme-group-save');
    expect(repository.saved.single.hotelId, 'hotel-1');
    expect(repository.groups.single.dimension, 'side');
    expect(repository.saved.single.clear, isFalse);
    expect(repository.saved.single.groupId, isNull);
    // The new group has no members, so no guest page names it; the full
    // group list read again after the save shows it at once.
    expect(find.text('Bride side'), findsOneWidget);
    expect(find.textContaining('Staying at Lakeview'), findsOneWidget);
  });

  testWidgets('editing a group clears its hotel with revision fence', (
    tester,
  ) async {
    const group = ProgramGuestGroupRow(
      groupId: 'group-1',
      label: 'Bride side',
      dimension: 'side',
      memberCount: 4,
      revision: 7,
      hotelId: 'hotel-1',
    );
    final repository = _Repository()..groups.add(group);
    await tester.pumpWidget(_app(repository, groups: const [group]));
    await pumpFeatureUi(tester);
    expect(find.textContaining('Staying at Lakeview'), findsOneWidget);
    await _tap(tester, 'host-programme-group-group-1');
    await tester.tap(find.byTooltip('Clear Hotel for this group'));
    await pumpFeatureUi(tester);
    await _tap(tester, 'host-programme-group-save');
    expect(repository.saved.single.groupId, 'group-1');
    expect(repository.saved.single.revision, 7);
    expect(repository.saved.single.hotelId, isNull);
    expect(repository.saved.single.clear, isTrue);
  });

  testWidgets('a guest needs only a name, and can leave their household', (
    tester,
  ) async {
    final repository = _Repository();
    await tester.pumpWidget(
      _app(
        repository,
        guests: const [
          ProgramGuestRow(
            guestId: 'g-1',
            displayName: 'Asha Mehra',
            householdId: 'h-1',
            phoneE164: '+919876500001',
            groupIds: [],
            invitationStatus: 'notInvited',
            rsvpStatus: 'pending',
            revision: 4,
          ),
        ],
      ),
    );
    await pumpFeatureUi(tester);
    // The program has no functions to answer, so the details open at once.
    await tester.ensureVisible(find.text('Asha Mehra'));
    await tester.tap(find.text('Asha Mehra'));
    await pumpFeatureUi(tester);
    final save = find.byKey(const ValueKey('host-programme-guest-save'));
    VoidCallback? onSave() => tester.widget<CatchButton>(save).onPressed;
    // Saving with nothing changed closes the sheet and writes nothing.
    await _tap(tester, 'host-programme-guest-save');
    expect(save, findsNothing);
    expect(repository.guests, isEmpty);
    await tester.tap(find.text('Asha Mehra'));
    await pumpFeatureUi(tester);
    await _enter(tester, 'host-programme-guest-name', '');
    await pumpFeatureUi(tester);
    expect(onSave(), isNull);
    await _enter(tester, 'host-programme-guest-name', '  Asha Mehra  ');
    // Half a number cannot be saved.
    await _enter(tester, 'host-programme-guest-phone', '98765');
    await pumpFeatureUi(tester);
    expect(onSave(), isNull);
    await _enter(tester, 'host-programme-guest-phone', '');
    await pumpFeatureUi(tester);
    final words = AppLocalizationsEn();
    final leave = find.byTooltip(
      words.coreCatchFieldTooltipClearValue1(
        value1: words.programsGuestsHouseholdLabel,
      ),
    );
    await tester.ensureVisible(leave);
    await tester.tap(leave);
    await pumpFeatureUi(tester);
    expect(find.text(words.programsGuestsNoHousehold), findsOneWidget);
    await _tap(tester, 'host-programme-guest-save');
    expect(repository.guests.single.name, 'Asha Mehra');
    expect(repository.guests.single.household, isNull);
    expect(repository.guests.single.phone, isNull);
    expect(repository.guests.single.email, isNull);
  });

  testWidgets('a guest can have a backup number, never the first one again', (
    tester,
  ) async {
    final repository = _Repository();
    await tester.pumpWidget(
      _app(
        repository,
        guests: const [
          ProgramGuestRow(
            guestId: 'g-1',
            displayName: 'Asha Mehra',
            phoneE164: '+919876500001',
            groupIds: [],
            invitationStatus: 'notInvited',
            rsvpStatus: 'pending',
            revision: 4,
          ),
        ],
      ),
    );
    await pumpFeatureUi(tester);
    for (final typed in ['9876500002', '9876500001']) {
      await tester.ensureVisible(find.text('Asha Mehra'));
      await tester.tap(find.text('Asha Mehra'));
      await pumpFeatureUi(tester);
      const backup = 'host-programme-guest-backup-phone';
      await _enter(tester, backup, '98765');
      await pumpFeatureUi(tester);
      final save = find.byKey(const ValueKey('host-programme-guest-save'));
      expect(tester.widget<CatchButton>(save).onPressed, isNull);
      await _enter(tester, backup, typed);
      await pumpFeatureUi(tester);
      await _tap(tester, 'host-programme-guest-save');
    }
    // The second time nothing was left to change, so nothing was saved.
    expect(repository.guests.single.backup, '+919876500002');
    expect(repository.guests.single.phone, '+919876500001');
  });
}
