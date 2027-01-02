import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_journal.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_defaults_changes.dart';
import 'package:catch_host_app/events/event_defaults_saving.dart';
import 'package:catch_host_app/events/event_defaults_screen.dart';
import 'package:catch_host_app/people/automations_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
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
      places: 20,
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

    test('of several taps on the places is one, of two refunds is two', () {
      final up = start.copyWith(places: 21);
      final upAgain = start.copyWith(places: 22);
      final places = HostEventDefaultChange.between(
        up,
        upAgain,
        last: HostEventDefaultChange.between(start, up),
      )!;
      expect(places.undo(upAgain)!.places, 20);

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

    await tester.ensureVisible(find.text('Up to 3 days before'));
    await tester.tap(find.text('Up to 3 days before'));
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
      const ValueKey<String>('event-defaults-offer-message'),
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

  testWidgets('places stepped during a save go once it is over', (
    tester,
  ) async {
    final server = await _open(tester);
    final held = server.held = Completer<void>();
    final more = find.descendant(
      of: find.byKey(const ValueKey<String>('host-event-defaults-places')),
      matching: find.byIcon(CatchIcons.add),
    );
    await tester.tap(more);
    await _settle(tester);
    await tester.tap(more);
    await tester.pump();
    await tester.tap(more);
    await _settle(tester);
    await _settle(tester);
    expect(find.text('33'), findsOneWidget);

    held.complete();
    await _settle(tester);
    expect(server.preferences.places, 33);
    expect(server.updates, 2);
  });

  testWidgets('two changes made during a save both go after it', (
    tester,
  ) async {
    final server = await _open(tester);
    final held = server.held = Completer<void>();
    await tester.ensureVisible(find.text('Up to 3 days before'));
    await tester.tap(find.text('Up to 3 days before'));
    await _settle(tester);
    await tester.enterText(_box('host-event-defaults-price'), '250');
    await tester.enterText(_box('event-defaults-offer-message'), 'See you');
    FocusManager.instance.primaryFocus!.unfocus();
    await _settle(tester);

    held.complete();
    await _settle(tester);
    expect(server.preferences.refundPolicy, 'strict');
    expect(server.preferences.startingPriceMinor, 25000);
    expect(server.preferences.offerMessageTemplate, 'See you');
    expect(server.updates, 2);
  });

  testWidgets('a change made during a save that fails goes after Retry', (
    tester,
  ) async {
    final server = await _open(tester);
    final held = server.held = Completer<void>();
    await tester.ensureVisible(find.text('Up to 3 days before'));
    await tester.tap(find.text('Up to 3 days before'));
    await _settle(tester);
    await tester.enterText(_box('event-defaults-offer-message'), 'See you');
    FocusManager.instance.primaryFocus!.unfocus();
    held.completeError(StateError('offline'));
    await _settle(tester);
    expect(server.updates, 0);
    expect(find.text('See you'), findsOneWidget);

    server.held = null;
    final retry = find.text('Save it again');
    await ensureCentered(tester, retry);
    await tester.tap(retry);
    await _settle(tester);
    expect(server.preferences.refundPolicy, 'strict');
    expect(server.preferences.offerMessageTemplate, 'See you');
  });

  testWidgets('a refused save shows what the server has, and frees the page', (
    tester,
  ) async {
    final server = await _open(tester);
    final held = server.held = Completer<void>();
    await tester.ensureVisible(find.text('Up to 3 days before'));
    await tester.tap(find.text('Up to 3 days before'));
    await _settle(tester);
    server.change((saved) => saved.copyWith(places: 50));
    held.completeError(_turnedDown);
    await _settle(tester);
    expect(
      tester
          .widget<CatchChoiceRow>(
            find.byKey(
              const ValueKey<String>('host-event-defaults-refund-flexible'),
            ),
          )
          .selected,
      isTrue,
    );
    expect(find.text('50'), findsOneWidget);
    expect(find.text('Save it again'), findsNothing);

    server.held = null;
    await tester.tap(find.text('Up to 3 days before'));
    await _settle(tester);
    expect(server.preferences.refundPolicy, 'strict');
    expect(server.preferences.places, 50);
  });

  testWidgets('a co-host’s same choice is not offered to undo', (tester) async {
    final server = await _open(tester);
    final held = server.held = Completer<void>();
    await tester.ensureVisible(find.text('Up to 3 days before'));
    await tester.tap(find.text('Up to 3 days before'));
    await _settle(tester);
    held.completeError(_turnedDown);
    await _settle(tester);
    server.change((saved) => saved.copyWith(refundPolicy: 'strict'));
    await _settle(tester);
    expect(find.text('Undo'), findsNothing);
  });

  testWidgets('without the permission a save is over, not unsure', (
    tester,
  ) async {
    final server = await _open(tester);
    final held = server.held = Completer<void>();
    await tester.ensureVisible(find.text('Up to 3 days before'));
    await tester.tap(find.text('Up to 3 days before'));
    await _settle(tester);
    held.completeError(
      const PermissionException('You don’t have permission to do that.'),
    );
    await _settle(tester);
    expect(find.text('You don’t have permission to do that.'), findsOneWidget);
    expect(find.text('Save it again'), findsNothing);
  });

  testWidgets('text typed during a save is saved when the host goes back', (
    tester,
  ) async {
    final server = await _open(tester, pushed: true);
    final held = server.held = Completer<void>();
    await tester.ensureVisible(find.text('Up to 3 days before'));
    await tester.tap(find.text('Up to 3 days before'));
    await _settle(tester);
    await tester.enterText(_box('event-defaults-offer-message'), 'See you');
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(HostEventDefaultsScreen), findsOneWidget);

    held.complete();
    await _settle(tester);
    await _settle(tester);
    expect(find.byType(HostEventDefaultsScreen), findsNothing);
    expect(server.preferences.refundPolicy, 'strict');
    expect(server.preferences.offerMessageTemplate, 'See you');
  });

  testWidgets('both automatic messages switched in a row are saved', (
    tester,
  ) async {
    final server = await _open(tester, page: const _Switches());
    final held = server.held = Completer<void>();
    await tester.tap(find.text('reminder'));
    await _settle(tester);
    await tester.tap(find.text('thanks'));
    await _settle(tester);
    held.complete();
    await _settle(tester);
    await _settle(tester);
    expect(
      server.preferences.autoMessages,
      const EventAutoMessages(thankYou: true, arrival: true),
    );
    expect(server.updates, 2);
  });

  testWidgets('going back waits for a choice that is not sent yet', (
    tester,
  ) async {
    final server = await _open(tester, pushed: true);
    final held = server.held = Completer<void>();
    await tester.ensureVisible(find.text('Up to 3 days before'));
    await tester.tap(find.text('Up to 3 days before'));
    await _settle(tester);
    await tester.tap(
      find.byKey(const ValueKey<String>('host-event-defaults-ask')),
    );
    await tester.pump();
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(HostEventDefaultsScreen), findsOneWidget);

    held.complete();
    await _settle(tester);
    await _settle(tester);
    expect(server.preferences.refundPolicy, 'strict');
    expect(server.preferences.bookingMode, 'askFirst');
    expect(find.byType(HostEventDefaultsScreen), findsNothing);
  });

  testWidgets('a number of places past the limit saves the limit', (
    tester,
  ) async {
    final server = await _open(tester);
    await tester.enterText(_box('host-event-defaults-places'), '5000');
    FocusManager.instance.primaryFocus!.unfocus();
    await _settle(tester);
    expect(find.text('1000'), findsOneWidget);
    expect(server.preferences.places, 1000);
  });

  testWidgets('a field left as it was keeps what a co-host saved meanwhile', (
    tester,
  ) async {
    final server = await _open(tester);
    await tester.tap(_box('host-event-defaults-places'));
    await _settle(tester);
    server.change((saved) => saved.copyWith(places: 50));
    await _settle(tester);
    FocusManager.instance.primaryFocus!.unfocus();
    await _settle(tester);
    expect(find.text('50'), findsOneWidget);
    expect(server.updates, 0);
  });

  testWidgets('a typed number of places saves once, when its field is left', (
    tester,
  ) async {
    final server = await _open(tester);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('host-event-defaults-places')),
        matching: find.byType(EditableText),
      ),
      '120',
    );
    await _settle(tester);
    expect(server.updates, 0);
    FocusManager.instance.primaryFocus!.unfocus();
    await _settle(tester);
    expect(server.preferences.places, 120);
    expect(server.updates, 1);
  });
}

