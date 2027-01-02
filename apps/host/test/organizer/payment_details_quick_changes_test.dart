import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/manager_event_setup_defaults_repository.dart';
import 'package:catch_events/domain/collection_methods.dart';
import 'package:catch_events/domain/manager_event_setup_preferences.dart';
import 'package:catch_host_app/organizer/payment_details_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/persistence/memory_command_journal_storage.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_test_support/event_setup_views.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/kept_drafts.dart';

const _link = ValueKey<String>('event-defaults-payment-link');
const _payee = ValueKey<String>('event-defaults-payee');
const _instructions = ValueKey<String>('event-defaults-instructions');

const _turnedDown = BackendOperationException(
  code: managerDefaultsChangedCode,
  message: 'The event defaults changed before this save.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'update organizer event defaults',
  ),
);

/// Getting paid, when one detail is changed while another is on its way:
/// nothing the host did is lost, and nobody else's change is undone.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a UPI ID and then a payment link are both saved', (
    tester,
  ) async {
    final server = await _open(tester);
    final held = server.held = Completer<void>();
    await _save(tester, _payee, 'gate.nine@okbank', confirm: 'It’s right');
    await _save(
      tester,
      _link,
      'https://example.com/gate-nine',
      confirm: 'Confirm reusable page',
    );
    // Both stay in their boxes, each with its Save at work.
    expect(find.text('gate.nine@okbank'), findsOneWidget);
    expect(find.text('https://example.com/gate-nine'), findsOneWidget);
    expect(_working(tester), 2);
    expect(server.updates, 0);

    held.complete();
    await _settle(tester);
    expect(server.updates, 2);
    expect(server.methods.localTransfer.payee, 'gate.nine@okbank');
    expect(server.methods.paymentLink.url, 'https://example.com/gate-nine');
    expect(find.text('Save'), findsNothing);
  });

  testWidgets('the second is built on the first when the page’s copy is '
      'behind', (tester) async {
    final server = await _open(tester)
      ..late = true;
    await _save(tester, _payee, 'gate.nine@okbank', confirm: 'It’s right');
    await _save(
      tester,
      _link,
      'https://example.com/gate-nine',
      confirm: 'Confirm reusable page',
    );
    expect(server.updates, 2);
    expect(server.methods.localTransfer.payee, 'gate.nine@okbank');
    expect(server.methods.paymentLink.url, 'https://example.com/gate-nine');
  });

  testWidgets('how guests pay shows at once, and the last tap counts', (
    tester,
  ) async {
    final server = await _open(tester);
    final held = server.held = Completer<void>();
    bool chosen(String key) => tester
        .widget<CatchChoiceRow>(find.byKey(ValueKey<String>(key)))
        .selected;
    Future<void> choose(String key) async {
      await tester.tap(find.byKey(ValueKey<String>(key)));
      await _settle(tester);
      expect(chosen(key), isTrue);
    }

    await choose('host-event-defaults-personalRequest');
    await _save(tester, _instructions, 'Pay at the gate');
    await choose('event-defaults-clear-collection');

    held.complete();
    await _settle(tester);
    expect(server.preferences.collectionPreference, isNull);
    expect(server.preferences.paymentInstructions, 'Pay at the gate');
    expect(server.updates, 2);
  });

  testWidgets('a link taken back while it is on its way is off in the end', (
    tester,
  ) async {
    final server = await _open(tester);
    final held = server.held = Completer<void>();
    await _save(
      tester,
      _link,
      'https://example.com/gate-nine',
      confirm: 'Confirm reusable page',
    );
    await _save(tester, _link, '');
    held.complete();
    await _settle(tester);
    expect(server.methods.paymentLink, PaymentLink.off);
    expect(server.updates, 2);
  });

  testWidgets('a save that was turned down leaves what was typed, and sends '
      'nothing made on top of it', (tester) async {
    final server = await _open(tester);
    final held = server.held = Completer<void>();
    await _save(tester, _payee, 'gate.nine@okbank', confirm: 'It’s right');
    await _save(tester, _instructions, 'Pay at the gate');
    held.completeError(_turnedDown);
    await _settle(tester);
    expect(server.updates, 0);
    expect(find.text('gate.nine@okbank'), findsOneWidget);
    expect(find.text('Pay at the gate'), findsOneWidget);
    expect(find.text('Save'), findsNWidgets(2));
    expect(_working(tester), 0);
  });

  testWidgets('one that was not confirmed goes first, then what waited', (
    tester,
  ) async {
    final server = await _open(tester);
    final held = server.held = Completer<void>();
    await _save(tester, _payee, 'gate.nine@okbank', confirm: 'It’s right');
    await _save(tester, _instructions, 'Pay at the gate');
    held.completeError(StateError('offline'));
    await _settle(tester);
    expect(server.updates, 0);

    server.held = null;
    final retry = find.text('Save it again');
    await ensureCentered(tester, retry);
    await tester.tap(retry);
    await _settle(tester);
    expect(server.methods.localTransfer.payee, 'gate.nine@okbank');
    expect(server.preferences.paymentInstructions, 'Pay at the gate');
    expect(server.updates, 2);
  });

  testWidgets('a co-host’s link saved before the answer came is not undone', (
    tester,
  ) async {
    final server = await _open(tester)
      ..late = true;
    await _save(tester, _payee, 'gate.nine@okbank', confirm: 'It’s right');
    // The answer already counts the co-host's save, which this page hasn't read.
    server.coHostAfterNext = const PaymentLink.on('https://example.com/theirs');
    await _save(tester, _instructions, 'Pay at the gate');
    await _save(tester, _payee, 'gate.ten@okbank', confirm: 'It’s right');
    expect(server.methods.paymentLink.url, 'https://example.com/theirs');
    expect(server.refused, 1);
    expect(find.text('gate.ten@okbank'), findsOneWidget);
  });

  testWidgets('going back waits until what waited is on its way', (
    tester,
  ) async {
    final server = await _open(tester, pushed: true);
    final held = server.held = Completer<void>();
    await _save(tester, _payee, 'gate.nine@okbank', confirm: 'It’s right');
    await tester.tap(
      find.byKey(const ValueKey('host-event-defaults-reusablePage')),
    );
    await tester.pump();
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(OrganizerPaymentDetailsSection), findsOneWidget);

    held.complete();
    await _settle(tester);
    await _settle(tester);
    expect(find.byType(OrganizerPaymentDetailsSection), findsNothing);
    expect(server.methods.localTransfer.payee, 'gate.nine@okbank');
    expect(
      server.preferences.collectionPreference,
      EventCollectionPreference.reusablePage,
    );
  });
}

