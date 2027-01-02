import 'package:catch_bookings/data/event_entry_repository.dart';
import 'package:catch_bookings/domain/event_entry.dart';
import 'package:catch_kernel/event_entry_kind.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_pages/event/event_entry_controller.dart';
import 'package:catch_pages/event/event_entry_section.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _l10n = AppLocalizationsEn();
const _mine = EventEntryMine(
  entryId: 'team-1',
  name: 'Juniper',
  openPlaces: 1,
  memberNames: ['Asha', 'Rowan'],
);

EventEntryView _view({
  EventEntryKind kind = EventEntryKind.team,
  bool holdsPlace = true,
  bool open = true,
  EventEntryMine? mine,
  EventEntryInvite? invited,
}) => EventEntryView(
  kind: kind,
  holdsPlace: holdsPlace,
  open: open,
  mine: mine,
  invited: invited,
);

class _FakeEntries implements EventEntryRepository {
  final calls = <String>[];
  Object? refusal;

  Future<EventEntryView> _answer(String call, EventEntryView view) async {
    calls.add(call);
    if (refusal case final refusal? when call != 'view') throw refusal;
    return view;
  }

  @override
  Future<EventEntryView> view(String eventId, {String? entryId}) => _answer(
    'view',
    _view(
      invited: entryId == null
          ? null
          : EventEntryInvite(entryId: entryId, name: 'Juniper', openPlaces: 2),
    ),
  );

  @override
  Future<EventEntryView> start(String eventId, {String? name}) =>
      _answer('start $name', _view(mine: _mine));

  @override
  Future<EventEntryView> join(String eventId, String entryId) =>
      _answer('join $entryId', _view(mine: _mine));

  @override
  Future<EventEntryView> leave(String eventId) => _answer('leave', _view());
}