Finder _box(String key) => find.descendant(
  of: find.byKey(ValueKey<String>(key)),
  matching: find.byType(EditableText),
);

const _turnedDown = BackendOperationException(
  code: managerDefaultsChangedCode,
  message: 'The event defaults changed before this save.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'update organizer event defaults',
  ),
);

/// Opens Event defaults, or with [pushed] over a page to go back to.
Future<_Server> _open(
  WidgetTester tester, {
  bool pushed = false,
  Widget page = const HostEventDefaultsScreen(organizerId: 'club-1'),
}) async {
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
          child: pushed ? const SizedBox.shrink() : page,
        ),
      ),
    ),
  );
  if (pushed) {
    unawaited(
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  const HostEventDefaultsScreen(organizerId: 'club-1'),
            ),
          ),
    );
  }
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

  /// Holds each answer until it completes.
  Completer<void>? held;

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

  /// A co-host's own save.
  void change(
    ManagerEventSetupPreferences Function(ManagerEventSetupPreferences) change,
  ) {
    preferences = change(preferences);
    _views.add(_current);
  }

  @override
  Future<ManagerEventSetupDefaultsUpdateReceipt> update(
    ManagerEventSetupDefaultsUpdateRequest request,
  ) async {
    await held?.future;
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

/// Another page that saves defaults: each button changes the page's own copy,
/// as the switches of the automations page do.
class _Switches extends ConsumerStatefulWidget {
  const _Switches();

  @override
  ConsumerState<_Switches> createState() => _SwitchesState();
}

class _SwitchesState extends ConsumerState<_Switches>
    with HostEventDefaultsSaving {
  @override
  String get defaultsOrganizerId => 'club-1';

  @override
  ManagerEventSetupDefaultsJournal get defaultsJournal =>
      const ManagerEventSetupDefaultsJournal();

  @override
  Widget build(BuildContext context) {
    final messages = HostEventMessagesReady(
      catchAsyncStateFromAsyncValue(
            ref.watch(managerEventSetupDefaultsViewProvider('club-1')),
          ).value?.defaults?.preferences ??
          const ManagerEventSetupPreferences(),
    );
    return Scaffold(
      body: Column(
        children: [
          TextButton(
            onPressed: () =>
                saveDefaults(messages.withMessages(reminder: true)),
            child: const Text('reminder'),
          ),
          TextButton(
            onPressed: () => saveDefaults(messages.withMessages(thanks: true)),
            child: const Text('thanks'),
          ),
        ],
      ),
    );
  }
}