int _working(WidgetTester tester) => tester
    .widgetList<CatchButton>(
      find.byKey(const ValueKey<String>('payment-detail-save')),
    )
    .where((button) => button.status == CatchButtonStatus.loading)
    .length;

/// Types [text] into the detail [key], taps its Save and, for a new address
/// or link, says it is right.
Future<void> _save(
  WidgetTester tester,
  Key key,
  String text, {
  String? confirm,
}) async {
  final more = find.byKey(const ValueKey<String>('payment-details-all'));
  if (more.evaluate().isNotEmpty) {
    await tester.tap(more);
    await tester.pump();
  }
  final field = find.byKey(key);
  await tester.enterText(
    find.descendant(of: field, matching: find.byType(EditableText)),
    text,
  );
  await tester.pump();
  await tester.tap(
    find.descendant(
      of: field,
      matching: find.byKey(const ValueKey<String>('payment-detail-save')),
    ),
  );
  await _settle(tester);
  if (confirm == null) return;
  await tester.tap(find.text(confirm));
  await _settle(tester);
}

Future<_Server> _open(WidgetTester tester, {bool pushed = false}) async {
  tester.view.physicalSize = const Size(390, 2600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final server = _Server();
  addTearDown(server.close);
  const page = CatchRoot(
    child: CatchScreen(
      body: CatchPageBody.screen(
        child: OrganizerPaymentDetailsSection(organizerId: 'club-1'),
      ),
    ),
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...keptDraftOverrides(MemoryCommandJournalStorage()),
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        managerEventSetupDefaultsViewProvider('club-1').overrideWith(
          (ref) => server.saved.map(
            (read) => managerDefaultsViewOf(read.defaults, read.methods),
          ),
        ),
        managerEventSetupDefaultsRepositoryProvider.overrideWithValue(server),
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
          .push(MaterialPageRoute<void>(builder: (_) => page)),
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

typedef _Read = ({
  ManagerEventSetupDefaults defaults,
  OrganizerCollectionMethods methods,
});

/// A server that turns a save down unless it is made from the newest
/// defaults, as the real one does, and sends the result to its listeners.
class _Server extends Fake implements ManagerEventSetupDefaultsRepository {
  final _views = StreamController<_Read>.broadcast();
  final _hash = 'a' * 64;
  ManagerEventSetupPreferences preferences =
      const ManagerEventSetupPreferences();
  OrganizerCollectionMethods methods = OrganizerCollectionMethods.allOff;
  int updates = 0;
  int refused = 0;
  int _revision = 0;

  /// Holds each answer until it completes.
  Completer<void>? held;

  /// The listeners hear nothing of a save.
  bool late = false;

  /// A co-host's link, saved between the next save and its answer.
  PaymentLink? coHostAfterNext;

  ManagerEventSetupDefaults get _defaults => ManagerEventSetupDefaults(
    organizerId: 'club-1',
    cityId: null,
    marketId: null,
    timezone: null,
    organizerDefaultsRevision: null,
    basicsReviewedHash: _hash,
    preferencesRevision: _revision,
    preferences: preferences,
    preferencesHash: _hash,
    reviewedDefaultsHash: _hash,
  );

  _Read get _current => (defaults: _defaults, methods: methods);

  Stream<_Read> get saved async* {
    yield _current;
    yield* _views.stream;
  }

  Future<void> close() => _views.close();

  @override
  Future<ManagerEventSetupDefaultsUpdateReceipt> update(
    ManagerEventSetupDefaultsUpdateRequest request,
  ) async {
    await held?.future;
    if (request.expectedRevision != _revision) {
      refused++;
      throw _turnedDown;
    }
    updates++;
    final applied = ++_revision;
    final changes = {...request.changes};
    if (changes.remove('collectionMethods') case {'value': final value?}) {
      methods = OrganizerCollectionMethods.fromJson(value);
    }
    preferences = ManagerEventSetupPreferences.fromSparseJson({
      ...preferences.toSparseJson()
        ..removeWhere((key, _) => changes.containsKey(key)),
      for (final MapEntry(:key, :value) in changes.entries)
        if (value case {'mode': 'set', 'value': final Object set}) key: set,
    });
    if (coHostAfterNext case final link?) {
      methods = methods.withPaymentLink(link);
      _revision++;
      coHostAfterNext = null;
    }
    if (!late) _views.add(_current);
    return ManagerEventSetupDefaultsUpdateReceipt(
      appliedRevision: applied,
      current: _defaults,
      replayed: false,
    );
  }
}
