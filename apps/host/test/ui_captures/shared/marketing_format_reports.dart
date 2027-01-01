// Capture fixtures shared by more than one catalog entry. Only the entries
// that import this file depend on it.
//
// The morning-after report for a run, a pickleball social and a supper, for
// the host page's story of each: the same room as the trivia social's report,
// with that evening's own name, hours and reviews.

import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/insights/host_event_report_screen.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/ui_captures/fixtures/sales_demo_synthetic_fixtures.dart';
import 'package:catch_test_support/ui_captures/shared/capture_viewer.dart';
import 'package:catch_test_support/ui_captures/shared/marketing_host_organizer.dart';
import 'package:catch_test_support/ui_captures/shared/marketing_host_report_event.dart';
import 'package:flutter/widgets.dart';

import 'marketing_host_live.dart';
import 'marketing_host_report_data.dart';

/// One evening's report.
class MarketingFormatReport {
  MarketingFormatReport({
    required this.id,
    required String name,
    required ActivityKind kind,
    required DateTime start,
    required DateTime end,
    required this.now,
    required this.comments,
  }) : event = marketingHostReportEvent.copyWith(
         id: 'marketing-report-$id',
         name: name,
         startTime: start,
         endTime: end,
         eventFormat: EventFormatSnapshot.fromActivityKind(kind),
       );

  final String id;
  final Event event;
  final DateTime now;

  /// What two guests said, newest first.
  final List<({String name, int rating, String comment})> comments;

  List<Review> get _reviews => [
    for (final (index, said) in comments.indexed)
      marketingHostReportReviews[index].copyWith(
        id: 'marketing-report-$id-review-$index',
        eventId: event.id,
        reviewerName: said.name,
        rating: said.rating,
        comment: said.comment,
        createdAt: now.subtract(Duration(minutes: 20 + index * 35)),
      ),
  ];

  List<Object> get overrides => [
    ...marketingHostManageOverrides(event, complete: true, reviews: _reviews),
    ...marketingHostReportOverrides(event),
  ];

  Widget capture() => HostEventReportScreen(
    // The viewer owns the organizer, so the report offers both files.
    organizer: marketingHostOrganizer.copyWith(ownerUserId: captureViewerUid),
    event: event,
    now: now,
  );
}

final marketingRunReport = MarketingFormatReport(
  id: 'run',
  name: 'Sunday Social Run',
  kind: ActivityKind.socialRun,
  start: DateTime(2026, 10, 18, 6, 30),
  end: DateTime(2026, 10, 18, 7, 45),
  now: DateTime(2026, 10, 18, 18),
  comments: const [
    (
      name: 'Tara Menon',
      rating: 5,
      comment:
          'Came alone, ran the chatty pod, stayed for chai. Back next Sunday.',
    ),
    (
      name: 'Sam Thomas',
      rating: 5,
      comment:
          'First run club where nobody got left behind. The easy pace was easy.',
    ),
  ],
);

final marketingCourtsReport = MarketingFormatReport(
  id: 'courts',
  name: 'Pickleball Social',
  kind: ActivityKind.pickleball,
  start: DateTime(2026, 10, 17, 17),
  end: DateTime(2026, 10, 17, 19),
  now: hostMarketingIndiaScenario.clock('followUp'),
  comments: const [
    (
      name: 'Kiran Joshi',
      rating: 5,
      comment:
          'A new partner every round and never long on the bench. Loved it.',
    ),
    (
      name: 'Ira Kapoor',
      rating: 4,
      comment:
          'Beginners and regulars on the same courts, and it still felt fair.',
    ),
  ],
);

final marketingSupperReport = MarketingFormatReport(
  id: 'supper',
  name: 'Long Table Supper',
  kind: ActivityKind.dinner,
  start: DateTime(2026, 10, 17, 20),
  end: DateTime(2026, 10, 17, 23),
  now: hostMarketingIndiaScenario.clock('followUp'),
  comments: const [
    (
      name: 'Anika Rao',
      rating: 5,
      comment:
          'I knew nobody at eight and had dinner plans with three people by eleven.',
    ),
    (
      name: 'Kabir Rao',
      rating: 5,
      comment:
          'Moving seats for dessert was the best part. The food was superb too.',
    ),
  ],
);
