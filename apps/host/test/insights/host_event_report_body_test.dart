import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_formats/domain/event_success_models.dart';
import 'package:catch_host_app/insights/host_event_report_body.dart';
import 'package:catch_host_app/insights/host_event_report_state.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/event_success_samples.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/today/host_today_fixtures.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _event = todayEvent('trivia', start: DateTime(2026, 10, 27, 19, 30));
final _next = todayEvent(
  'next',
  start: DateTime(2026, 11, 3, 19, 30),
  booked: 0,
  capacity: 30,
);

Review _review(String id, String name, int rating, String comment) => Review(
  id: id,
  organizerId: 'org-1',
  eventId: 'trivia',
  reviewerName: name,
  rating: rating,
  comment: comment,
  createdAt: DateTime(2026, 10, 28),
);

HostEventReportState _content({
  int? stayInTouch = 11,
  bool next = true,
  int reviewCount = 14,
  EventSuccessBrief? coach,
  String? coachWithheld,
}) => HostEventReportState(
  status: HostEventReportStatus.content,
  event: _event,
  format: CatchFormat.games,
  booked: 24,
  came: 26,
  newFaces: 9,
  ticketSalesMinor: 1297400,
  currencyCode: 'INR',
  payments: 24,
  rating: 4.8,
  ratingCount: 14,
  stayInTouch: stayInTouch,
  coach: coach,
  coachWithheld: coachWithheld,
  reviews: [
    _review('r1', 'Rhea K.', 5, 'Came alone, left with a team.'),
    _review('r2', 'Sameer S.', 4, 'Great host and a good crowd.'),
  ],
  reviewCount: reviewCount,
  nextEvent: next ? _next : null,
  tonight: true,
);

class _Calls {
  int retries = 0;
  int allReviews = 0;
  int inviteAll = 0;
  int choose = 0;
  final downloads = <HostEventReportDownload>[];
}

