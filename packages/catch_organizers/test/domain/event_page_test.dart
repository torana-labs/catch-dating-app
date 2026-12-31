import 'dart:convert';

import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_organizers/domain/event_page.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _record() =>
    jsonDecode(
          repoFile(
            'contracts/fixtures/valid/event_public_page_doc.json',
          ).readAsStringSync(),
        )
        as Map<String, dynamic>;

Map<String, dynamic> _event(Map<String, dynamic> record) =>
    (record['item'] as Map<String, dynamic>)['event'] as Map<String, dynamic>;

void main() {
  test('the contract record reads as the page the website shows', () {
    final page = EventPage.fromPage(_record());

    expect(page.eventId, 'open-upcoming');
    expect(page.title, 'Sunrise Social 5K');
    expect(page.activityKind, ActivityKind.socialRun);
    // 00:00 UTC is 5:30 in Indore, wherever this test runs.
    expect(page.localStartTime.hour, 5);
    expect(page.localEndTime?.hour, 6);
    expect(page.localEndTime?.minute, 40);
    expect(page.place.name, 'Race Course Road gate');
    expect(page.place.address, 'Race Course Road, Indore');
    expect(page.place.notes, 'Meet near the main gate.');
    expect(page.place.coordinate?.latitude, 22.7196);
    expect(page.priceLabel, 'Free');
    expect(page.isPaid, isFalse);
    expect(page.plan.map((step) => step.offsetMinutes), [0, 15]);
    expect(page.included, 'Coffee after the run.');
    expect(page.requirements, 'Ages 21–45. Bring water.');
    expect(page.accessibility, 'Flat route.');
    expect(page.cancellationPolicy, EventCancellationPolicyId.flexible);
    expect(page.joining, isEmpty);
    expect(page.bookedCount, 4);
    expect(page.spotsLeft, 8);
    expect(page.showsWhoIsGoing, isTrue);
    expect(page.cancelled, isFalse);
    expect(page.soldBy, isNull);
    expect(page.organizer.name, 'Next proof organizer');
    expect(page.organizer.city, 'Indore');
    expect(page.organizer.rating, 4.5);
    expect(page.organizer.reviewCount, 4);
    expect(page.organizer.logoUrl, isNull);
    expect(page.reviews.map((review) => review.verified), [true, false]);
    expect(page.moreEvents.map((event) => event.eventId), [
      'legacy-club-only',
      'mixer-restricted',
    ]);
    // The cards leave the zone out: they are on the page's own clock.
    expect(page.moreEvents.first.localStartTime.hour, 5);
  });

  test("a host's guest settings and a call-off are read as they are", () {
    final record = _record()..['cancelled'] = true;
    _event(record)
      ..['priceHidden'] = true
      ..['amountPaise'] = 49900
      ..['priceLabel'] = 'Price when booking opens'
      ..['showGuestList'] = false
      ..['admissionLabels'] = ['approval', 'membership'];

    final page = EventPage.fromPage(record);
    expect(page.cancelled, isTrue);
    expect(page.isPaid, isFalse);
    expect(page.showsWhoIsGoing, isFalse);
    expect(page.joining, [
      EventPageJoining.approval,
      EventPageJoining.membership,
    ]);
  });

  test('places are not counted for tickets sold elsewhere', () {
    final record = _record();
    expect(EventPage.fromPage(record).spotsLeft, isNotNull);

    _event(record)['externalBooking'] = {
      'provider': 'generic',
      'url': 'https://tickets.example.test/quiz',
    };
    expect(EventPage.fromPage(record).spotsLeft, isNull);
  });

  test('an event with only a place name has no point on the map', () {
    final record = _record();
    _event(record)
      ..remove('meetingLocation')
      ..['location'] = 'Vijay Nagar';

    final place = EventPage.fromPage(record).place;
    expect(place.name, 'Vijay Nagar');
    expect(place.notes, 'Meet near the main gate.');
    expect(place.coordinate, isNull);
  });

  test('an imported event says where it is sold', () {
    final record = _record();
    record['item'] = {
      'source': 'external',
      'eventId': 'imported',
      'path': '/events/imported/',
      'event': {
        'title': 'Rooftop quiz',
        'activityKind': 'trivia',
        'startTime': '2026-05-16T13:30:00.000Z',
        'endTime': null,
        'timezone': 'Asia/Kolkata',
        'location': 'Vijay Nagar, Indore',
        'summary': '',
        'priceLabel': '₹499',
      },
      'booking': {
        'kind': 'external',
        'url': 'https://luma.com/example-rooftop-quiz',
        'label': 'Luma',
      },
    };
    record['capacity'] = {
      'state': 'external',
      'capacityLimit': null,
      'bookedCount': null,
      'waitlistedCount': null,
      'spotsLeft': null,
      'waitlistAvailable': false,
    };

    final page = EventPage.fromPage(record);
    expect(page.soldBy?.label, 'Luma');
    expect(page.endTime, isNull);
    expect(page.spotsLeft, isNull);
    expect(page.summary, isEmpty);
  });
}
