import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_draft_repository.dart';
import 'package:catch_events/data/event_edit_repository.dart';
import 'package:catch_events/data/read_models/host_event_summary_reads.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_events/domain/event_edit.dart';
import 'package:catch_events/domain/private_event_setup_basics.dart';
import 'package:catch_events/domain/private_event_setup_inventory.dart';
import 'package:catch_host_app/events/host_events_timeline_controller.dart';
import 'package:catch_host_app/today/host_today_unfinished_controller.dart';
import 'package:catch_host_app/today/widgets/host_today_unfinished_section.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/schema_contracts/generated/host_attention_policies.g.dart';
import 'package:catch_programmes/data/phone_import_pile_store.dart';
import 'package:catch_programmes/domain/phone_import_draft.dart';
import 'package:catch_programmes/domain/phone_import_pile.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _day = DateTime(2026, 11, 3);
final _organizer = buildOrganizer();

EventDraft _draft(
  String id, {
  String? date,
  String? kind,
  String? eventId,
  DateTime? savedAt,
}) => EventDraft(
  id: id,
  organizerId: _organizer.id,
  savedAt: savedAt ?? _day,
  name: 'Draft $id',
  activityKind: kind,
  eventLocalDate: date,
  eventCreateReceiptEventId: eventId,
);

PrivateEventSetupInventoryItem _saved(
  String id,
  DateTime start, {
  String? seriesId,
}) => PrivateEventSetupInventoryItem(
  seriesId: seriesId,
  eventId: id,
  name: 'Saved $id',
  city: const EventSetupCity(cityId: 'in-mh-mumbai', marketId: 'in-mh-mumbai'),
  localDate: '$start'.substring(0, 10),
  localStartTime: '19:30',
  timezone: 'Asia/Kolkata',
  startTimeMillis: start.millisecondsSinceEpoch,
  setupRevision: 2,
  detailsConfigured: true,
);

PhoneImportPile _pile(
  String program, {
  int left = 42,
  int added = 18,
  String? organizerId,
}) => PhoneImportPile(
  accountId: 'host-1',
  programId: program,
  organizerId: organizerId ?? _organizer.id,
  weddingName: 'Wedding $program',
  savedAt: _day,
  addedIds: {for (var n = 0; n < added; n++) 'added-$n'},
  entries: [
    for (var n = 0; n < left; n++)
      PhoneImportEntry(
        id: 'left-$n',
        displayName: 'Guest $n',
        numbers: const [],
      ),
  ],
);

Future<List<HostTodayUnfinished>> _read({
  Stream<List<EventDraft>> phone = const Stream.empty(),
  Stream<HostEventDraftWindow> saved = const Stream.empty(),
  Stream<List<PhoneImportPile>> piles = const Stream.empty(),
  Stream<Map<String, EventEdit>> edits = const Stream.empty(),
}) async {
  final container = ProviderContainer.test(
    overrides: [
      uidProvider.overrideWith((ref) => Stream.value('host-1')),
      organizerEventDraftsProvider(
        organizerId: _organizer.id,
      ).overrideWith((ref) => phone),
      hostEventDraftsProvider(_organizer.id, _day).overrideWith((ref) => saved),
      phoneImportPilesProvider('host-1').overrideWith((ref) => piles),
      organizerEventEditsProvider(
        organizerId: _organizer.id,
      ).overrideWith((ref) => edits),
    ],
  );
  final provider = hostTodayUnfinishedProvider(
    organizer: _organizer,
    day: _day,
  );
  container.listen(provider, (_, _) {});
  await flushTestEventQueue();
  return container.read(provider);
}

