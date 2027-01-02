import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/host_event_poster.dart';
import 'package:catch_events/parts/host_event_week_row.dart';
import 'package:catch_events/parts/host_events_event_row.dart';
import 'package:catch_host_app/create/create_event_prefill.dart';
import 'package:catch_host_app/create/edit_event_values.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_host_app/insights/host_insights_controller.dart';
import 'package:catch_host_app/live/matches/matches_decision.dart';
import 'package:catch_host_app/live/matches/widgets/matches_plan_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// An event on an island fourteen hours ahead of London: on Sunday 29 Nov at
/// 1:15 AM there, which is still Saturday on any phone elsewhere.
final _start = DateTime.utc(2026, 11, 28, 11, 15).toLocal();
final _event = buildEvent(
  name: 'Sunrise swim',
  startTime: _start,
  endTime: _start.add(const Duration(hours: 1)),
).copyWith(eventTimezone: 'Pacific/Kiritimati');

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: CatchRoot(child: Material(child: child)),
  ),
);

void main() {
  test('the edit form shows the time there and saves that time', () {
    final draft = editDraftFromEvent(_event, savedAt: _start);
    expect(draft.eventLocalDate, '2026-11-29');
    expect(draft.eventLocalStartTime, '01:15');

    DateTime saved(String time) => EditEventSaveRequest.fromDraft(
      event: _event,
      draft: draft.copyWith(eventLocalStartTime: time),
      scheduleLocked: false,
      policyLocked: false,
    ).nextEvent.startTime;
    expect(saved('01:15'), _start, reason: 'nothing was changed');
    expect(saved('02:45'), _start.add(const Duration(minutes: 90)));
  });

  test('a repeat starts at the same time there', () {
    final repeat = CreateEventPrefill.repeat(event: _event, createdAt: _start);
    expect(repeat.values.selectedStartHour, 1);
    expect(repeat.values.selectedStartMinute, 15);
  });

  test('"tonight" and the report go by the day there', () {
    final state = HostEventsState(
      status: HostEventsStatus.ready,
      upcoming: [_event],
    );
    // Twenty minutes past midnight there, then twenty minutes before it.
    final sameDay = DateTime.utc(2026, 11, 28, 10, 20).toLocal();
    final dayBefore = DateTime.utc(2026, 11, 28, 9, 40).toLocal();
    expect(state.tonight(sameDay), hasLength(1));
    expect(state.tonight(dayBefore), isEmpty);
    expect(
      HostEventReportRequest(event: _event, now: _start).query.startDate,
      DateTime(2026, 11, 29).subtract(const Duration(days: 90)),
    );
  });

  testWidgets('the poster and the rows say the day and time there', (
    tester,
  ) async {
    await _pump(
      tester,
      HostEventPoster(
        event: _event,
        now: DateTime.utc(2026, 11, 28, 10, 20).toLocal(),
      ),
    );
    final poster = tester.widget<CatchEventCard>(find.byType(CatchEventCard));
    expect(poster.when, contains('1:15 AM'));
    expect(poster.when, contains('Today'));

    for (final row in [
      HostEventWeekRow(event: _event),
      HostEventsEventRow(event: _event, kind: HostEventsRowKind.coming),
    ]) {
      await _pump(tester, row);
      final shown = tester.widget<CatchEventRow>(find.byType(CatchEventRow));
      expect('${shown.date.day} ${shown.date.date}', 'Sun 29');
      expect(shown.support, contains('1:15 AM'));
    }
  });

  testWidgets('a match is moved on the clock there', (tester) async {
    final board = matchBoard();
    final next = board.upNext.first;
    final there = board.onClock(_event.localTime);
    final nextThere = there.contests.singleWhere((one) => one.id == next.id);
    final from = nextThere.startsAt ?? there.startsAt;
    expect(from.isAtSameMomentAs(next.startsAt ?? board.startsAt), isTrue);
    expect(from.timeZoneOffset, const Duration(hours: 14));

    HostMatchesDecision? decision;
    await _pump(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => decision = await Navigator.of(context).push(
            MaterialPageRoute<HostMatchesDecision>(
              builder: (_) => CatchRoot(
                child: Material(
                  child: HostMatchesPlanSheet(board: there, contest: nextThere),
                ),
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await pumpFeatureUi(tester);
    final field = tester.widget<CatchTimeField>(
      find.byKey(const ValueKey('host-matches-not-before')),
    );
    expect(field.value, TimeOfDay.fromDateTime(from));
    final later = from.add(const Duration(minutes: 20));
    field.onChanged!(TimeOfDay.fromDateTime(later));
    await tester.pump();
    await tester.tap(find.text('Save changes'));
    await pumpFeatureUi(tester);
    final startsAt = (decision! as HostMatchesMoved).startsAt!;
    expect(startsAt.difference(later).inMinutes, 0);
  });
}
