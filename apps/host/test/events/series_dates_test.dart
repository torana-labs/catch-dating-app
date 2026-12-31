import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/event_series_publication.dart';
import 'package:catch_host_app/events/host_events_timeline_controller.dart';
import 'package:catch_host_app/events/series/review_series_dates.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/series_dates_fixtures.dart';

class _Repository extends Fake implements PrivateEventSetupRepository {
  final sent = <List<String>>[];
  final answers = <Map<String, EventSeriesDateOutcome>?>[];

  @override
  Future<Map<String, EventSeriesDateOutcome>> publishSeries({
    required String organizerId,
    required String seriesId,
    required List<String> eventIds,
  }) async {
    sent.add(eventIds);
    return answers.removeAt(0) ?? (throw StateError('offline'));
  }
}

Future<_Repository> _open(
  WidgetTester tester,
  List<Map<String, EventSeriesDateOutcome>?> answers,
) async {
  final repository = _Repository()..answers.addAll(answers);
  tester.view.physicalSize = const Size(390, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        privateEventSetupTimelineRepositoryProvider.overrideWithValue(
          repository,
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => CatchRoot(
            child: CatchScreen(
              body: CatchButton(
                label: 'Open',
                onPressed: () => reviewHostSeriesDates(
                  context,
                  organizerId: 'organizer-1',
                  seriesId: seriesFixtureId,
                  dates: seriesFixtureDates,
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
  return repository;
}

Finder _key(String key) => find.byKey(ValueKey<String>(key));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.tap(_key(key));
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('publishes the dates left on, and says so', (tester) async {
    final repository = await _open(tester, [
      {
        'week-1': EventSeriesDateOutcome.published,
        'week-3': EventSeriesDateOutcome.published,
      },
    ]);
    expect(find.text('Publish 3 dates'), findsOneWidget);
    await _tap(tester, 'host-series-on-week-2');
    expect(repository.sent, isEmpty);
    await _tap(tester, 'host-series-publish');
    expect(repository.sent, [
      ['week-1', 'week-3'],
    ]);
    expect(find.text('2 dates are published'), findsOneWidget);
    expect(find.text('Published'), findsNWidgets(2));
    await _tap(tester, 'host-series-done');
    expect(_key('host-series-done'), findsNothing);
  });

  testWidgets('says why a date is still a draft', (tester) async {
    await _open(tester, [
      {
        'week-1': EventSeriesDateOutcome.published,
        'week-2': EventSeriesDateOutcome.overlaps,
        'week-3': EventSeriesDateOutcome.needsTicketLink,
      },
    ]);
    await _tap(tester, 'host-series-publish');
    expect(find.text('1 date is published'), findsOneWidget);
    expect(find.text('You have another event at that time.'), findsOneWidget);
    expect(find.textContaining('needs its own link'), findsOneWidget);
    // Sending these again would change nothing.
    expect(_key('host-series-retry'), findsNothing);
  });

  testWidgets('dates that did not go through can be sent again', (
    tester,
  ) async {
    final repository = await _open(tester, [
      null,
      {
        for (final date in seriesFixtureDates)
          date.eventId: EventSeriesDateOutcome.alreadyPublished,
      },
    ]);
    await _tap(tester, 'host-series-publish');
    expect(find.text('No dates are published'), findsOneWidget);
    await _tap(tester, 'host-series-retry');
    expect(repository.sent.last, ['week-1', 'week-2', 'week-3']);
    expect(find.text('3 dates are published'), findsOneWidget);
  });

  testWidgets('it cannot publish nothing', (tester) async {
    final repository = await _open(tester, []);
    for (final date in seriesFixtureDates) {
      await _tap(tester, 'host-series-on-${date.eventId}');
    }
    final publish = tester.widget<CatchButton>(_key('host-series-publish'));
    expect(publish.onPressed, isNull);
    expect(repository.sent, isEmpty);
  });
}