void main() {
  setUpAll(loadCatchTestFonts);

  test('the nearest day comes first and drafts without one last', () async {
    final items = await _read(
      phone: Stream.value([
        _draft('undated'),
        _draft('late', date: '2026-12-05'),
        // The team has this one, so it is listed once, from there.
        _draft('kept', eventId: 'event-1'),
      ]),
      saved: Stream.value(
        HostEventDraftWindow(
          events: [_saved('event-1', DateTime(2026, 11, 20, 19, 30))],
          hasMore: false,
        ),
      ),
    );
    expect(items.map((item) => item.id), [
      'event-event-1',
      'phone-late',
      'phone-undated',
    ]);
  });

  test(
    'the dates of a weekly event are one row, at the first of them',
    () async {
      final items = await _read(
        phone: Stream.value([_draft('between', date: '2026-11-20')]),
        saved: Stream.value(
          HostEventDraftWindow(
            events: [
              _saved('one', DateTime(2026, 11, 17, 19, 30), seriesId: 'weekly'),
              _saved('alone', DateTime(2026, 11, 18, 19, 30)),
              _saved('two', DateTime(2026, 11, 24, 19, 30), seriesId: 'weekly'),
            ],
            hasMore: false,
          ),
        ),
      );
      expect(items.map((item) => item.id), [
        'series-weekly',
        'event-alone',
        'phone-between',
      ]);
      final weekly = items.first as HostTodayWeeklyDates;
      expect(weekly.dates.map((date) => date.eventId), ['one', 'two']);
    },
  );

  test('unpublished changes show until the event is over', () async {
    EventEdit edit(String id, String date) {
      final before = _draft(id, date: date);
      return EventEdit(
        eventId: id,
        organizerId: _organizer.id,
        savedAt: _day,
        before: before,
        after: before.copyWith(description: 'New words', price: '200'),
      );
    }

    final items = await _read(
      phone: Stream.value([_draft('later', date: '2026-11-20')]),
      edits: Stream.value({
        'over': edit('over', '2026-11-02'),
        'tonight': edit('tonight', '2026-11-03'),
      }),
    );
    expect(items.map((item) => item.id), ['edit-tonight', 'phone-later']);
    expect((items.first as HostTodayEventEdit).edit.changed, hasLength(2));
  });

  test('contacts left for this organizer’s weddings lead', () async {
    final items = await _read(
      phone: Stream.value([_draft('dated', date: '2026-11-20')]),
      piles: Stream.value([
        _pile('open'),
        _pile('done', left: 0),
        _pile('elsewhere', organizerId: 'another'),
      ]),
    );
    expect(items.map((item) => item.id), ['contacts-open', 'phone-dated']);
  });

  test('a phone draft counts what is still to set', () async {
    final items = await _read(
      phone: Stream.value([
        _draft('quiz', date: '2026-11-20', kind: 'pubQuiz'),
        _draft('run', kind: 'socialRun'),
      ]),
    );
    final [quiz, run] = items.cast<HostTodayPhoneDraft>();
    // A start, a place and a price.
    expect((quiz.left, quiz.total), (3, 6));
    // Those, a date, and a run's distance and pace.
    expect((run.left, run.total), (6, 8));
  });

  test('everything left unfinished is work the host can pick up', () {
    for (final kind in const [
      HostAttentionKind.eventDraft,
      HostAttentionKind.weeklyDrafts,
      HostAttentionKind.eventChanges,
      HostAttentionKind.weddingContacts,
    ]) {
      expect(kind.level, HostAttentionLevel.pickUp, reason: kind.name);
    }
  });

  test('drafts that cannot be read leave the others', () async {
    final items = await _read(
      phone: Stream.value([_draft('here')]),
      saved: Stream.error(StateError('offline')),
    );
    expect(items.single.id, 'phone-here');
  });

  group('the section', () {
    Future<(List<HostTodayUnfinished>, List<String>)> pump(
      WidgetTester tester,
      List<HostTodayUnfinished> items, {
      double width = 390,
      double textScale = 1,
    }) async {
      tester.view.physicalSize = Size(width, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final opened = <HostTodayUnfinished>[];
      final all = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: CatchRoot(
            child: CatchScreen(
              body: CatchPageBody(
                child: HostTodayUnfinishedSection(
                  items: items,
                  onOpen: opened.add,
                  onOpenConnection: (_) {},
                  onViewAll: () => all.add('all'),
                ),
              ),
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      return (opened, all);
    }

    HostTodayPhoneDraft phone(String id, {int left = 3}) => HostTodayPhoneDraft(
      draft: _draft(id, date: '2026-11-20'),
      left: left,
      total: 6,
    );

    testWidgets('each row says what is left and opens its draft', (
      tester,
    ) async {
      final saved = HostTodayEventDraft(_saved('event-1', _day));
      final (opened, _) = await pump(tester, [phone('one'), saved]);
      expect(find.text('Pick up where you left off'), findsOneWidget);
      expect(find.text('3 left'), findsOneWidget);
      expect(find.text('On this device'), findsOneWidget);
      expect(find.textContaining('· ready to publish'), findsOneWidget);
      expect(find.textContaining('All '), findsNothing);
      await tester.tap(find.text('Saved event-1'));
      expect(opened.single, saved);
    });

    testWidgets('past three it links to all of them', (tester) async {
      final (_, all) = await pump(tester, [
        for (final id in ['a', 'b', 'c', 'd', 'e']) phone(id),
      ]);
      expect(find.text('Draft c'), findsOneWidget);
      expect(find.text('Draft d'), findsNothing);
      await tester.tap(find.text('All 5'));
      expect(all, ['all']);
    });

    testWidgets('contacts show beside three drafts, and All counts drafts', (
      tester,
    ) async {
      final contacts = HostTodayPhoneContacts(_pile('open'));
      final (opened, _) = await pump(tester, [
        contacts,
        for (final id in ['a', 'b', 'c', 'd']) phone(id),
      ]);
      expect(find.text('Phone contacts · only on this phone'), findsOneWidget);
      expect(find.text('42 left'), findsOneWidget);
      expect(find.text('Draft c'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('Wedding open')).dx,
        tester.getTopLeft(find.text('Draft c')).dx,
      );
      expect(find.text('All 4'), findsOneWidget);
      await tester.tap(find.text('Wedding open'));
      expect(opened.single, contacts);
    });

    testWidgets('it fits at 320 with double text', (tester) async {
      await pump(tester, [phone('one')], width: 320, textScale: 2);
      expect(tester.takeException(), isNull);
    });
  });
}
