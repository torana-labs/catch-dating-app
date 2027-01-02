import 'dart:async';

import 'package:catch_account/account.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_audience_contact_detail.dart';
import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_host_app/people/duplicates/duplicates_screen.dart';
import 'package:catch_host_app/people/person_body.dart';
import 'package:catch_host_app/people/person_screen.dart';
import 'package:catch_host_app/people/person_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/people/people_fixtures.dart';
import '../people_test_pump.dart';
import 'duplicates_fixtures.dart';

const _org = 'organizer-1';

Future<void> _pumpApp(
  WidgetTester tester,
  Widget home, {
  required List<Override> overrides,
}) async {
  tester.view.physicalSize = peoplePhone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      retry: (_, _) => null,
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: catchNoticeOverlayBuilder,
        home: home,
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

HostActiveContactMerge _merge() => HostActiveContactMerge(
  mergeReceiptId: 'receipt-1',
  sourceContactId: 'rk-import',
  sourceDisplayName: 'Rhea K',
  evidence: const ['managerConfirmed', 'sameVerifiedPhone'],
  conflicts: const [],
  movedFactCount: 4,
  mergedAt: DateTime(2026, 11, 20, 18),
);

void main() {
  testWidgets('Merge confirms the kept record, merges and offers Undo; the '
      'review follows its listener', (tester) async {
    final contacts = FakeDuplicateContacts([
      [duplicatePairMap('pair-1')],
    ]);
    await _pumpApp(
      tester,
      const HostPeopleDuplicatesScreen(organizerId: _org),
      overrides: [
        hostContactsRepositoryProvider.overrideWithValue(contacts),
        uidProvider.overrideWithValue(const AsyncData('manager-1')),
      ],
    );

    expect(find.text('Possible duplicates'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('host-duplicate-merge-pair-1')));
    await pumpFeatureUi(tester);
    expect(find.text('Are these the same person?'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('host-merge-confirm')));
    await pumpFeatureUi(tester);

    expect(contacts.merges.single.survivor, 'rk');
    expect(contacts.merges.single.confirm, isTrue);
    expect(contacts.readers, ['manager-1']);
    expect(find.text('Merged into Rhea Kapoor'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await pumpFeatureUi(tester);

    expect(contacts.undos, ['receipt-1']);
    expect(contacts.readers, ['manager-1']);
  });

  testWidgets('Not the same person records the decision; the review follows '
      'its listener', (tester) async {
    final contacts = FakeDuplicateContacts([
      [duplicatePairMap('pair-1')],
    ]);
    await _pumpApp(
      tester,
      const HostPeopleDuplicatesScreen(organizerId: _org),
      overrides: [
        hostContactsRepositoryProvider.overrideWithValue(contacts),
        uidProvider.overrideWithValue(const AsyncData('manager-1')),
      ],
    );

    await tester.tap(
      find.byKey(const ValueKey('host-duplicate-different-pair-1')),
    );
    await pumpFeatureUi(tester);

    expect(contacts.reviews.single.differentPeople, isTrue);
    expect(contacts.readers, ['manager-1']);
    expect(find.text('Marked as different people'), findsOneWidget);
  });

  testWidgets('two pairs decided quickly are both saved', (tester) async {
    final saving = Completer<void>();
    final contacts = FakeDuplicateContacts([
      [duplicatePairMap('pair-1'), duplicatePairMap('pair-2')],
    ])..wait = saving.future;
    await _pumpApp(
      tester,
      const HostPeopleDuplicatesScreen(organizerId: _org),
      overrides: [
        hostContactsRepositoryProvider.overrideWithValue(contacts),
        uidProvider.overrideWithValue(const AsyncData('manager-1')),
      ],
    );
    // The second tap on a pair that is being saved does nothing.
    for (final pair in ['pair-1', 'pair-1', 'pair-2']) {
      final button = find.byKey(ValueKey('host-duplicate-different-$pair'));
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pump();
    }
    expect(
      [for (final review in contacts.reviews) review.candidateId],
      ['pair-1', 'pair-2'],
    );
    saving.complete();
    await pumpFeatureUi(tester);
    expect(find.text('Marked as different people'), findsOneWidget);
  });

  testWidgets('a person lists the records merged into them with Undo '
      'merge', (tester) async {
    final undone = <String>[];
    final detail = HostAudienceContactDetail.fromReadModels(
      organizerId: _org,
      contact: peopleContact('rk', 'Rhea Kapoor', nights: 2),
      linkedAccount: true,
      facts: HostContactDetailFacts(
        traits: peopleDetail().traits,
        revenue: peopleDetail().revenue,
        events: const [],
        eventsTruncated: false,
        activeMerges: [_merge()],
      ),
      notes: const [],
      notesTruncated: false,
    );
    await pumpPeopleBody(
      tester,
      HostPersonBody(
        now: DateTime(2026, 10, 27),
        state: personState(detail: detail),
        attempts: HostPersonAttempts(
          undoErrors: {'receipt-1': StateError('offline')},
        ),
        onMessage: () {},
        onEditTags: () {},
        onRetryHistory: () {},
        onRetry: () {},
        onUndoMerge: (merge) => undone.add(merge.mergeReceiptId),
      ),
    );

    // An undo that failed says so at the merge it was for.
    expect(find.byType(CatchNotice), findsOneWidget);
    expect(find.text('Joined into one person'), findsOneWidget);
    expect(find.text('Rhea K'), findsOneWidget);
    expect(find.text('Merged Fri 20 Nov'), findsOneWidget);
    await tester.ensureVisible(find.text('Undo merge'));
    await tester.tap(find.text('Undo merge'));
    expect(undone, ['receipt-1']);

    await pumpPeopleBody(
      tester,
      HostPersonBody(
        now: DateTime(2026, 10, 27),
        state: personState(),
        onMessage: () {},
        onEditTags: () {},
        onRetryHistory: () {},
        onRetry: () {},
        onUndoMerge: (merge) => undone.add(merge.mergeReceiptId),
      ),
    );
    expect(find.text('Joined into one person'), findsNothing);
  });

  testWidgets('Undo merge on a person asks first, then undoes the merge by '
      'its receipt', (tester) async {
    final contacts = FakeDuplicateContacts(const []);
    final detail = peopleDetail();
    await _pumpApp(
      tester,
      const HostPersonScreen(organizerId: _org, contactId: 'rk'),
      overrides: [
        hostContactsRepositoryProvider.overrideWithValue(contacts),
        uidProvider.overrideWithValue(const AsyncData('manager-1')),
        hostContactSummaryRowProvider(_org, 'rk').overrideWith(
          (ref) => Stream.value((
            contact: peopleContact('rk', 'Rhea Kapoor', nights: 6),
            linkedAccount: true,
          )),
        ),
        hostContactDetailFactsProvider(_org, 'rk').overrideWith(
          (ref) => Stream.value(
            HostContactDetailFacts(
              traits: detail.traits,
              revenue: detail.revenue,
              events: detail.events,
              eventsTruncated: false,
              activeMerges: [_merge()],
            ),
          ),
        ),
        hostContactNotesProvider(_org, 'rk').overrideWith(
          (ref) => Stream.value((notes: const [], truncated: false)),
        ),
      ],
    );

    await tester.ensureVisible(find.text('Undo merge'));
    await tester.tap(find.text('Undo merge'));
    await pumpFeatureUi(tester);
    expect(find.text('Undo this merge?'), findsOneWidget);
    expect(
      find.text(
        'Rhea K becomes a separate person again, with their own events and '
        'contact details.',
      ),
      findsOneWidget,
    );
    await tester.tap(
      find.descendant(
        of: find.byType(CatchDialog<bool>),
        matching: find.text('Undo merge'),
      ),
    );
    await pumpFeatureUi(tester);

    expect(contacts.undos, ['receipt-1']);
    expect(find.text('Merge undone'), findsOneWidget);
    expect(const HostPersonState.loading().merges, isEmpty);
  });
}
