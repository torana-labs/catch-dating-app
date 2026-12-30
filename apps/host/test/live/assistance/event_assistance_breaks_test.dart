import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_host_app/live/assistance/event_assistance_breaks_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_assistance_participation_repository.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/live/formats_fixtures.dart';

EventAttendee _guest(
  String id,
  String name, {
  EventAttendeeStatus status = EventAttendeeStatus.checkedIn,
}) => EventAttendee(
  id: id,
  eventId: crawlEvent.id,
  organizerId: crawlEvent.organizerId,
  displayName: name,
  searchName: name.toLowerCase(),
  source: EventAttendeeSource.hostImport,
  status: status,
  createdAt: DateTime(2026, 12),
  updatedAt: DateTime(2026, 12),
);

/// Keeps each guest's state as the server would.
class _Repository extends Fake
    implements EventAssistanceParticipationRepository {
  final states = <String, EventAssistanceParticipation>{};
  final sent = <EventAssistanceParticipationChange>[];
  final asked = <List<String>>[];
  Object? failure;
  Object? awayFailure;
  bool canChange = true;

  EventAssistanceParticipationResult _answer(
    EventAssistanceGuestScope scope, {
    EventAssistanceParticipationChange? change,
  }) {
    final state = states[scope.attendeeId];
    final revision = sent
        .where((c) => c.snapshot.scope == scope)
        .map((c) => c.snapshot.revision + 1)
        .fold(0, (a, b) => a > b ? a : b);
    return EventAssistanceParticipationResult.fromCallableData({
      'outcome': change == null ? 'read' : 'applied',
      'operationRevision': change == null ? null : change.snapshot.revision + 1,
      'view': {
        'context': scope.context,
        'attendeeId': scope.attendeeId,
        'serverTime': 1788790000000,
        'sourceHash': 'a' * 64,
        'freshness': state == null ? 'uninitialized' : 'current',
        'revision': revision,
        'episodeId': state == null ? null : 'episode:one',
        'participation': state?.toJson(),
        'canChange': canChange,
        'checkedIn': true,
        'resumeUnits': [
          for (final stop in crawlEvent.itinerary)
            {'unitId': 'itinerary:${stop.id}', 'label': stop.title},
        ],
      },
    }, expectedScope: scope);
  }

  @override
  Future<EventAssistanceParticipationView> fetch(
    EventAssistanceGuestScope scope,
  ) async => _answer(scope).view;

  @override
  Future<EventAssistanceParticipationResult> apply(
    EventAssistanceParticipationChange change,
  ) async {
    if (failure case final error?) {
      sent.add(change);
      failure = null;
      throw error;
    }
    if (!sent.contains(change)) sent.add(change);
    states[change.snapshot.scope.attendeeId] = change.participation;
    return _answer(change.snapshot.scope, change: change);
  }

  @override
  Future<Map<String, EventAssistanceParticipation>> fetchAway({
    required String organizerId,
    required String eventId,
    required List<String> attendeeIds,
  }) async {
    asked.add(attendeeIds);
    if (awayFailure case final error?) throw error;
    return {
      for (final MapEntry(:key, :value) in states.entries)
        if (value is! EventParticipationActive) key: value,
    };
  }
}