Future<_Calls> _pump(
  WidgetTester tester,
  HostEventReportState state, {
  List<HostEventReportDownload> downloads = HostEventReportDownload.values,
  bool showsSales = true,
  Object? downloadError,
}) async {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final calls = _Calls();
  await tester.pumpWidget(
    MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: CatchRoot(
        child: CatchScreen(
          body: HostEventReportBody(
            state: state,
            onRetry: () => calls.retries++,
            onAllReviews: () => calls.allReviews++,
            onInviteAll: () => calls.inviteAll++,
            onChoose: () => calls.choose++,
            showsSales: showsSales,
            downloads: downloads,
            onDownload: calls.downloads.add,
            downloadError: downloadError,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  return calls;
}

void main() {
  testWidgets('the report shows the stats, the stay-in-touch count, what '
      'guests said, the spotlight and downloads in board order', (
    tester,
  ) async {
    final calls = await _pump(tester, _content());

    expect(find.text('26'), findsOneWidget);
    expect(find.text('2 more than booked'), findsOneWidget);
    expect(find.text('₹12,974'), findsOneWidget);
    expect(find.text('from 24 payments'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('first time with you'), findsOneWidget);
    expect(find.text('4.8'), findsOneWidget);
    expect(find.text('from 14 guests'), findsOneWidget);
    expect(find.text('11 pairs want to stay in touch'), findsOneWidget);
    // Everybody in this list came to the event, so no row says it.
    expect(find.text('Booked on ${Brand.name}'), findsNothing);
    expect(find.text('4 stars'), findsOneWidget);
    expect(find.text('Bring today’s 26 back'), findsOneWidget);
    expect(find.text('Tuesday 3 Nov · 30 places left'), findsOneWidget);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Came'), lessThan(top('Bring today’s 26 back')));
    expect(
      top('Bring today’s 26 back'),
      lessThan(top('11 pairs want to stay in touch')),
    );
    expect(
      top('11 pairs want to stay in touch'),
      lessThan(top('What guests said')),
    );
    expect(top('What guests said'), lessThan(top('Downloads')));

    await tester.tap(find.text('All 14'));
    await tester.tap(find.text('Invite all 26'));
    await tester.tap(find.text('Choose'));
    // The row ends in its button: no arrow, since no page opens.
    await tester.tap(
      find.byKey(
        const ValueKey<String>('host-event-report-download-guestList'),
      ),
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('host-event-report-download-payments')),
    );
    expect(calls.allReviews, 1);
    expect(calls.inviteAll, 1);
    expect(calls.choose, 1);
    expect(calls.downloads, [
      HostEventReportDownload.guestList,
      HostEventReportDownload.payments,
    ]);
  });

  testWidgets('a viewer without payments gets the guest list alone', (
    tester,
  ) async {
    await _pump(
      tester,
      _content(),
      downloads: const [HostEventReportDownload.guestList],
    );

    expect(find.text('CSV with check-ins'), findsOneWidget);
    expect(find.text('CSV with payments'), findsNothing);
  });

  testWidgets('a viewer who may not see sales reads no amount, not a 0', (
    tester,
  ) async {
    await _pump(tester, _content(), showsSales: false);
    expect(find.text('Ticket sales'), findsNothing);
    expect(find.text('from 24 payments'), findsNothing);
    expect(find.text('9'), findsOneWidget);
  });

  testWidgets('without matches, a next event or more reviews those parts '
      'are left out', (tester) async {
    await _pump(
      tester,
      _content(stayInTouch: null, next: false, reviewCount: 2),
    );

    expect(
      find.byKey(const ValueKey<String>('host-event-report-stay-in-touch')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('host-event-report-bring-back')),
      findsNothing,
    );
    expect(find.text('All 2'), findsNothing);
    expect(find.text('Downloads'), findsOneWidget);
  });

  testWidgets('reviews that did not load are not called none', (tester) async {
    await _pump(
      tester,
      HostEventReportState(
        status: HostEventReportStatus.content,
        event: _event,
        booked: 24,
        came: 26,
      ),
    );

    expect(find.text('No reviews yet.'), findsNothing);
    expect(find.text('No ratings yet'), findsNothing);
  });

  testWidgets('the post-event coach shows its figures and next steps', (
    tester,
  ) async {
    await _pump(tester, _content(coach: samplePostEventBrief));

    expect(
      find.byKey(const ValueKey<String>('host-event-coach')),
      findsOneWidget,
    );
    expect(find.text('Post-event host report'), findsOneWidget);
    expect(find.text('Check-in'), findsOneWidget);
    expect(find.text('Picked someone'), findsOneWidget);
    final recommendation = samplePostEventBrief.recommendations.first;
    expect(find.text(recommendation.title), findsOneWidget);
    expect(find.text(recommendation.rationale), findsOneWidget);
  });

  testWidgets('below the group-size floor the coach shows only why', (
    tester,
  ) async {
    await _pump(
      tester,
      _content(
        coachWithheld:
            'The coach report shows once at least 10 guests checked in.',
      ),
    );

    expect(
      find.byKey(const ValueKey<String>('host-event-coach-withheld')),
      findsOneWidget,
    );
    expect(find.text('Check-in'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('host-event-coach')),
      findsNothing,
    );
  });

  testWidgets('figures the report does not carry show a dash', (tester) async {
    await _pump(
      tester,
      HostEventReportState(
        status: HostEventReportStatus.content,
        event: _event,
        booked: 24,
        came: 20,
        ratingCount: 0,
        reviews: const [],
      ),
    );

    expect(find.text('of 24 booked'), findsOneWidget);
    expect(find.text('—'), findsNWidgets(3));
    // The dash says why: no price, or no figure in the report yet.
    expect(
      find.text(_event.isFree ? 'Free event' : 'Not known yet'),
      findsOneWidget,
    );
    expect(find.text('No ratings yet'), findsOneWidget);
    expect(find.text('No reviews yet.'), findsOneWidget);
  });

  testWidgets('a failed download stays above the downloads', (tester) async {
    await _pump(tester, _content(), downloadError: StateError('no file'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 10));
    final notice = find.byKey(
      const ValueKey<String>('host-event-report-download-error'),
    );
    expect(
      tester.getBottomLeft(notice).dy,
      lessThan(tester.getTopLeft(find.text('Guest list')).dy),
    );
  });

  testWidgets('loading has the shape of the report, with nothing to tap', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      HostEventReportState(
        status: HostEventReportStatus.loading,
        event: _event,
      ),
    );

    expect(find.byType(CatchSkeleton), findsWidgets);
    await tester.tapAt(
      tester.getCenter(
        find.byKey(
          const ValueKey<String>('host-event-report-download-guestList'),
        ),
      ),
    );
    expect(calls.downloads, isEmpty);
  });

  testWidgets('a report that did not load says so and can be tried again', (
    tester,
  ) async {
    final calls = await _pump(
      tester,
      HostEventReportState(
        status: HostEventReportStatus.error,
        event: _event,
        error: StateError('no roster'),
      ),
    );

    expect(find.text('This report didn’t load'), findsOneWidget);
    await tester.tap(find.byType(CatchButton));
    expect(calls.retries, 1);
  });
}
