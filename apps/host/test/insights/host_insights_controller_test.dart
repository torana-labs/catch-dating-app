import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_bookings/domain/event_participation_roster.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/insights/host_event_report_state.dart';
import 'package:catch_host_app/insights/host_insights_controller.dart';
import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_insights/data/host_analytics_repository.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/cache/cache_policies.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/today/host_today_fixtures.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';

const _uid = 'host-1';

HostAnalyticsEventRow _row(
  String id, {
  required int booked,
  required num fillRate,
  num rating = 0,
  int revenue = 0,
  int payments = 0,
  int matches = 0,
}) => HostAnalyticsEventRow(
  eventId: id,
  organizerId: 'org-1',
  title: 'Event $id',
  startTime: DateTime(2026, 10, 20, 19),
  status: 'completed',
  bookedCount: booked,
  checkedInCount: booked,
  waitlistedCount: 0,
  fillRate: fillRate,
  checkInRate: 100,
  grossRevenueMinor: revenue,
  currency: 'INR',
  checkoutStartedCount: payments,
  checkoutDropoffCount: 0,
  paymentCompletedCount: payments,
  paymentFailedCount: 0,
  paymentRefundedCount: 0,
  reviewCount: 0,
  averageRating: rating,
  demandCount: 0,
  inviteOpenCount: 0,
  mutualMatchCount: matches,
  chatStartedCount: 0,
  repeatAttendeeCount: 0,
);

HostAnalyticsReport _report({
  List<HostAnalyticsEventRow> topEvents = const [],
}) {
  final source = HostOperationsFixtures.analyticsReport;
  return HostAnalyticsReport(
    generatedAt: DateTime(2026, 10, 30, 12),
    summaryCards: source.summaryCards,
    trend: [
      HostAnalyticsTrendPoint(
        periodStart: DateTime(2026, 10, 20),
        periodEnd: DateTime(2026, 10, 27),
        metrics: const {HostAnalyticsTrendKeys.bookings: 82},
      ),
      HostAnalyticsTrendPoint(
        periodStart: DateTime(2026, 10, 27),
        periodEnd: DateTime(2026, 11, 3),
        metrics: const {HostAnalyticsTrendKeys.bookings: 37},
      ),
    ],
    topEvents: topEvents,
    reviewSummary: source.reviewSummary,
    discoverySummary: const HostAnalyticsDiscoverySummary(
      listingViews: 3412,
      searchAppearances: 318,
      eventViews: 0,
      organizerSaves: 0,
      eventSaves: 0,
      contactClicks: 0,
      claimClicks: 0,
      outboundClicks: 0,
      linkClicks: 1086,
    ),
    dataQuality: const [],
    linkSummary: const HostAnalyticsLinkSummary(
      trafficSources: {
        HostAnalyticsTrafficSource.instagram: 61,
        HostAnalyticsTrafficSource.whatsapp: 22,
      },
    ),
  );
}

final class _FlakyRepository implements HostAnalyticsRepository {
  _FlakyRepository(this.report);

  final HostAnalyticsReport report;
  bool hang = false;

  @override
  Future<HostAnalyticsReport> getHostAnalytics(HostAnalyticsQuery query) =>
      hang ? Completer<HostAnalyticsReport>().future : Future.value(report);
}

final class _QueryRecordingRepository implements HostAnalyticsRepository {
  _QueryRecordingRepository(this.report, {this.error});

  final HostAnalyticsReport report;
  final queries = <HostAnalyticsQuery>[];
  Object? error;

  @override
  Future<HostAnalyticsReport> getHostAnalytics(HostAnalyticsQuery query) async {
    queries.add(query);
    if (error case final error?) throw error;
    return report;
  }
}

ProviderContainer _container(
  HostAnalyticsRepository repository, {
  List<Override> overrides = const [],
  Duration? Function(int retryCount, Object error)? retry,
}) => ProviderContainer.test(
  retry: retry,
  overrides: [
    uidProvider.overrideWith((ref) => Stream.value(_uid)),
    hostAnalyticsRepositoryProvider.overrideWithValue(repository),
    hostAnalyticsDeviceTimezoneProvider.overrideWith(
      (ref) async => 'Asia/Kolkata',
    ),
    ...overrides,
  ],
);

