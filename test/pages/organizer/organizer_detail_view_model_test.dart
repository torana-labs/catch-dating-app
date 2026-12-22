import 'package:catch_events/domain/event.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/organizer/organizer_detail_view_model.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _start = DateTime(2026, 5, 9, 19);
final _end = DateTime(2026, 5, 9, 22);

List<String> _comingUpAt(DateTime now, {EventLifecycleStatus? status}) {
  final event = buildEvent(startTime: _start, endTime: _end);
  return buildOrganizerDetailViewModel(
    organizerAsync: AsyncData(buildOrganizer()),
    eventsAsync: AsyncData([
      status == null ? event : event.copyWith(status: status),
    ]),
    reviewsAsync: const AsyncData([]),
    userProfileAsync: const AsyncData(null),
    uidAsync: const AsyncData(null),
    membershipAsync: const AsyncData(null),
    now: now,
  ).value!.upcomingEvents.map((event) => event.id).toList();
}

void main() {
  test('an event stays under Coming up until it ends, as on the website', () {
    expect(_comingUpAt(DateTime(2026, 5, 9, 18)), ['event-1']);
    expect(_comingUpAt(_start), ['event-1']);
    expect(_comingUpAt(DateTime(2026, 5, 9, 21, 59)), ['event-1']);
    expect(_comingUpAt(_end), ['event-1']);
    expect(_comingUpAt(DateTime(2026, 5, 9, 22, 1)), isEmpty);
  });

  test('a cancelled event is never coming up', () {
    expect(
      _comingUpAt(
        DateTime(2026, 5, 9, 18),
        status: EventLifecycleStatus.cancelled,
      ),
      isEmpty,
    );
  });

  test('the rating carries the count of the reviews behind it', () {
    final organizer = buildOrganizer(
      rating: 4.6,
      reviewCount: 30,
      verifiedReviewCount: 12,
    );
    expect(organizer.verifiedRating, (average: 4.6, count: 12));
    // A rating written before any verified review is not shown.
    expect(
      buildOrganizer(
        rating: 4.6,
        reviewCount: 30,
        verifiedReviewCount: 0,
      ).verifiedRating,
      isNull,
    );
    expect(
      Organizer.fromJson({
        ...organizer.toJson(),
        'id': organizer.id,
        'verifiedReviewCount': 7,
      }).verifiedRating?.count,
      7,
    );
  });
}
