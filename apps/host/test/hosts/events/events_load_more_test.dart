import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/events_controller.dart';
import 'package:catch_host_app/events/events_screen.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_host_app/events/presentation/host_events_timeline_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/hosts/events/events_fixtures.dart';
import '../../support/hosts/host_events_timeline_test_support.dart';

/// Past lists one page of events and reads the older ones when asked. The
/// screen runs on its real controllers here; only the repository is faked.
void main() {
  final organizer = HostOperationsFixtures.primaryOrganizer;
  final uid = organizer.hostUserId!;
  final request = HostEventsRequest(organizerId: organizer.id, now: eventsNow);

  Event past(String id, String name, int daysAgo) {
    final start = eventsNow.subtract(Duration(days: daysAgo));
    return buildEvent(
      id: id,
      organizerId: organizer.id,
      name: name,
      startTime: start,
      endTime: start.add(const Duration(hours: 2)),
    );
  }

  final recent = past('recent', 'Sunday Social Run', 2);
  final older = past('older', 'Monsoon Quiz Night', 200);
  final olderCancelled = past('older-cancelled', 'Rooftop Supper', 210);

  setUpAll(loadCatchTestFonts);

  Future<PagedEventRepository> pump(
    WidgetTester tester, {
    required List<TimelinePageStep> olderPast,
    List<TimelinePageStep> olderCancelledSteps = const [],
    Size size = const Size(390, 1240),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final cursor = (await tester.runAsync(() => timelineEventCursor('page')))!;
    final repository = PagedEventRepository(
      activeSteps: [() async => const TimelinePage(items: [], hasMore: false)],
      pastSteps: [
        () async =>
            TimelinePage(items: [recent], hasMore: true, nextCursor: cursor),
        ...olderPast,
      ],
      cancelledSteps: [
        () async => TimelinePage(
          items: const [],
          hasMore: olderCancelledSteps.isNotEmpty,
          nextCursor: cursor,
        ),
        ...olderCancelledSteps,
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWithValue(AsyncData(uid)),
          hostOperableOrganizersProvider(
            uid,
          ).overrideWithValue(AsyncData([organizer])),
          eventRepositoryProvider.overrideWithValue(repository),
          watchActiveEventsForOrganizerProvider(
            ActiveOrganizerEventsQuery(
              organizerId: organizer.id,
              day: request.day,
            ),
          ).overrideWith((ref) => Stream.value(const <Event>[])),
          hostEventDraftsProvider(organizer.id, request.day).overrideWith(
            (ref) => Stream.value(
              const HostEventDraftWindow(events: [], hasMore: false),
            ),
          ),
          hostEventsProgramsProvider(organizer.id).overrideWithValue(const []),
        ],
        child: MaterialApp(
          theme: CatchTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
          home: HostEventsTabScreen(view: HostEventsView.past, now: eventsNow),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    return repository;
  }

  // By its label, which the button keeps while it shows a spinner.
  final loadMore = find.byWidgetPredicate(
    (widget) => widget is CatchButton && widget.label == 'Load more events',
  );

  testWidgets('Load more events reads the older past and cancelled events', (
    tester,
  ) async {
    final page = Completer<TimelinePage>();
    final repository = await pump(
      tester,
      olderPast: [() => page.future],
      olderCancelledSteps: [
        () async => TimelinePage(items: [olderCancelled], hasMore: false),
      ],
    );
    expect(find.text('Sunday Social Run'), findsOneWidget);
    expect(find.text('Monsoon Quiz Night'), findsNothing);

    await tester.tap(loadMore);
    await tester.pump();
    final button = tester.widget<CatchButton>(loadMore);
    expect(button.status, CatchButtonStatus.loading);
    expect(button.onPressed, isNull);
    // The events already listed stay, and the list is not loading again.
    expect(find.text('Sunday Social Run'), findsOneWidget);
    expect(find.text('Still loading'), findsNothing);

    page.complete(TimelinePage(items: [older], hasMore: false));
    await pumpFeatureUi(tester);
    expect(find.text('Sunday Social Run'), findsOneWidget);
    expect(find.text('Monsoon Quiz Night'), findsOneWidget);
    expect(find.text('Rooftop Supper'), findsOneWidget);
    expect(repository.pastStartAfterCalls.last, isNotNull);
    expect(loadMore, findsNothing, reason: 'nothing older is left');
  });

  testWidgets('a failed page keeps the list and can be tried again', (
    tester,
  ) async {
    await pump(
      tester,
      olderPast: [
        () async => throw StateError('offline'),
        () async => TimelinePage(items: [older], hasMore: false),
      ],
    );
    await tester.tap(loadMore);
    await pumpFeatureUi(tester);
    expect(find.text('More could not be loaded.'), findsOneWidget);
    expect(find.text('Sunday Social Run'), findsOneWidget);

    // One retry: the page's own, not the one that starts the list again.
    await tester.tap(find.text('Try again'));
    await pumpFeatureUi(tester);
    expect(find.text('More could not be loaded.'), findsNothing);
    expect(find.text('Sunday Social Run'), findsOneWidget);
    expect(find.text('Monsoon Quiz Night'), findsOneWidget);
  });

  testWidgets('the button and the failure read whole at double text size', (
    tester,
  ) async {
    await pump(
      tester,
      olderPast: [() async => throw StateError('offline')],
      size: const Size(320, 1600),
      textScale: 2,
    );
    await tester.tap(loadMore);
    await pumpFeatureUi(tester);
    for (final text in [
      'Load more events',
      'More could not be loaded.',
      'Try again',
    ]) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: find.text(text), matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse, reason: text);
      expect(paragraph.textScaler.scale(10), greaterThan(10), reason: text);
    }
    expect(tester.takeException(), isNull);
  });
}