void main() {
  test('Insights shows Came back and Followers after bookings and sales', () {
    final source = _report();
    final report = HostAnalyticsReport(
      generatedAt: source.generatedAt,
      summaryCards: [
        ...source.summaryCards,
        const HostAnalyticsMetricCard(
          id: HostAnalyticsMetricIds.cameBackRate,
          label: 'Came back',
          value: 42,
          previousValue: 35,
          unit: HostAnalyticsMetricUnit.percent,
          status: HostAnalyticsMetricStatus.ready,
        ),
        const HostAnalyticsMetricCard(
          id: HostAnalyticsMetricIds.followers,
          label: 'Followers',
          value: 1204,
          previousValue: 1100,
          unit: HostAnalyticsMetricUnit.count,
          status: HostAnalyticsMetricStatus.ready,
        ),
      ],
      trend: source.trend,
      topEvents: source.topEvents,
      reviewSummary: source.reviewSummary,
      discoverySummary: source.discoverySummary,
      dataQuality: source.dataQuality,
      linkSummary: source.linkSummary,
    );
    final state = hostInsightsStateFor(
      report,
      range: HostInsightsRange.thirtyDays,
      currencyCode: 'INR',
    );
    expect(state.stats.map((stat) => stat.kind), [
      HostInsightsStatKind.bookings,
      HostInsightsStatKind.ticketSales,
      HostInsightsStatKind.cameBack,
      HostInsightsStatKind.followers,
    ]);
    expect(state.stats[2].figure, HostAnalyticsFigure.percent);
    expect(state.stats[2].previousValue, 35);
    expect(state.stats[3].value, 1204);
    expect(state.stats[3].figure, isNull);
  });

  group('hostInsightsController', () {
    const request = HostInsightsRequest(
      organizerId: 'org-1',
      range: HostInsightsRange.thirtyDays,
      cityName: 'Mumbai',
    );

    test('reads the period through the cached report and maps it', () async {
      final repository = _QueryRecordingRepository(
        _report(
          topEvents: [
            _row('half', booked: 10, fillRate: 50, rating: 4.2),
            _row('full', booked: 14, fillRate: 100, rating: 4.9),
            _row('empty', booked: 0, fillRate: 0),
            _row('most', booked: 29, fillRate: 96.67),
          ],
        ),
      );
      final container = _container(repository);
      container.listen(hostInsightsControllerProvider(request), (_, _) {});
      expect(
        container.read(hostInsightsControllerProvider(request)).status,
        HostInsightsStatus.loading,
      );

      await flushTestEventQueue();
      final state = container.read(hostInsightsControllerProvider(request));
      expect(state.status, HostInsightsStatus.content);
      expect(repository.queries.single.rangePreset.wireValue, '30d');
      expect(repository.queries.single.granularity?.wireValue, 'week');
      expect(repository.queries.single.timezone, 'Asia/Kolkata');
      expect(state.stats.map((stat) => stat.kind), [
        HostInsightsStatKind.bookings,
        HostInsightsStatKind.ticketSales,
      ]);
      expect(state.stats.last.currencyCode, 'INR');
      expect(state.bars.map((bar) => bar.value), [82, 37]);
      expect(state.bars.map((bar) => bar.partial), [false, true]);
      expect(state.sources.map((share) => share.source), [
        'instagram',
        'whatsapp',
      ]);
      expect(state.visits, 3412);
      expect(state.linkClicks, 1086);
      expect(state.searchAppearances, 318);
      expect(state.nights.map((night) => night.eventId), [
        'full',
        'most',
        'half',
      ]);
      expect(state.nights.first.capacity, 14);
      expect(state.nights[1].capacity, 30);
      expect(state.nights[1].rating, isNull);
    });

    test('seven days asks for one bar per day', () async {
      final repository = _QueryRecordingRepository(_report());
      const week = HostInsightsRequest(
        organizerId: 'org-1',
        range: HostInsightsRange.sevenDays,
      );
      final container = _container(repository);
      container.listen(hostInsightsControllerProvider(week), (_, _) {});
      await flushTestEventQueue();

      expect(repository.queries.single.rangePreset.wireValue, '7d');
      expect(repository.queries.single.granularity?.wireValue, 'day');
      expect(container.read(hostInsightsControllerProvider(week)).daily, true);
    });

    test('a refresh that fails keeps the report and says how old it is', () {
      fakeAsync((async) {
        final start = DateTime(2026, 11, 3, 9);
        final repository = _FlakyRepository(_report());
        final container = _container(
          repository,
          retry: catchProviderRetry,
          overrides: [
            appClockProvider.overrideWithValue(
              AppClock.custom(() => start.add(async.elapsed)),
            ),
          ],
        );
        final screen = container.listen(
          hostInsightsControllerProvider(request),
          (_, _) {},
        );
        async
          ..flushMicrotasks()
          ..elapse(Duration.zero)
          ..flushMicrotasks();
        var state = container.read(hostInsightsControllerProvider(request));
        expect(state.status, HostInsightsStatus.content);
        expect(state.refreshFailedMinutes, isNull);

        // Six minutes on, past its staleness, the hidden tab comes back and
        // the background refresh hangs past the host reports deadline: the
        // report stays, with its age.
        async.elapse(const Duration(minutes: 6));
        repository.hang = true;
        screen
          ..pause()
          ..resume();
        async
          ..flushMicrotasks()
          ..elapse(CachePolicies.hostReports.refresh)
          ..flushMicrotasks();
        state = container.read(hostInsightsControllerProvider(request));
        expect(state.status, HostInsightsStatus.content);
        expect(state.bars.map((bar) => bar.value), [82, 37]);
        expect(state.refreshFailedMinutes, 6);
      });
    });

    test('a failed report is the screen error', () async {
      final container = _container(
        HostFixtureAnalyticsRepository(error: StateError('report failed')),
      );
      container.listen(hostInsightsControllerProvider(request), (_, _) {});
      await flushTestEventQueue();

      final state = container.read(hostInsightsControllerProvider(request));
      expect(state.status, HostInsightsStatus.error);
      expect(state.error, isA<StateError>());
    });
  });

  group('hostEventReportController', () {
    final event = todayEvent(
      'trivia',
      start: DateTime(2026, 10, 27, 19, 30),
      booked: 24,
    );
    final next = todayEvent('next', start: DateTime(2026, 11, 3, 19, 30));
    final now = DateTime(2026, 10, 27, 23);
    final request = HostEventReportRequest(
      event: event,
      now: now,
      cityName: 'Mumbai',
    );

    EventAttendee attendee(String name) => EventAttendee(
      id: 'a-$name',
      eventId: event.id,
      organizerId: 'org-1',
      displayName: name,
      searchName: name.toLowerCase(),
      source: EventAttendeeSource.catchBooking,
      status: EventAttendeeStatus.registered,
      createdAt: now,
      updatedAt: now,
    );

    Review review(String id, int rating) => Review(
      id: id,
      organizerId: 'org-1',
      eventId: event.id,
      reviewerName: 'Guest $id',
      rating: rating,
      comment: 'Good night',
      createdAt: now,
    );

    List<Override> reads({
      required Stream<EventParticipationRoster> roster,
      List<Event> coming = const [],
      Stream<List<Review>> Function()? reviews,
    }) => [
      watchEventParticipationRosterProvider(
        event.id,
      ).overrideWith((ref) => roster),
      hostEventRosterInsightsProvider(event.id).overrideWith(
        (ref) => Stream.value(
          HostEventRosterInsights(
            eventId: event.id,
            organizerId: 'org-1',
            cutoffAt: event.startTime,
            sourceCoverage: HostRosterInsightCoverage.exact,
            spendCoverage: HostRosterSpendCoverage.catchPaymentsOnly,
            rows: [
              for (var index = 0; index < 4; index++)
                HostEventRosterInsight(
                  attendeeId: 'r$index',
                  contactId: null,
                  availability: HostRosterInsightAvailability.ready,
                  signals: {
                    index < 3
                        ? HostRosterInsightSignal.firstTime
                        : HostRosterInsightSignal.returning,
                  },
                  priorAttendedEventCount: 0,
                  priorExpectedEventCount: 0,
                  priorNoShowCount: 0,
                  lastAttendedAt: null,
                  attendanceRate: null,
                  catchSpend: const [],
                ),
            ],
            computedAt: now,
          ),
        ),
      ),
      watchEventAttendeesProvider(event.id).overrideWith(
        (ref) => Stream.value([
          attendee('Rhea Kapoor'),
          attendee('Kabir Rao'),
          attendee('Ana Dsouza'),
          attendee('Zoya Merchant'),
        ]),
      ),
      watchReviewsForEventProvider(event.id).overrideWith(
        (ref) =>
            reviews?.call() ??
            Stream.value([review('1', 5), review('2', 4), review('3', 5)]),
      ),
      watchActiveEventsForOrganizerProvider(
        ActiveOrganizerEventsQuery(organizerId: 'org-1', day: now),
      ).overrideWith((ref) => Stream.value(coming)),
    ];

    test(
      'composes the roster, reviews, coming events and the report row',
      () async {
        final repository = _QueryRecordingRepository(
          _report(
            topEvents: [
              _row(
                'trivia',
                booked: 24,
                fillRate: 75,
                revenue: 1297400,
                payments: 24,
                matches: 11,
              ),
            ],
          ),
        );
        final container = _container(
          repository,
          overrides: reads(
            roster: Stream.value(
              EventParticipationRoster(
                bookedIds: [for (var i = 0; i < 24; i++) 'b$i'],
                checkedInIds: [for (var i = 0; i < 26; i++) 'c$i'],
                waitlistedIds: const [],
              ),
            ),
            coming: [next, event],
          ),
        );
        container.listen(hostEventReportControllerProvider(request), (_, _) {});
        await flushTestEventQueue();

        final state = container.read(
          hostEventReportControllerProvider(request),
        );
        expect(state.status, HostEventReportStatus.content);
        expect(state.booked, 24);
        expect(state.came, 26);
        expect(state.walkIns, 2);
        expect(state.newFaces, 3);
        expect(state.ticketSalesMinor, 1297400);
        expect(state.payments, 24);
        expect(state.stayInTouch, 11);
        expect(state.rating, closeTo(4.67, 0.01));
        expect(state.ratingCount, 3);
        expect(state.reviews, hasLength(2));
        expect(state.reviewCount, 3);
        expect(state.people, ['Rhea Kapoor', 'Kabir Rao', 'Ana Dsouza']);
        expect(state.nextEvent?.id, 'next');
        expect(state.tonight, isTrue);

        final query = repository.queries.single;
        expect(query.eventId, 'trivia');
        expect(query.rangePreset, HostAnalyticsRangePreset.custom);
        expect(query.startDate, DateTime(2026, 7, 29));
        expect(query.endDate, DateTime(2026, 10, 27));
      },
    );

    test('a report without the event leaves its figures out', () async {
      final container = _container(
        _QueryRecordingRepository(_report()),
        overrides: reads(
          roster: Stream.value(
            const EventParticipationRoster(
              bookedIds: [],
              checkedInIds: [],
              waitlistedIds: [],
            ),
          ),
        ),
      );
      container.listen(hostEventReportControllerProvider(request), (_, _) {});
      await flushTestEventQueue();

      final state = container.read(hostEventReportControllerProvider(request));
      expect(state.ticketSalesMinor, isNull);
      expect(state.stayInTouch, isNull);
      expect(state.nextEvent, isNull);
    });

    test('failed reviews and a failed report say so, and one retry reads '
        'both again', () async {
      var reviewReads = 0;
      final repository = _QueryRecordingRepository(
        _report(),
        error: StateError('offline'),
      );
      final container = _container(
        repository,
        retry: (_, _) => null,
        overrides: reads(
          roster: Stream.value(
            const EventParticipationRoster(
              bookedIds: [],
              checkedInIds: [],
              waitlistedIds: [],
            ),
          ),
          reviews: () => reviewReads++ == 0
              ? Stream.error(StateError('offline'))
              : Stream.value([review('1', 5)]),
        ),
      );
      final provider = hostEventReportControllerProvider(request);
      container.listen(provider, (_, _) {});
      await flushTestEventQueue();

      var state = container.read(provider);
      expect(state.status, HostEventReportStatus.content);
      expect(state.reviewsFailed, isTrue);
      expect(state.reviews, isNull);
      expect(state.numbersFailed, isTrue);

      repository.error = null;
      container.read(hostInsightsActionsProvider).retryEventReport(request);
      await flushTestEventQueue();
      state = container.read(provider);
      expect(state.reviewsFailed, isFalse);
      expect(state.reviews, hasLength(1));
      expect(state.numbersFailed, isFalse);
    });

    test('a failed roster is the screen error', () async {
      final container = _container(
        _QueryRecordingRepository(_report()),
        overrides: reads(roster: Stream.error(StateError('roster failed'))),
      );
      container.listen(hostEventReportControllerProvider(request), (_, _) {});
      await flushTestEventQueue();

      final state = container.read(hostEventReportControllerProvider(request));
      expect(state.status, HostEventReportStatus.error);
    });
  });
}
