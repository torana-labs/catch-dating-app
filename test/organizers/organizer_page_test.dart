import 'dart:convert';
import 'dart:io';

import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _record() =>
    jsonDecode(
          File(
            'contracts/fixtures/valid/organizer_public_page_doc.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;

void main() {
  test('the contract record reads as the page the website shows', () {
    final page = OrganizerPage.fromPage(_record());

    expect(page.organizerId, 'next-proof');
    expect(page.path, '/organizers/next-proof/');
    expect(page.city, 'Indore');
    expect(page.verified, isFalse);
    expect(page.logoUrl, endsWith('/logo.jpg'));
    expect(page.coverUrl, endsWith('/1.jpg'));
    expect(page.photos.map((photo) => photo.thumbnailOrUrl), [
      endsWith('/1-small.jpg'),
      endsWith('/2.jpg'),
    ]);
    expect(page.reviewSummary.byStars.keys, [5, 4, 3, 2, 1]);
    expect(page.reviewSummary.rating, 4.5);
    expect(page.latestReviews, isNotEmpty);

    final event = page.upcomingEvents.firstWhere(
      (event) => event.eventId == 'open-upcoming',
    );
    expect(event.activityKind, ActivityKind.socialRun);
    expect(event.place, 'Race Course Road gate');
    expect(event.priceLabel, 'Free');
    expect(event.spotsLeft, 8);
    expect(event.soldBy, isNull);
    // 00:00 UTC is 5:30 in Indore, wherever this test runs.
    expect(event.localStartTime.hour, 5);
    expect(event.localStartTime.minute, 30);
  });

  test('area, handle and main activity are shown when the record has them', () {
    final record = _record();
    (record['identity'] as Map<String, dynamic>)
      ..['area'] = 'Vijay Nagar'
      ..['instagramHandle'] = 'nextproof'
      ..['activityKind'] = 'dinner';

    final page = OrganizerPage.fromPage(record);
    expect(page.area, 'Vijay Nagar');
    expect(page.instagramHandle, 'nextproof');
    expect(page.mainActivity, ActivityKind.dinner);
  });

  test('an imported event keeps where it is sold', () {
    final record = _record();
    final page = OrganizerPage.fromPage({
      ...record,
      'upcomingEvents': record['pastMoments'],
    });
    final sold = page.upcomingEvents.last;
    expect(sold.soldBy?.label, 'Luma');
    expect(sold.soldBy?.url.host, 'luma.com');
    expect(sold.spotsLeft, isNull);
  });

  test('an event stays under Coming up until it ends', () {
    final page = OrganizerPage.fromPage(_record());
    List<String> at(String time) => [
      for (final event in page.comingUpAt(DateTime.parse(time))) event.eventId,
    ];
    expect(at('2026-05-16T00:30:00Z'), contains('open-upcoming'));
    expect(at('2026-05-16T01:10:00Z'), contains('open-upcoming'));
    expect(at('2026-05-16T01:11:00Z'), ['mixer-restricted']);
    expect(at('2026-05-21T00:00:00Z'), isEmpty);
  });
}