void main() {
  Future<List<String>> show(
    WidgetTester tester,
    EventEntryView? view, {
    bool invited = false,
    bool failed = false,
    Object? error,
    bool shareFailed = false,
    bool pending = false,
  }) async {
    final taps = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: EventEntrySection(
            view: view,
            invited: invited,
            failed: failed,
            pending: pending,
            error: error,
            shareFailed: shareFailed,
            onRetry: () => taps.add('retry'),
            onStart: () => taps.add('start'),
            onJoin: (id) => taps.add('join $id'),
            onLeave: () => taps.add('leave'),
            onShare: (_, mine) => taps.add('share ${mine.entryId}'),
          ),
        ),
      ),
    );
    pending ? await tester.pump() : await pumpFeatureUi(tester);
    return taps;
  }

  testWidgets('says nothing where nobody can come as a team', (tester) async {
    await show(tester, _view(kind: EventEntryKind.person));
    expect(find.byType(CatchSection), findsNothing);
    // Nobody asked about a team, so a failed read stays quiet too.
    await show(tester, null, failed: true);
    expect(find.byType(CatchSection), findsNothing);
  });

  testWidgets('while leaving is on its way, only Leave changes', (
    tester,
  ) async {
    final taps = await show(tester, _view(mine: _mine));
    await tester.tap(find.text('Leave'));
    expect(taps, ['leave']);
    await show(tester, _view(mine: _mine), pending: true);
    CatchRowEndAction? leave() =>
        tester.widget<CatchFactRow>(find.byType(CatchFactRow)).action;
    expect(leave()!.onPressed, isNull);
    expect(
      tester.widget<CatchLinkRow>(find.byType(CatchLinkRow)).onTap,
      isNotNull,
    );
  });

  testWidgets('a team can’t be started while joining one is saved', (
    tester,
  ) async {
    final invited = _view(
      invited: const EventEntryInvite(
        entryId: 'team-1',
        name: 'Juniper',
        openPlaces: 2,
      ),
    );
    final taps = await show(tester, invited);
    await tester.tap(find.text(_l10n.eventEntryJoin));
    expect(taps, hasLength(1));
    final more = await show(tester, invited, pending: true);
    final start = tester.widget<CatchLinkRow>(
      find.widgetWithText(CatchLinkRow, _l10n.eventEntryTeamStart),
    );
    expect(start.onTap, isNull);
    expect(start.busy, isFalse);
    expect(more, isEmpty);
  });

  testWidgets('a change that failed says so over the team', (tester) async {
    await show(tester, _view(mine: _mine), error: StateError('offline'));
    expect(
      tester.getBottomLeft(find.byType(CatchNotice)).dy,
      lessThan(tester.getTopLeft(find.text(_mine.name)).dy),
    );
  });

  testWidgets('a share that failed says so over Share', (tester) async {
    await show(tester, _view(mine: _mine), shareFailed: true);
    final notice = tester.getRect(find.byType(CatchNotice));
    expect(
      notice.top,
      greaterThan(tester.getTopLeft(find.text(_mine.name)).dy),
    );
    expect(
      notice.bottom,
      lessThanOrEqualTo(tester.getTopLeft(find.text(_l10n.eventEntryShare)).dy),
    );
  });

  testWidgets('an invited guest joins, and coming alone needs nothing', (
    tester,
  ) async {
    final taps = await show(
      tester,
      _view(
        invited: const EventEntryInvite(
          entryId: 'team-1',
          name: 'Juniper',
          openPlaces: 1,
        ),
      ),
      invited: true,
    );
    expect(find.text(_l10n.eventEntryInvited(places: 1)), findsOneWidget);
    expect(find.text(_l10n.eventEntryTeamAlone), findsOneWidget);
    await tester.tap(find.text(_l10n.eventEntryJoin));
    expect(taps, ['join team-1']);
  });

  testWidgets('an invited guest without a place books first', (tester) async {
    await show(
      tester,
      _view(
        holdsPlace: false,
        invited: const EventEntryInvite(
          entryId: 'team-1',
          name: 'Juniper',
          openPlaces: 1,
        ),
      ),
      invited: true,
    );
    expect(find.text(_l10n.eventEntryInvitedFirst), findsOneWidget);
    expect(find.text(_l10n.eventEntryJoin), findsNothing);
  });

  testWidgets('a guest sees who is in their team, shares it and leaves', (
    tester,
  ) async {
    final taps = await show(tester, _view(mine: _mine));
    expect(find.text('Asha, Rowan'), findsOneWidget);
    await tester.tap(find.text(_l10n.eventEntryShare));
    await tester.tap(find.text(_l10n.eventEntryLeave));
    expect(taps, ['share team-1', 'leave']);
  });

  testWidgets('once the event starts nothing can change', (tester) async {
    await show(tester, _view(mine: _mine, open: false));
    expect(find.text('Juniper'), findsOneWidget);
    expect(find.text(_l10n.eventEntryShare), findsNothing);
    expect(find.text(_l10n.eventEntryLeave), findsNothing);
    await show(tester, _view(open: false));
    expect(find.text(_l10n.eventEntryTeamClosedBody), findsOneWidget);
  });

  testWidgets('a full, gone or unread invitation says so', (tester) async {
    await show(tester, _view(), invited: true);
    expect(find.text(_l10n.eventEntryGoneTitle), findsOneWidget);
    await show(
      tester,
      _view(
        invited: const EventEntryInvite(
          entryId: 'team-1',
          name: 'Juniper',
          openPlaces: 0,
        ),
      ),
      invited: true,
    );
    expect(find.text(_l10n.eventEntryFull(name: 'Juniper')), findsOneWidget);
    final taps = await show(tester, null, invited: true, failed: true);
    await tester.tap(find.text(_l10n.eventPageChatRetry));
    expect(taps, ['retry']);
  });

  testWidgets('the name is optional', (tester) async {
    String? name;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => CatchButton(
              label: 'Open',
              onPressed: () async => name = await showEventEntryNameSheet(
                context,
                kind: EventEntryKind.team,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await pumpFeatureUi(tester);
    await tester.tap(
      find.widgetWithText(CatchButton, _l10n.eventEntryTeamStart),
    );
    await pumpFeatureUi(tester);
    expect(name, '');
  });

  test(
    'each change answers with the new state, and a refusal reads again',
    () async {
      final entries = _FakeEntries();
      final container = ProviderContainer(
        overrides: [eventEntryRepositoryProvider.overrideWithValue(entries)],
      );
      addTearDown(container.dispose);
      final provider = eventEntryControllerProvider(
        'event-1',
        booked: true,
        invitedTo: 'team-1',
      );
      final states = container.listen(provider, (_, _) {});
      expect((await container.read(provider.future)).invited?.name, 'Juniper');
      final entry = container.read(provider.notifier);
      await entry.start('  ');
      expect(states.read().value?.mine?.name, 'Juniper');
      await entry.leave();
      expect(states.read().value?.mine, isNull);
      entries.refusal = StateError('full');
      await expectLater(entry.join('team-1'), throwsStateError);
      await container.read(provider.future);
      expect(entries.calls, [
        'view',
        'start null',
        'leave',
        'join team-1',
        'view',
      ]);
    },
  );
}
