import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/organizer_detail_view_model.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _start = DateTime(2026, 5, 9, 19);
final _end = DateTime(2026, 5, 9, 22);
final _organizer = buildOrganizer();
final _page = buildOrganizerPage(
  _organizer,
  events: [buildEvent(startTime: _start, endTime: _end)],
);

AsyncValue<OrganizerDetailViewModel?> _build({
  AsyncValue<OrganizerPage?>? page,
  AsyncValue<Organizer?>? organizer,
  String? uid,
  AppRole appRole = AppRole.consumer,
  DateTime? now,
}) => buildOrganizerDetailViewModel(
  pageAsync: page ?? AsyncData(_page),
  organizerAsync: organizer ?? AsyncData(_organizer),
  userProfileAsync: const AsyncData(null),
  uidAsync: AsyncData(uid),
  membershipAsync: const AsyncData(null),
  appRole: appRole,
  now: now ?? _start,
);

void main() {
  test('an event stays under Coming up until it ends, as on the website', () {
    List<String> at(DateTime now) => [
      for (final event in _build(now: now).value!.upcomingEvents) event.eventId,
    ];
    expect(at(DateTime(2026, 5, 9, 18)), ['event-1']);
    expect(at(_start), ['event-1']);
    expect(at(_end), ['event-1']);
    expect(at(DateTime(2026, 5, 9, 22, 1)), isEmpty);
  });

  test('a guest without a page record finds no page', () {
    expect(
      _build(page: const AsyncData(null)),
      isA<AsyncData<OrganizerDetailViewModel?>>().having(
        (state) => state.value,
        'value',
        isNull,
      ),
    );
  });

  test(
    'a page the rules refuse is gone, not failed, also once it was open',
    () {
      final refused = FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      );
      final gone = isA<AsyncData<OrganizerDetailViewModel?>>().having(
        (state) => state.value,
        'value',
        isNull,
      );
      final read = AsyncError<OrganizerPage?>(refused, StackTrace.empty);
      expect(_build(page: read), gone);
      // ignore: invalid_use_of_internal_member
      expect(_build(page: read.copyWithPrevious(AsyncData(_page))), gone);
      expect(
        _build(
          page: AsyncError(StateError('offline'), StackTrace.empty),
        ).hasError,
        isTrue,
      );
    },
  );

  test('the page still opens when who runs it cannot be read', () {
    final model = _build(
      organizer: AsyncError(StateError('denied'), StackTrace.empty),
    ).value!;
    expect(model.page, _page);
    expect(model.organizer, isNull);
    expect(model.isHost, isFalse);
  });

  test('the Host app previews only a page its reader runs', () {
    expect(_build(appRole: AppRole.host, uid: 'host-1').value?.isHost, isTrue);
    final stranger = _build(appRole: AppRole.host, uid: 'someone');
    expect(stranger.hasValue && stranger.value == null, isTrue);
    expect(
      _build(
        appRole: AppRole.host,
        uid: 'host-1',
        organizer: AsyncError(StateError('offline'), StackTrace.empty),
      ).hasError,
      isTrue,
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
