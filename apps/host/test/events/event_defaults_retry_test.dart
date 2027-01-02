import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_journal.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/events/event_defaults_body.dart';
import 'package:catch_host_app/events/event_defaults_screen.dart';
import 'package:catch_host_app/events/event_defaults_state.dart';
import 'package:catch_host_app/organizer/payment_details_section.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_test_support/event_setup_views.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/kept_drafts.dart';

/// A defaults save the phone could not confirm survives leaving the screen
/// and is sent again as the exact same request. One the server turned down is
/// over: the page says why and takes the next change.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  const notSure = 'We’re not sure your last change was saved';
  const changedFirst =
      'These defaults changed before we could save yours. '
      'Check them and try again.';
  const turnedDown = BackendOperationException(
    code: managerDefaultsChangedCode,
    message: 'The event defaults changed before this save.',
    context: BackendErrorContext(
      service: BackendService.functions,
      action: 'update organizer event defaults',
    ),
  );
  ManagerEventSetupDefaults snapshot(int revision, {String hash = 'a'}) =>
      ManagerEventSetupDefaults(
        organizerId: 'club-1',
        cityId: null,
        marketId: null,
        timezone: null,
        organizerDefaultsRevision: null,
        basicsReviewedHash: hash * 64,
        preferencesRevision: revision,
        preferences: const ManagerEventSetupPreferences(
          refundPolicy: 'flexible',
        ),
        preferencesHash: hash * 64,
        reviewedDefaultsHash: hash * 64,
      );
  ManagerEventSetupDefaultsUpdateReceipt receipt(
    ManagerEventSetupDefaults current,
  ) => ManagerEventSetupDefaultsUpdateReceipt(
    appliedRevision: current.preferencesRevision,
    current: current,
    replayed: false,
  );

  /// Event defaults of an organizer whose defaults read as [defaults].
  Future<void> open(
    WidgetTester tester,
    _Repository repository, {
    Stream<ManagerEventSetupDefaults>? defaults,
    Widget screen = const HostEventDefaultsScreen(organizerId: 'club-1'),
    MemoryCommandJournalStorage? phone,
  }) => tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        if (phone != null) ...keptDraftOverrides(phone),
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        managerEventSetupDefaultsViewProvider('club-1').overrideWith(
          (ref) => (defaults ?? Stream.value(snapshot(0))).map(
            managerDefaultsViewOf,
          ),
        ),
        managerEventSetupDefaultsRepositoryProvider.overrideWithValue(
          repository,
        ),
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
        // The signed-in account is watched app-wide in the real shell.
        home: Consumer(
          builder: (context, ref, child) {
            ref.watch(uidProvider);
            return child!;
          },
          child: screen,
        ),
      ),
    ),
  );

  Future<void> press(WidgetTester tester, String label) async {
    await tester.ensureVisible(find.text(label));
    await tester.pump();
    await tester.tap(find.text(label));
    await _settle(tester);
  }

  void tallWindow(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Future<ManagerEventSetupDefaultsUpdateRequest?> waiting() =>
      const ManagerEventSetupDefaultsJournal().load(
        userId: 'host-1',
        organizerId: 'club-1',
      );

  testWidgets('a lost answer is offered again after reopening and resends '
      'the exact request', (tester) async {
    tallWindow(tester);
    final repository = _Repository(
      onUpdate: (attempt, request) => attempt == 1
          ? throw StateError('response lost')
          : ManagerEventSetupDefaultsUpdateReceipt(
              appliedRevision: 1,
              current: snapshot(1),
              replayed: true,
            ),
    );
    await open(tester, repository);
    await _settle(tester);
    await press(tester, 'No refunds');
    expect(repository.sent, hasLength(1));
    expect(find.text(notSure), findsOneWidget);
    final frozen = repository.sent.single;

    // Leaving and opening the screen again keeps the same request waiting.
    await tester.pumpWidget(const SizedBox.shrink());
    await open(tester, repository);
    await _settle(tester);
    expect(find.text(notSure), findsOneWidget);
    await press(tester, 'No refunds');
    expect(repository.sent, hasLength(1));

    await press(tester, 'Save it again');
    expect(repository.sent, [frozen, frozen]);
    expect(find.text(notSure), findsNothing);
    expect(await waiting(), isNull);
  });

  testWidgets('a save on its way is not called unsure', (tester) async {
    tallWindow(tester);
    final answer = Completer<ManagerEventSetupDefaultsUpdateReceipt>();
    final repository = _Repository(onUpdate: (_, _) => answer.future);
    await open(tester, repository);
    await _settle(tester);
    await press(tester, 'No refunds');
    expect(repository.sent, hasLength(1));
    expect(find.text(notSure), findsNothing);

    answer.complete(receipt(snapshot(1)));
    await _settle(tester);
    expect(find.text(notSure), findsNothing);
    expect(await waiting(), isNull);
  });

  testWidgets('a change the server turned down says so and frees the page', (
    tester,
  ) async {
    tallWindow(tester);
    final repository = _Repository(
      onUpdate: (attempt, request) =>
          attempt == 1 ? throw turnedDown : receipt(snapshot(1)),
    );
    await open(tester, repository);
    await _settle(tester);
    await press(tester, 'No refunds');
    expect(find.text(changedFirst), findsOneWidget);
    expect(find.text('Save it again'), findsNothing);
    expect(await waiting(), isNull);

    // The page takes the next change, as a request of its own.
    await press(tester, 'No refunds');
    expect(repository.sent, hasLength(2));
    expect(
      repository.sent.last['requestId'],
      isNot(repository.sent.first['requestId']),
    );
    expect(find.text(changedFirst), findsNothing);
  });

  testWidgets('saving it again says why it failed, and a no ends it', (
    tester,
  ) async {
    tallWindow(tester);
    final repository = _Repository(
      onUpdate: (attempt, request) => switch (attempt) {
        1 => throw StateError('response lost'),
        2 => throw const NetworkException('offline', 'No connection.'),
        _ => throw turnedDown,
      },
    );
    await open(tester, repository);
    await _settle(tester);
    await press(tester, 'No refunds');
    final first = repository.sent.single;

    await press(tester, 'Save it again');
    expect(find.text(notSure), findsOneWidget);
    expect(find.text('Check your internet and try again.'), findsOneWidget);

    await press(tester, 'Save it again');
    expect(repository.sent, [first, first, first]);
    expect(find.text(notSure), findsNothing);
    expect(find.text(changedFirst), findsOneWidget);
    expect(await waiting(), isNull);
  });

  testWidgets('Getting paid says why a detail was not saved, over the details, '
      'and keeps what was typed', (tester) async {
    tallWindow(tester);
    final repository = _Repository(onUpdate: (_, _) => throw turnedDown);
    await open(
      tester,
      repository,
      screen: const CatchRoot(
        child: CatchScreen(
          body: CatchPageBody.screen(
            child: OrganizerPaymentDetailsSection(organizerId: 'club-1'),
          ),
        ),
      ),
    );
    await _settle(tester);
    await press(tester, 'Show other ways to be paid');
    final box = find.byKey(const ValueKey('event-defaults-instructions'));
    await tester.enterText(box, 'Pay at the door');
    await tester.pump();
    await press(tester, 'Save');
    expect(repository.sent, hasLength(1));
    final failure = find.text(changedFirst);
    expect(failure, findsOneWidget);
    final top = tester.getTopLeft(failure).dy;
    expect(top, lessThan(tester.getTopLeft(box).dy));
    expect(
      top,
      greaterThan(tester.getBottomLeft(find.text('Choose on each event')).dy),
    );
    expect(find.text('Pay at the door'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);

    // What went wrong with how guests pay stands over that instead.
    await press(tester, 'Your own instructions');
    expect(
      tester.getTopLeft(failure).dy,
      lessThan(tester.getTopLeft(find.text('Choose on each event')).dy),
    );
  });

  testWidgets('a payment detail typed and not saved is back next time, until '
      'it is taken back', (tester) async {
    tallWindow(tester);
    final phone = MemoryCommandJournalStorage();
    final defaults = StreamController<ManagerEventSetupDefaults>.broadcast();
    addTearDown(defaults.close);
    final repository = _Repository(onUpdate: (_, _) => receipt(snapshot(1)));
    Future<void> openPaid() async {
      await open(
        tester,
        repository,
        defaults: defaults.stream,
        phone: phone,
        screen: const CatchRoot(
          child: CatchScreen(
            body: CatchPageBody.screen(
              child: OrganizerPaymentDetailsSection(organizerId: 'club-1'),
            ),
          ),
        ),
      );
      await _settle(tester);
    }

    Future<void> close() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await _settle(tester);
    }

    final box = find.byKey(const ValueKey('event-defaults-payee'));
    await openPaid();
    defaults.add(snapshot(0));
    await _settle(tester);
    await tester.enterText(box, 'gate.nine@okbank');
    await close();
    expect(repository.sent, isEmpty);

    await openPaid();
    defaults.add(snapshot(0));
    await _settle(tester);
    expect(find.text('gate.nine@okbank'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);

    // One of the other ways shows too, or nobody would know what came back.
    await press(tester, 'Show other ways to be paid');
    await tester.enterText(
      find.byKey(const ValueKey('event-defaults-instructions')),
      'Pay at the gate',
    );
    await close();
    await openPaid();
    defaults.add(snapshot(0));
    await _settle(tester);
    expect(find.text('Pay at the gate'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('event-defaults-instructions')),
      '',
    );

    // Emptied again it is what is saved, so nothing is left to keep.
    await tester.enterText(box, '');
    await close();
    await openPaid();
    defaults.add(snapshot(0));
    await _settle(tester);
    expect(find.text('gate.nine@okbank'), findsNothing);
    await close();
  });

  testWidgets('a payment detail refused after the page closed is back next '
      'time', (tester) async {
    tallWindow(tester);
    final phone = MemoryCommandJournalStorage();
    final answer = Completer<ManagerEventSetupDefaultsUpdateReceipt>();
    final repository = _Repository(onUpdate: (_, _) => answer.future);
    Future<void> openPaid() async {
      await open(
        tester,
        repository,
        phone: phone,
        screen: const CatchRoot(
          child: CatchScreen(
            body: CatchPageBody.screen(
              child: OrganizerPaymentDetailsSection(organizerId: 'club-1'),
            ),
          ),
        ),
      );
      await _settle(tester);
    }

    await openPaid();
    await press(tester, 'Show other ways to be paid');
    await tester.enterText(
      find.byKey(const ValueKey('event-defaults-instructions')),
      'Pay at the door',
    );
    await tester.pump();
    await press(tester, 'Save');
    expect(repository.sent, hasLength(1));
    await tester.pumpWidget(const SizedBox.shrink());
    await _settle(tester);
    answer.completeError(turnedDown);
    await _settle(tester);
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    await _settle(tester);

    await openPaid();
    expect(find.text('Pay at the door'), findsOneWidget);
  });

  /// Getting paid inside one app, which [shown] opens and leaves.
  Widget gettingPaid(ValueNotifier<bool> shown) => CatchRoot(
    child: CatchScreen(
      body: CatchPageBody.screen(
        child: ValueListenableBuilder(
          valueListenable: shown,
          builder: (_, shown, _) => shown
              ? const OrganizerPaymentDetailsSection(organizerId: 'club-1')
              : const SizedBox(height: 1),
        ),
      ),
    ),
  );

  for (final refused in [true, false]) {
    testWidgets('a payment detail on its way is there when the page opens '
        'again, and ${refused ? 'stays once refused' : 'goes once saved'}', (
      tester,
    ) async {
      tallWindow(tester);
      final phone = MemoryCommandJournalStorage();
      final answer = Completer<ManagerEventSetupDefaultsUpdateReceipt>();
      final repository = _Repository(onUpdate: (_, _) => answer.future);
      final defaults = StreamController<ManagerEventSetupDefaults>.broadcast();
      addTearDown(defaults.close);
      var saved = snapshot(0);
      final shown = ValueNotifier(true);
      addTearDown(shown.dispose);
      await open(
        tester,
        repository,
        defaults: defaults.stream,
        phone: phone,
        screen: gettingPaid(shown),
      );
      Future<void> openPaid() async {
        shown.value = true;
        await _settle(tester);
        defaults.add(saved);
        await _settle(tester);
      }

      Future<void> close() async {
        shown.value = false;
        await _settle(tester);
      }

      final instructions = find.byKey(
        const ValueKey('event-defaults-instructions'),
      );
      await openPaid();
      await press(tester, 'Show other ways to be paid');
      await tester.enterText(instructions, 'Pay at the door');
      await tester.pump();
      await press(tester, 'Save');
      await close();
      await openPaid();
      expect(find.text('Pay at the door'), findsOneWidget);

      if (refused) {
        answer.completeError(turnedDown);
      } else {
        saved = ManagerEventSetupDefaults(
          organizerId: 'club-1',
          cityId: null,
          marketId: null,
          timezone: null,
          organizerDefaultsRevision: null,
          basicsReviewedHash: 'b' * 64,
          preferencesRevision: 1,
          preferences: const ManagerEventSetupPreferences(
            refundPolicy: 'flexible',
            paymentInstructions: 'Pay at the door',
          ),
          preferencesHash: 'b' * 64,
          reviewedDefaultsHash: 'b' * 64,
        );
        answer.complete(receipt(saved));
        defaults.add(saved);
      }
      await _settle(tester);
      await pumpFeatureUiFor(tester, const Duration(seconds: 1));
      // The open page hears the answer: nothing is unsure, and a no says why.
      expect(find.text(notSure), findsNothing);
      expect(find.text(changedFirst), refused ? findsOneWidget : findsNothing);
      await pumpFeatureUiFor(tester, const Duration(seconds: 10));
      await close();
      await openPaid();
      expect(find.text('Pay at the door'), findsOneWidget);
      expect(
        find.textContaining('They aren’t saved yet'),
        refused ? findsOneWidget : findsNothing,
      );
      expect(find.text('Save'), refused ? findsOneWidget : findsNothing);
    });
  }

  testWidgets('what is typed after the page opened again outlives the save '
      'sent before', (tester) async {
    tallWindow(tester);
    final phone = MemoryCommandJournalStorage();
    final answer = Completer<ManagerEventSetupDefaultsUpdateReceipt>();
    final repository = _Repository(onUpdate: (_, _) => answer.future);
    final shown = ValueNotifier(true);
    addTearDown(shown.dispose);
    await open(tester, repository, phone: phone, screen: gettingPaid(shown));
    Future<void> show(bool value) async {
      shown.value = value;
      await _settle(tester);
    }

    final instructions = find.byKey(
      const ValueKey('event-defaults-instructions'),
    );
    await show(true);
    await press(tester, 'Show other ways to be paid');
    await tester.enterText(instructions, 'Pay at the door');
    await tester.pump();
    await press(tester, 'Save');
    await show(false);
    await show(true);
    await tester.enterText(instructions, 'Pay at the gate');
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    answer.complete(receipt(snapshot(1)));
    await _settle(tester);
    await show(false);
    await show(true);
    expect(find.text('Pay at the gate'), findsOneWidget);
  });

  testWidgets('a second change builds on the first before the page reads it', (
    tester,
  ) async {
    tallWindow(tester);
    final defaults = StreamController<ManagerEventSetupDefaults>();
    addTearDown(defaults.close);
    final repository = _Repository(
      onUpdate: (attempt, request) => receipt(snapshot(attempt, hash: 'b')),
    );
    await open(tester, repository, defaults: defaults.stream);
    defaults.add(snapshot(0));
    await _settle(tester);
    await press(tester, 'No refunds');
    await press(tester, 'No refunds');
    expect(
      [
        for (final request in repository.sent)
          (request['expectedRevision'], request['reviewedDefaultsHash']),
      ],
      [(0, 'a' * 64), (1, 'b' * 64)],
    );

    // Once the page has read something newer, that is what counts.
    defaults.add(snapshot(5, hash: 'c'));
    await _settle(tester);
    await press(tester, 'No refunds');
    expect(repository.sent.last['expectedRevision'], 5);
    expect(repository.sent.last['reviewedDefaultsHash'], 'c' * 64);
  });

  for (final (market, currency) in [
    ('np-p3-kathmandu', 'NPR'),
    ('in-mh-mumbai', 'INR'),
  ]) {
    testWidgets('an organizer in $market sees defaults without a currency '
        'in $currency', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value('host-1')),
            managerEventSetupDefaultsViewProvider('club-1').overrideWith(
              (ref) => Stream.value(managerDefaultsViewOf(snapshot(0))),
            ),
            watchOrganizerProvider('club-1').overrideWith(
              (ref) => Stream.value(
                buildOrganizer(
                  locationCityId: market,
                  locationMarketId: market,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: CatchTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const HostEventDefaultsScreen(organizerId: 'club-1'),
          ),
        ),
      );
      await _settle(tester);
      final body = tester.widget<HostEventDefaultsBody>(
        find.byType(HostEventDefaultsBody),
      );
      expect(body.marketCurrency, currency);
      expect(body.marketCurrency == defaultCurrencyCode, currency == 'INR');
    });
  }

  Future<void> pumpOrganizerScreen(
    WidgetTester tester,
    Stream<Organizer> organizer,
  ) => tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        managerEventSetupDefaultsViewProvider('club-1').overrideWith(
          (ref) => Stream.value(managerDefaultsViewOf(snapshot(0))),
        ),
        watchOrganizerProvider('club-1').overrideWith((ref) => organizer),
      ],
      child: MaterialApp(
        theme: CatchTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const HostEventDefaultsScreen(organizerId: 'club-1'),
      ),
    ),
  );

  testWidgets('the defaults wait for the organizer instead of pricing in '
      "the catalog's currency", (tester) async {
    final organizer = StreamController<Organizer>();
    addTearDown(organizer.close);
    await pumpOrganizerScreen(tester, organizer.stream);
    await _settle(tester);
    expect(
      tester
          .widget<HostEventDefaultsBody>(find.byType(HostEventDefaultsBody))
          .state
          .status,
      HostEventDefaultsStatus.loading,
    );

    organizer.add(
      buildOrganizer(
        locationCityId: 'np-p3-kathmandu',
        locationMarketId: 'np-p3-kathmandu',
      ),
    );
    await _settle(tester);
    final body = tester.widget<HostEventDefaultsBody>(
      find.byType(HostEventDefaultsBody),
    );
    expect(body.state.status, isNot(HostEventDefaultsStatus.loading));
    expect(body.marketCurrency, 'NPR');
    expect(body.marketTimeZone, 'Asia/Kathmandu');
  });

  testWidgets('an unreadable organizer leaves the defaults editable in the '
      "catalog's currency", (tester) async {
    await pumpOrganizerScreen(
      tester,
      Stream<Organizer>.error(StateError('offline')),
    );
    await _settle(tester);
    final body = tester.widget<HostEventDefaultsBody>(
      find.byType(HostEventDefaultsBody),
    );
    expect(body.state.status, isNot(HostEventDefaultsStatus.loading));
    expect(body.marketCurrency, defaultCurrencyCode);
  });
}

/// Lets the journal's preference writes and the save finish between frames.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(flushTestEventQueue);
    await tester.pump();
  }
}

class _Repository extends Fake implements ManagerEventSetupDefaultsRepository {
  _Repository({required this.onUpdate});

  final FutureOr<ManagerEventSetupDefaultsUpdateReceipt> Function(
    int attempt,
    ManagerEventSetupDefaultsUpdateRequest request,
  )
  onUpdate;
  final sent = <Map<String, Object?>>[];

  @override
  Future<ManagerEventSetupDefaultsUpdateReceipt> update(
    ManagerEventSetupDefaultsUpdateRequest request,
  ) async {
    sent.add(request.toJson());
    return onUpdate(sent.length, request);
  }
}
