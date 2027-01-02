import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/events/event_blocked_guests_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_safety/data/organizer_guest_safety_repository.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a guest who could not be unblocked stays, and the sheet says '
      'why; the next try lets them back', (tester) async {
    final safety = _Safety([_block('guest-1', 'Tara Menon'), _block('x', null)])
      ..failure = const NetworkException('unavailable', 'No connection.');
    await _open(tester, safety);

    expect(find.text('Blocked guests'), findsOneWidget);
    expect(find.text('Tara Menon'), findsOneWidget);
    expect(find.text('Blocked 12 Dec 2026'), findsNWidgets(2));
    expect(find.text('No name'), findsOneWidget);

    final unblock = find.descendant(
      of: find.byKey(const ValueKey<String>('host-event-blocked-guest-1')),
      matching: find.text('Unblock'),
    );
    await tester.tap(unblock);
    await pumpFeatureUi(tester);
    expect(find.text('Tara Menon'), findsOneWidget);
    expect(find.byType(CatchNotice), findsOneWidget);
    expect(tester.takeException(), isNull);

    safety.failure = null;
    await tester.tap(unblock);
    await pumpFeatureUi(tester);
    expect(safety.letBack, ['guest-1']);
    expect(find.text('Tara Menon'), findsNothing);
    expect(find.text('They can book your events again'), findsOneWidget);
  });

  testWidgets('two guests unblocked one after the other are both let back', (
    tester,
  ) async {
    final safety = _Safety([_block('guest-1', 'Tara Menon'), _block('x', null)])
      ..gate = Completer<void>();
    await _open(tester, safety);
    for (final uid in ['guest-1', 'x']) {
      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey<String>('host-event-blocked-$uid')),
          matching: find.text('Unblock'),
        ),
      );
      await tester.pump();
    }
    safety.gate!.complete();
    await pumpFeatureUi(tester);
    expect(safety.letBack, ['guest-1', 'x']);
    expect(find.text('Nobody is blocked from your events.'), findsOneWidget);
  });

  testWidgets('the failure for one guest goes once another is let back', (
    tester,
  ) async {
    final safety = _Safety([_block('guest-1', 'Tara Menon'), _block('x', null)])
      ..failure = StateError('offline');
    await _open(tester, safety);
    Future<void> unblock(String uid) async {
      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey<String>('host-event-blocked-$uid')),
          matching: find.text('Unblock'),
        ),
      );
      await pumpFeatureUi(tester);
    }

    await unblock('guest-1');
    expect(find.byType(CatchNotice), findsOneWidget);
    safety.failure = null;
    await unblock('x');
    expect(find.text('They can book your events again'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(CatchSheet),
        matching: find.byType(CatchNotice),
      ),
      findsNothing,
    );
    expect(find.text('Tara Menon'), findsOneWidget);
  });

  testWidgets('a list that did not load says so and can be read again', (
    tester,
  ) async {
    final safety = _Safety([_block('guest-1', 'Tara Menon')])
      ..unreadable = true;
    await _open(tester, safety);
    expect(find.text('The list didn’t load'), findsOneWidget);
    expect(find.text('Nobody is blocked from your events.'), findsNothing);
    safety.unreadable = false;
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(find.text('Tara Menon'), findsOneWidget);
    expect(find.text('The list didn’t load'), findsNothing);
  });

  testWidgets('with nobody blocked the sheet says so and closes with Done', (
    tester,
  ) async {
    await _open(tester, _Safety([]));
    expect(find.text('Nobody is blocked from your events.'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await pumpFeatureUi(tester);
    expect(find.text('Blocked guests'), findsNothing);
  });
}

OrganizerGuestBlock _block(String uid, String? name) => OrganizerGuestBlock(
  uid: uid,
  displayName: name,
  blockedByUid: 'host-1',
  createdAt: DateTime(2026, 12, 12),
);

Future<void> _open(WidgetTester tester, _Safety safety) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        uidProvider.overrideWithValue(const AsyncData('host-1')),
        organizerGuestSafetyRepositoryProvider.overrideWithValue(safety),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (_, child) => CatchNoticeOverlay(child: child!),
        home: CatchRoot(
          child: Builder(
            builder: (context) => Center(
              child: CatchButton(
                label: 'Open',
                onPressed: () => unawaited(
                  showHostBlockedGuestsSheet(context, organizerId: 'org-1'),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await pumpFeatureUi(tester);
}

class _Safety extends Fake implements OrganizerGuestSafetyRepository {
  _Safety(this.blocks);

  List<OrganizerGuestBlock> blocks;
  Object? failure;
  bool unreadable = false;

  /// Holds an unblock until the test lets it go.
  Completer<void>? gate;
  final letBack = <String>[];

  @override
  Future<List<OrganizerGuestBlock>> listGuestBlocks(String organizerId) async =>
      unreadable ? throw StateError('unreadable') : blocks;

  @override
  Future<void> setGuestBlocked({
    required String organizerId,
    required String uid,
    required bool blocked,
  }) async {
    await gate?.future;
    if (failure case final failure?) throw failure;
    letBack.add(uid);
    blocks = [
      for (final block in blocks)
        if (block.uid != uid) block,
    ];
  }
}
