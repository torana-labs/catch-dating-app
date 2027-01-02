import 'dart:async';

import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_removed_person.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/people/people_captures.dart';

/// Two people removed, until one is restored; [failing] fails the read.
class _Contacts extends Fake implements HostContactsRepository {
  bool failing = false;
  final restored = <Map<String, Object?>>[];

  /// Holds a restore until the test lets it go.
  Completer<void>? gate;

  /// Restoring fails.
  bool refusing = false;

  @override
  Future<HostRemovedPeople> removedContacts(String organizerId) async {
    if (failing) throw StateError('offline');
    return HostRemovedPeople(
      truncated: false,
      people: [
        if (!restored.any((person) => person['contactId'] == 'asha'))
          HostRemovedPerson(
            contactId: 'asha',
            displayName: 'Asha Example',
            removedAt: DateTime(2026, 10, 21),
            revision: 7,
          ),
        HostRemovedPerson(
          contactId: 'nameless',
          displayName: null,
          removedAt: DateTime(2026, 10, 20),
          revision: 2,
        ),
      ],
    );
  }

  @override
  Future<void> mutateContact({
    required String organizerId,
    required String contactId,
    required int expectedRevision,
    String? displayNameOverride,
    bool clearDisplayNameOverride = false,
    String? phoneE164,
    bool updatePhoneE164 = false,
    String? email,
    bool updateEmail = false,
    bool? whatsappAdminSuppressed,
    bool? hidden,
    List<String>? manualTags,
  }) async {
    if (gate case final gate?) await gate.future;
    if (refusing) throw StateError('offline');
    restored.add({
      'contactId': contactId,
      'revision': expectedRevision,
      'hidden': hidden,
    });
  }
}

Future<void> _openRemoved(WidgetTester tester, _Contacts contacts) async {
  tester.view.physicalSize = const Size(390, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...hostPeopleCaptureOverrides(),
        hostContactsRepositoryProvider.overrideWithValue(contacts),
      ],
      retry: (_, _) => null,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: catchNoticeOverlayBuilder,
        home: hostPeopleCapture(),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  await tester.tap(find.text('Filter'));
  await pumpFeatureUi(tester);
  await tester.ensureVisible(find.text('Removed people'));
  await tester.tap(find.text('Removed people'));
  await pumpFeatureUi(tester);
}

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('a removed person is restored at the revision they were removed '
      'at, and leaves the list', (tester) async {
    final contacts = _Contacts();
    await _openRemoved(tester, contacts);
    expect(find.text('Asha Example'), findsOneWidget);
    expect(find.text('No name'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('host-removed-person-asha')),
        matching: find.text('Restore'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(contacts.restored, [
      {'contactId': 'asha', 'revision': 7, 'hidden': false},
    ]);
    expect(find.text('Asha Example is back in People'), findsOneWidget);
    expect(find.text('Asha Example'), findsNothing);
    expect(find.text('No name'), findsOneWidget);
    expect(find.byType(HostPeopleScreen), findsOneWidget);
  });

  testWidgets('restoring a person without a name does not call them No name', (
    tester,
  ) async {
    final contacts = _Contacts();
    await _openRemoved(tester, contacts);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('host-removed-person-nameless')),
        matching: find.text('Restore'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(contacts.restored.single['contactId'], 'nameless');
    expect(find.text('This person is back in People'), findsOneWidget);
  });

  testWidgets('two people restored one after the other both come back', (
    tester,
  ) async {
    final contacts = _Contacts()..gate = Completer<void>();
    await _openRemoved(tester, contacts);
    for (final id in ['asha', 'nameless']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey('host-removed-person-$id')),
          matching: find.text('Restore'),
        ),
      );
      await tester.pump();
    }
    contacts.gate!.complete();
    await pumpFeatureUi(tester);
    expect(contacts.restored.map((person) => person['contactId']), [
      'asha',
      'nameless',
    ]);
  });

  testWidgets('a restore that fails says so in the sheet until the next try', (
    tester,
  ) async {
    final contacts = _Contacts()..refusing = true;
    await _openRemoved(tester, contacts);
    final restore = find.descendant(
      of: find.byKey(const ValueKey('host-removed-person-asha')),
      matching: find.text('Restore'),
    );
    await tester.tap(restore);
    await pumpFeatureUi(tester);
    await pumpFeatureUiFor(tester, const Duration(minutes: 1));
    expect(find.byType(CatchNotice), findsOneWidget);
    expect(find.text('Asha Example'), findsOneWidget);

    contacts.refusing = false;
    await tester.tap(restore);
    await pumpFeatureUi(tester);
    expect(find.text('Asha Example'), findsNothing);
  });

  testWidgets('a restore that fails after the sheet closed is still said', (
    tester,
  ) async {
    final contacts = _Contacts()
      ..refusing = true
      ..gate = Completer<void>();
    await _openRemoved(tester, contacts);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('host-removed-person-asha')),
        matching: find.text('Restore'),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Done'));
    await pumpFeatureUi(tester);
    expect(find.byType(CatchSheet), findsNothing);
    contacts.gate!.complete();
    await pumpFeatureUi(tester);
    expect(find.byType(CatchNotice), findsOneWidget);
  });

  testWidgets('a list that cannot be read offers another try', (tester) async {
    final contacts = _Contacts()..failing = true;
    await _openRemoved(tester, contacts);
    expect(find.text('We couldn’t load removed people'), findsOneWidget);
    contacts.failing = false;
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(find.text('Asha Example'), findsOneWidget);
  });
}
