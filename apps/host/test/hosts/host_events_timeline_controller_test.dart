import 'dart:async';

import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/events/presentation/host_events_timeline_controller.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/hosts/host_events_timeline_test_support.dart';

void main() {
  test('a refresh ignores an old in-flight page response', () async {
    final cursor = await timelineEventCursor('old-cursor');
    final obsolete = Completer<TimelinePage>();
    final repository = PagedEventRepository(
      pastSteps: [
        () async => TimelinePage(
          items: [buildEvent(id: 'old')],
          nextCursor: cursor,
          hasMore: true,
        ),
        () => obsolete.future,
        () async =>
            TimelinePage(items: [buildEvent(id: 'fresh')], hasMore: false),
      ],
    );
    final container = timelineContainer(repository);
    final provider = hostEventsTimelineControllerProvider(
      HostEventsTimelineRequest(
        session: container.read(authenticatedSessionProvider).asData?.value,
        organizerId: 'club-1',
        sessionBoundary: DateTime(2026, 9, 4),
      ),
    );
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    await settledTimeline(container, provider);
    final pending = container.read(provider.notifier).loadMorePast();
    container.invalidate(provider);
    await settledTimeline(container, provider);
    obsolete.complete(
      TimelinePage(items: [buildEvent(id: 'obsolete')], hasMore: false),
    );
    await pending;
    expect(container.read(provider).requireValue.pastEvents.map((e) => e.id), [
      'fresh',
    ]);
  });

  test('appends and de-duplicates older pages', () async {
    final boundary = DateTime(2026, 8, 18, 12);
    final pastCursor = await timelineEventCursor('past-cursor');
    final historyOne = buildEvent(
      id: 'history-1',
      startTime: boundary.subtract(const Duration(hours: 2)),
      endTime: boundary.subtract(const Duration(hours: 1)),
    );
    final historyTwo = buildEvent(
      id: 'history-2',
      startTime: boundary.subtract(const Duration(days: 1, hours: 1)),
      endTime: boundary.subtract(const Duration(days: 1)),
    );
    final repository = PagedEventRepository(
      pastSteps: [
        () async => TimelinePage(
          items: [historyOne],
          nextCursor: pastCursor,
          hasMore: true,
        ),
        () async =>
            TimelinePage(items: [historyOne, historyTwo], hasMore: false),
      ],
    );
    final container = timelineContainer(repository);
    final request = HostEventsTimelineRequest(
      session: container.read(authenticatedSessionProvider).asData?.value,
      organizerId: 'club-1',
      sessionBoundary: boundary,
    );
    final provider = hostEventsTimelineControllerProvider(request);
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);

    final initial = await settledTimeline(container, provider);
    expect(initial.pastEvents.map((event) => event.id), ['history-1']);

    await container.read(provider.notifier).loadMorePast();

    final accumulated = container.read(provider).requireValue;
    expect(accumulated.pastEvents.map((event) => event.id), [
      'history-1',
      'history-2',
    ]);
    expect(accumulated.hasMorePast, isFalse);
    expect(repository.pastStartAfterCalls, [null, pastCursor]);
  });

  test(
    'cancelled-only continuation retry preserves every loaded page',
    () async {
      final firstCursor = await timelineEventCursor('cancelled-cursor-1');
      final secondCursor = await timelineEventCursor('cancelled-cursor-2');
      final repository = PagedEventRepository(
        pastSteps: [() async => const TimelinePage(items: [], hasMore: false)],
        cancelledSteps: [
          () async => TimelinePage(
            items: [buildEvent(id: 'c1')],
            nextCursor: firstCursor,
            hasMore: true,
          ),
          () async => TimelinePage(
            items: [buildEvent(id: 'c2')],
            nextCursor: secondCursor,
            hasMore: true,
          ),
          () async => throw StateError('cancelled unavailable'),
          () async =>
              TimelinePage(items: [buildEvent(id: 'c3')], hasMore: false),
        ],
      );
      final container = timelineContainer(repository);
      final provider = hostEventsTimelineControllerProvider(
        HostEventsTimelineRequest(
          session: container.read(authenticatedSessionProvider).asData?.value,
          organizerId: 'club-1',
          sessionBoundary: DateTime(2026),
        ),
      );
      final subscription = container.listen(provider, (_, _) {});
      addTearDown(subscription.close);
      await settledTimeline(container, provider);
      final notifier = container.read(provider.notifier);
      await notifier.loadMorePast();
      await notifier.loadMorePast();
      expect(
        container.read(provider).requireValue.pastError,
        isA<StateError>(),
      );
      await notifier.loadMorePast();
      expect(
        container.read(provider).requireValue.cancelledEvents.map((e) => e.id),
        ['c1', 'c2', 'c3'],
      );
      expect(repository.cancelledStartAfterCalls, [
        null,
        firstCursor,
        secondCursor,
        secondCursor,
      ]);
      expect(repository.pastStartAfterCalls, [null]);
      expect(container.read(provider).requireValue.pastError, isNull);
    },
  );

  test(
    'cancelled bootstrap failure retains successfully loaded published history',
    () async {
      final repository = PagedEventRepository(
        pastSteps: [
          () async =>
              TimelinePage(items: [buildEvent(id: 'past')], hasMore: false),
          () async =>
              TimelinePage(items: [buildEvent(id: 'past')], hasMore: false),
        ],
        cancelledSteps: [
          () async => throw StateError('cancelled unavailable'),
          () async => TimelinePage(
            items: [buildEvent(id: 'cancelled')],
            hasMore: false,
          ),
        ],
      );
      final container = timelineContainer(repository);
      final provider = hostEventsTimelineControllerProvider(
        HostEventsTimelineRequest(
          session: container.read(authenticatedSessionProvider).asData?.value,
          organizerId: 'club-1',
          sessionBoundary: DateTime(2026),
        ),
      );
      final subscription = container.listen(provider, (_, _) {});
      addTearDown(subscription.close);
      final initial = await settledTimeline(container, provider);
      expect(initial.pastEvents.single.id, 'past');
      expect(initial.historyInitialized, isFalse);
      container.invalidate(provider);
      final result = await settledTimeline(container, provider);
      expect(result.pastEvents.map((e) => e.id), ['past']);
      expect(result.cancelledEvents.single.id, 'cancelled');
      expect(result.historyInitialized, isTrue);
      expect(result.pastError, isNull);
    },
  );
}
