import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_defaults_changes.dart';
import 'package:catch_host_app/events/event_defaults_screen.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_test_support/event_setup_views.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A changed event default says so and can be put back, and text saves when
/// its field is left.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('a change', () {
    const start = ManagerEventSetupPreferences(
      refundPolicy: 'flexible',
      startingPriceMinor: 50000,
    );

    test('goes back to nothing when nothing was set', () {
      final next = start.copyWith(usualDurationMinutes: 90);
      final change = HostEventDefaultChange.between(start, next)!;
      expect(change.setting, HostEventDefault.duration);
      expect(change.undo(next)!.toSparseJson(), start.toSparseJson());
    });

    test('leaves what others changed since, and gives way to their value', () {
      final next = start.copyWith(refundPolicy: 'strict');
      final change = HostEventDefaultChange.between(start, next)!;
      expect(
        change.undo(next.copyWith(places: 12))!.toSparseJson(),
        start.copyWith(places: 12).toSparseJson(),
      );
      expect(change.undo(next.copyWith(refundPolicy: 'standard')), isNull);
    });

    test('of several taps on the price is one, of two refunds is two', () {
      final up = start.copyWith(startingPriceMinor: 55000);
      final upAgain = start.copyWith(startingPriceMinor: 60000);
      final price = HostEventDefaultChange.between(
        up,
        upAgain,
        last: HostEventDefaultChange.between(start, up),
      )!;
      expect(price.undo(upAgain)!.startingPriceMinor, 50000);

      final standard = start.copyWith(refundPolicy: 'standard');
      final strict = start.copyWith(refundPolicy: 'strict');
      final refunds = HostEventDefaultChange.between(
        standard,
        strict,
        last: HostEventDefaultChange.between(start, standard),
      )!;
      expect(refunds.undo(strict)!.refundPolicy, 'standard');
    });
  });

  testWidgets('a saved change offers Undo, which saves what was there', (
    tester,
  ) async {
    final server = await _open(tester);
    expect(find.text('1 of 10 set'), findsOneWidget);

    await tester.ensureVisible(find.text('No refunds'));
    await tester.tap(find.text('No refunds'));
    await _settle(tester);
    expect(server.preferences.refundPolicy, 'strict');
    expect(find.text('Refunds changed'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await _settle(tester);
    expect(server.preferences.refundPolicy, 'flexible');
  });

  testWidgets('text saves when its field is left', (tester) async {
    final server = await _open(tester);
    final message = find.byKey(
      const ValueKey<String>('event-defaults-offer-message-null'),
    );
    await tester.ensureVisible(message);
    await tester.enterText(
      find.descendant(of: message, matching: find.byType(EditableText)),
      ' A place is yours if you want it. ',
    );
    expect(server.updates, 0);
    FocusManager.instance.primaryFocus!.unfocus();
    await _settle(tester);
    expect(server.updates, 1);
    expect(
      server.preferences.offerMessageTemplate,
      'A place is yours if you want it.',
    );
    expect(find.text('2 of 10 set'), findsOneWidget);
  });
}

Future<_Server> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final server = _Server();
  addTearDown(server.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        managerEventSetupDefaultsViewProvider(
          'club-1',
        ).overrideWith((ref) => server.saved.map(managerDefaultsViewOf)),
        managerEventSetupDefaultsRepositoryProvider.overrideWithValue(server),
        watchOrganizerProvider(
          'club-1',
        ).overrideWith((ref) => Stream.value(buildOrganizer())),
      ],
      child: MaterialApp(
        theme: CatchTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) =>
            CatchNoticeOverlay(child: child ?? const SizedBox.shrink()),
        home: Consumer(
          builder: (context, ref, child) {
            ref.watch(uidProvider);
            return child!;
          },
          child: const HostEventDefaultsScreen(organizerId: 'club-1'),
        ),
      ),
    ),
  );
  await _settle(tester);
  return server;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(flushTestEventQueue);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
  }
}

/// A server that applies each update and sends the result to its listeners.
class _Server extends Fake implements ManagerEventSetupDefaultsRepository {
  final _views = StreamController<ManagerEventSetupDefaults>.broadcast();
  final _hash = List.filled(64, 'a').join();
  ManagerEventSetupPreferences preferences = const ManagerEventSetupPreferences(
    refundPolicy: 'flexible',
  );
  int updates = 0;

  ManagerEventSetupDefaults get _current => ManagerEventSetupDefaults(
    organizerId: 'club-1',
    cityId: null,
    marketId: null,
    timezone: null,
    organizerDefaultsRevision: null,
    basicsReviewedHash: _hash,
    preferencesRevision: updates,
    preferences: preferences,
    preferencesHash: _hash,
    reviewedDefaultsHash: _hash,
  );

  Stream<ManagerEventSetupDefaults> get saved async* {
    yield _current;
    yield* _views.stream;
  }

  Future<void> close() => _views.close();

  @override
  Future<ManagerEventSetupDefaultsUpdateReceipt> update(
    ManagerEventSetupDefaultsUpdateRequest request,
  ) async {
    updates++;
    preferences = ManagerEventSetupPreferences.fromSparseJson({
      ...preferences.toSparseJson()
        ..removeWhere((key, _) => request.changes.containsKey(key)),
      for (final MapEntry(:key, :value) in request.changes.entries)
        if (value case {'mode': 'set', 'value': final Object set}) key: set,
    });
    _views.add(_current);
    return ManagerEventSetupDefaultsUpdateReceipt(
      appliedRevision: updates,
      current: _current,
      replayed: false,
    );
  }
}