Future<_Repository> _pump(
  WidgetTester tester, {
  _Repository? repository,
  Stream<List<EventAttendee>>? guests,
  bool settle = true,
  double textScale = 1,
  Size size = const Size(390, 1400),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = repository ?? _Repository();
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        eventAssistanceParticipationRepositoryProvider.overrideWithValue(repo),
        watchEventAttendeesProvider(crawlEvent.id).overrideWith(
          (ref) =>
              guests ??
              Stream.value([
                _guest('guest-1', 'Tara Menon'),
                _guest('guest-2', 'Rhea Kapoor'),
                _guest(
                  'guest-3',
                  'Not Here Yet',
                  status: EventAttendeeStatus.registered,
                ),
              ]),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.dark,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Consumer(
              builder: (_, ref, _) => EventAssistanceBreaksSection(
                event: crawlEvent,
                attendees: ref.watch(
                  watchEventAttendeesProvider(crawlEvent.id),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
  if (settle) {
    await pumpFeatureUi(tester);
  } else {
    // An outline keeps moving while the guests load.
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
  }
  return repo;
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(target);
  await tester.tap(target);
  await pumpFeatureUi(tester);
}

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('a guest on a break is listed with their stop, and coming back '
      'takes them off the list', (tester) async {
    final repository = _Repository()
      ..states['guest-1'] = const EventAssistanceParticipation.onBreak(
        resumeAtUnit: 'itinerary:gearbox',
      );
    await _pump(tester, repository: repository);
    // Only guests who are checked in are asked about.
    expect(repository.asked, [
      ['guest-1', 'guest-2'],
    ]);
    expect(find.text('On a break, back at Gearbox Tavern'), findsOneWidget);

    await _tap(tester, 'event-breaks-guest-1');
    await _tap(tester, 'event-break-active');
    await _tap(tester, 'event-break-save');

    expect(
      repository.sent.single.participation,
      isA<EventParticipationActive>(),
    );
    // The sheet closes and the list is read again.
    expect(find.byKey(const ValueKey('event-break-sheet')), findsNothing);
    expect(repository.asked, hasLength(2));
    expect(find.textContaining('On a break, back at'), findsNothing);
  });

  testWidgets('who stepped out not loading leaves every guest markable', (
    tester,
  ) async {
    final repository = _Repository()
      ..states['guest-1'] = const EventAssistanceParticipation.departed()
      ..awayFailure = const PermissionException('No access.');
    await _pump(tester, repository: repository);
    expect(find.text('Nobody has checked in yet'), findsNothing);
    expect(find.text('We couldn’t load who stepped out'), findsOneWidget);

    repository.awayFailure = null;
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(find.text('We couldn’t load who stepped out'), findsNothing);

    await _tap(tester, 'event-breaks-guest-1');
    expect(find.byKey(const ValueKey('event-break-sheet')), findsOneWidget);
  });

  testWidgets('a guest list that is loading or failed is not an empty one', (
    tester,
  ) async {
    await _pump(
      tester,
      guests: StreamController<List<EventAttendee>>().stream,
      settle: false,
    );
    expect(find.text('Nobody has checked in yet'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await _pump(
      tester,
      guests: Stream.error(const PermissionException('No access.')),
    );
    expect(find.text('Nobody has checked in yet'), findsNothing);
    expect(find.text('Try again'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await _pump(tester, guests: Stream.value(const []));
    expect(find.text('Nobody has checked in yet'), findsOneWidget);
  });

  testWidgets('a change with no answer is sent again as the same change', (
    tester,
  ) async {
    final repository = _Repository()
      ..states['guest-1'] = const EventAssistanceParticipation.onBreak()
      ..failure = const NetworkException('unavailable', 'Offline');
    await _pump(tester, repository: repository);
    await _tap(tester, 'event-breaks-guest-1');
    await _tap(tester, 'event-break-departed');
    await _tap(tester, 'event-break-save');
    expect(find.textContaining('couldn’t tell whether'), findsOneWidget);

    await _tap(tester, 'event-break-retry');
    expect(repository.sent.toSet(), hasLength(1));
    expect(find.text('Gone home'), findsOneWidget);
  });

  testWidgets('nothing can be saved before a choice, or once it is closed', (
    tester,
  ) async {
    final repository = _Repository()
      ..states['guest-1'] = const EventAssistanceParticipation.onBreak();
    await _pump(tester, repository: repository);
    await _tap(tester, 'event-breaks-guest-1');
    await _tap(tester, 'event-break-save');
    expect(repository.sent, isEmpty);
    Navigator.of(
      tester.element(find.byKey(const ValueKey('event-break-sheet'))),
    ).pop();
    await pumpFeatureUi(tester);

    repository.canChange = false;
    await tester.pumpWidget(const SizedBox());
    await _pump(tester, repository: repository);
    await _tap(tester, 'event-breaks-guest-1');
    expect(find.byKey(const ValueKey('event-break-save')), findsNothing);
    expect(find.textContaining('only while the event is on'), findsOneWidget);
  });

  testWidgets('the sheet fits a small phone with large text', (tester) async {
    final repository = _Repository()
      ..states['guest-1'] = const EventAssistanceParticipation.onBreak();
    await _pump(
      tester,
      repository: repository,
      textScale: 2,
      size: const Size(320, 700),
    );
    await _tap(tester, 'event-breaks-guest-1');
    await _tap(tester, 'event-break-temporaryBreak');
    expect(tester.takeException(), isNull);
    await _tap(tester, 'event-break-save');
    expect(repository.sent, hasLength(1));
  });
}
