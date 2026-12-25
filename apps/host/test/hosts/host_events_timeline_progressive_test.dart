import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/hosts/host_events_timeline_test_support.dart';

void main() {
  test(
    'duplicate history continuations share the exact failed retry cursor',
    () async {
      final cursor = await timelineEventCursor('history-cursor');
      final response = Completer<TimelinePage>();
      final repository = PagedEventRepository(
        pastSteps: [
          () async => TimelinePage(
            items: [buildEvent(id: 'old')],
            nextCursor: cursor,
            hasMore: true,
          ),
          () => response.future,
          () async =>
              TimelinePage(items: [buildEvent(id: 'next')], hasMore: false),
        ],
      );
      final container = timelineContainer(repository);
      final provider = timelineProvider(container);
      final subscription = container.listen(provider, (_, _) {});
      addTearDown(subscription.close);
      await settledTimeline(container, provider);
      final notifier = container.read(provider.notifier);
      final continuation = notifier.loadMorePast();
      await notifier.loadMorePast();
      expect(repository.pastStartAfterCalls, [null, cursor]);
      response.completeError(StateError('history continuation'));
      await continuation;
      await notifier.loadMorePast();
      expect(repository.pastStartAfterCalls, [null, cursor, cursor]);
      expect(
        container.read(provider).requireValue.pastEvents.map((e) => e.id),
        ['old', 'next'],
      );
    },
  );

  for (final failedSource in <TimelineSource?>[
    null,
    TimelineSource.past,
    TimelineSource.cancelled,
  ]) {
    test('refresh keeps the events listed, replaces what it reads and '
        'recovers after $failedSource', () async {
      final old = PendingTimelineReads('old');
      final fresh = PendingTimelineReads('fresh');
      final retry = PendingTimelineReads('retry');
      final repository = timelineRepositoryFor([old, fresh, retry]);
      final container = timelineContainer(repository);
      final provider = timelineProvider(container);
      final subscription = container.listen(provider, (_, _) {});
      addTearDown(subscription.close);
      old.completeHistory();
      await settledTimeline(container, provider);
      container.invalidate(provider);
      final refreshing = await container.read(provider.future);
      expect(refreshing.pastEvents.single.id, 'old-past');
      expect(refreshing.cancelledEvents.single.id, 'old-cancelled');
      expect(refreshing.loadingMorePast, isTrue);
      fresh.completeHistory(
        failure: failedSource,
        error: StateError('refresh failed'),
      );
      final refreshed = await settledTimeline(container, provider);
      expect(
        refreshed.pastEvents.single.id,
        failedSource == TimelineSource.past ? 'old-past' : 'fresh-past',
      );
      expect(
        refreshed.cancelledEvents.single.id,
        failedSource == TimelineSource.cancelled
            ? 'old-cancelled'
            : 'fresh-cancelled',
      );
      if (failedSource != null) {
        expect(refreshed.pastError, isA<StateError>());
        container.invalidate(provider);
        retry.completeHistory();
        final retried = await settledTimeline(container, provider);
        expect(retried.pastEvents.single.id, 'retry-past');
        expect(retried.cancelledEvents.single.id, 'retry-cancelled');
        expect(retried.historyInitialized, isTrue);
        expect(retried.pastError, isNull);
        expect(repository.pastStartAfterCalls, [null, null, null]);
        expect(repository.cancelledStartAfterCalls, [null, null, null]);
      }
    });
  }

  test(
    'retained old notifier cannot issue reads after session switch',
    () async {
      final cursor = await timelineEventCursor('older');
      final repository = PagedEventRepository(
        pastSteps: [
          () async => TimelinePage(
            items: [buildEvent(id: 'old')],
            nextCursor: cursor,
            hasMore: true,
          ),
        ],
      );
      final container = timelineContainer(repository);
      final provider = timelineProvider(container);
      final subscription = container.listen(provider, (_, _) {});
      addTearDown(subscription.close);
      await settledTimeline(container, provider);
      final notifier = container.read(provider.notifier);
      container.updateOverrides([
        uidProvider.overrideWithValue(const AsyncData('account-b')),
        eventRepositoryProvider.overrideWithValue(repository),
      ]);
      await notifier.loadMorePast();
      expect(repository.pastStartAfterCalls, [null]);
      expect(repository.cancelledStartAfterCalls, [null]);
    },
  );

  for (final transition in ['refresh', 'account', 'dispose']) {
    for (final oldFails in [false, true]) {
      test('continuation stops after $transition fails=$oldFails', () async {
        final cursor = await timelineEventCursor('old-past-cursor');
        final pending = Completer<TimelinePage>();
        final fresh = PendingTimelineReads('fresh');
        final repository = PagedEventRepository(
          pastSteps: [
            () async => TimelinePage(
              items: [buildEvent(id: 'old-past')],
              nextCursor: cursor,
              hasMore: true,
            ),
            () => pending.future,
            () => fresh.past.future,
          ],
          cancelledSteps: [
            () async => const TimelinePage(items: [], hasMore: false),
            () => fresh.cancelled.future,
          ],
        );
        final container = timelineContainer(repository);
        var provider = timelineProvider(container);
        var subscription = container.listen(provider, (_, _) {});
        addTearDown(() => subscription.close());
        await settledTimeline(container, provider);
        final continuation = container.read(provider.notifier).loadMorePast();
        if (transition == 'dispose') {
          subscription.close();
          await container.pump();
        } else {
          if (transition == 'account') {
            container.updateOverrides([
              uidProvider.overrideWithValue(const AsyncData('account-b')),
              eventRepositoryProvider.overrideWithValue(repository),
            ]);
            provider = timelineProvider(container);
            subscription.close();
            subscription = container.listen(provider, (_, _) {});
          } else {
            container.invalidate(provider);
          }
          fresh.completeHistory();
          await settledTimeline(container, provider);
        }
        completeTimelineRead(
          pending,
          TimelinePage(items: [buildEvent(id: 'obsolete')], hasMore: false),
          oldFails ? StateError('obsolete') : null,
        );
        await continuation;
        if (transition != 'dispose') {
          final result = container.read(provider).requireValue;
          expect(result.pastEvents.single.id, 'fresh-past');
          expect(result.pastError, isNull);
        }
      });
    }
  }

  test('nothing more is read until the first pages have answered', () async {
    final reads = PendingTimelineReads('initial');
    final repository = timelineRepositoryFor([reads]);
    final container = timelineContainer(repository);
    final provider = timelineProvider(container);
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    // Both reads start before any answer is available.
    expect(repository.pastStartAfterCalls, [null]);
    expect(repository.cancelledStartAfterCalls, [null]);
    final waiting = await container.read(provider.future);
    expect(waiting.pastEvents, isEmpty);
    expect(waiting.loadingMorePast, isTrue);
    expect(waiting.historyInitialized, isFalse);
    expect(waiting.canLoadMorePast, isFalse);
    await container.read(provider.notifier).loadMorePast();
    expect(repository.pastStartAfterCalls, [null]);
    reads.completeHistory();
    final result = await settledTimeline(container, provider);
    expect(result.pastEvents.single.id, 'initial-past');
    expect(result.cancelledEvents.single.id, 'initial-cancelled');
    expect(result.loadingMorePast, isFalse);
    expect(result.historyInitialized, isTrue);
  });

  for (final source in TimelineSource.values) {
    test('an initial $source failure keeps the other events', () async {
      final reads = PendingTimelineReads('initial');
      final error = StateError(source.name);
      final container = timelineContainer(timelineRepositoryFor([reads]));
      final provider = timelineProvider(container);
      final subscription = container.listen(provider, (_, _) {});
      addTearDown(subscription.close);
      reads.completeHistory(failure: source, error: error);
      final data = await settledTimeline(container, provider);
      expect(data.pastError, same(error));
      expect(data.historyInitialized, isFalse);
      expect(
        [...data.pastEvents, ...data.cancelledEvents].map((event) => event.id),
        [
          if (source == TimelineSource.cancelled)
            'initial-past'
          else
            'initial-cancelled',
        ],
      );
    });
  }

  test('when both fail, the past failure is reported', () async {
    final reads = PendingTimelineReads('initial');
    final container = timelineContainer(timelineRepositoryFor([reads]));
    final provider = timelineProvider(container);
    final subscription = container.listen(provider, (_, _) {});
    addTearDown(subscription.close);
    final failures = {
      for (final source in TimelineSource.values)
        source: StateError(source.name),
    };
    // Cancelled answers first, so response timing cannot choose the error.
    reads.completeHistory(failures: failures, reverse: true);
    final data = await settledTimeline(container, provider);
    expect(data.pastError, same(failures[TimelineSource.past]));
  });

  for (final transition in [
    'refresh',
    'account',
    'signout',
    'reopen',
    'organizer',
  ]) {
    for (final oldFails in [false, true]) {
      test('late history is fenced: $transition fails=$oldFails', () async {
        final old = PendingTimelineReads('old');
        final fresh = PendingTimelineReads('fresh');
        final repository = timelineRepositoryFor([old, fresh]);
        final container = timelineContainer(repository);
        var provider = timelineProvider(container);
        var subscription = container.listen(provider, (_, _) {});
        addTearDown(() => subscription.close());
        await container.read(provider.future);
        if (transition == 'refresh') {
          container.invalidate(provider);
        } else if (transition == 'account' || transition == 'signout') {
          container.updateOverrides([
            uidProvider.overrideWithValue(
              AsyncData<String?>(transition == 'signout' ? null : 'account-b'),
            ),
            eventRepositoryProvider.overrideWithValue(repository),
          ]);
          await container.pump();
          provider = timelineProvider(container);
          subscription.close();
          subscription = container.listen(provider, (_, _) {});
          await container.pump();
          if (transition == 'signout') {
            expect(container.read(provider).hasError, isTrue);
            expect(container.read(provider).hasValue, isFalse);
            expect(repository.pastStartAfterCalls, hasLength(1));
            container.updateOverrides([
              uidProvider.overrideWithValue(const AsyncData('account-a')),
              eventRepositoryProvider.overrideWithValue(repository),
            ]);
            provider = timelineProvider(container);
            subscription.close();
            subscription = container.listen(provider, (_, _) {});
          }
        } else {
          subscription.close();
          await container.pump();
          if (transition == 'organizer') {
            provider = timelineProvider(container, 'club-2');
          }
          subscription = container.listen(provider, (_, _) {});
        }
        // The old account's rows never show while new reads are open.
        expect(
          container.read(provider).value?.pastEvents ?? const <Object>[],
          isEmpty,
        );
        fresh.completeHistory();
        final result = await settledTimeline(container, provider);
        expect(result.pastEvents.single.id, 'fresh-past');
        // Old history finishes only after the replacement is fully usable.
        old.completeHistory(
          failures: oldFails
              ? {
                  TimelineSource.past: StateError('old past'),
                  TimelineSource.cancelled: StateError('old cancelled'),
                }
              : const {},
        );
        await flushTimeline();
        final finalState = container.read(provider).requireValue;
        expect(finalState.pastEvents.single.id, 'fresh-past');
        expect(finalState.cancelledEvents.single.id, 'fresh-cancelled');
        expect(finalState.pastError, isNull);
        expect(finalState.pastCursor, isNull);
      });
    }
  }

  test('another account never sees the events already listed', () async {
    final old = PendingTimelineReads('old');
    final repository = timelineRepositoryFor([
      old,
      PendingTimelineReads('fresh'),
    ]);
    final container = timelineContainer(repository);
    var provider = timelineProvider(container);
    var subscription = container.listen(provider, (_, _) {});
    addTearDown(() => subscription.close());
    old.completeHistory();
    await settledTimeline(container, provider);
    container.updateOverrides([
      uidProvider.overrideWithValue(const AsyncData('account-b')),
      eventRepositoryProvider.overrideWithValue(repository),
    ]);
    await container.pump();
    provider = timelineProvider(container);
    subscription.close();
    subscription = container.listen(provider, (_, _) {});
    final waiting = await container.read(provider.future);
    expect(waiting.pastEvents, isEmpty);
    expect(waiting.cancelledEvents, isEmpty);
    expect(waiting.loadingMorePast, isTrue);
  });

  test(
    'auth loading clears rows and starts no reads until authentication resolves',
    () async {
      final old = PendingTimelineReads('old');
      final fresh = PendingTimelineReads('fresh');
      final repository = timelineRepositoryFor([old, fresh]);
      final container = timelineContainer(repository);
      var provider = timelineProvider(container);
      var subscription = container.listen(provider, (_, _) {});
      addTearDown(() => subscription.close());
      old.completeHistory();
      await settledTimeline(container, provider);
      container.updateOverrides([
        uidProvider.overrideWithValue(const AsyncLoading<String?>()),
        eventRepositoryProvider.overrideWithValue(repository),
      ]);
      await container.pump();
      provider = timelineProvider(container);
      subscription.close();
      subscription = container.listen(provider, (_, _) {});
      expect(container.read(provider).isLoading, isTrue);
      expect(container.read(provider).hasValue, isFalse);
      expect(repository.pastStartAfterCalls, hasLength(1));
      container.updateOverrides([
        uidProvider.overrideWithValue(const AsyncData('account-a')),
        eventRepositoryProvider.overrideWithValue(repository),
      ]);
      provider = timelineProvider(container);
      subscription.close();
      subscription = container.listen(provider, (_, _) {});
      fresh.completeHistory();
      expect(
        (await settledTimeline(container, provider)).pastEvents.single.id,
        'fresh-past',
      );
    },
  );
}
