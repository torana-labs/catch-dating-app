// Marketing capture `host_reviews_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_events/data/event_repository.dart';
import 'package:catch_host_app/insights/host_reviews_screen.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/organizer/organizer_captures.dart';
import '../shared/host_routed_shell_capture.dart';

final _organizerId = organizerCaptureOrganizer.id;
final _run = DateTime(2026, 10, 25, 6, 30);

/// A run club's reviews, each from someone who booked, with the host's
/// replies.
final hostReviewsPhoneCapture = ScreenCaptureEntry(
  id: 'host_reviews_phone',
  routeIds: const <String>['hostOrganizerReviewsScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostOrganizer.reviews'],
  disableAnimations: true,
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    ...hostOperationsProviderOverrides(
      hostedOrganizers: [organizerCaptureOrganizer],
      ownedOrganizers: [organizerCaptureOrganizer],
    ),
    ...organizerCaptureOverrides(),
    watchReviewsForOrganizerProvider(
      _organizerId,
    ).overrideWithValue(AsyncData(_reviews)),
    watchEventProvider('sunday-run').overrideWithValue(
      AsyncData(
        HostOperationsFixtures.upcomingEvent.copyWith(
          id: 'sunday-run',
          name: 'Sunday Social Run',
          startTime: _run,
          endTime: _run.add(const Duration(hours: 2)),
        ),
      ),
    ),
  ],
  drive: (tester) => tester.tap(find.text('All')),
  builder: (context) => HostReviewsScreen(organizerId: _organizerId),
);

final _reviews = [
  _review(
    'riya',
    'Riya Sen',
    5,
    'Came on my own, left with a pace group and a coffee plan.',
    'See you Sunday, Riya!',
  ),
  _review(
    'neha',
    'Neha Kulkarni',
    4,
    'Lovely crowd. The 6:00 group was a bit fast for a first-timer.',
    'Thanks Neha. There is a 7:30 per km group from this Sunday.',
  ),
  _review(
    'arjun',
    'Arjun Mehta',
    5,
    'Easy start, water at the turn, and everyone finished together.',
    'Glad you made it, Arjun.',
  ),
];

Review _review(
  String id,
  String name,
  int rating,
  String comment,
  String reply,
) => Review(
  id: id,
  organizerId: _organizerId,
  eventId: 'sunday-run',
  reviewerName: name,
  rating: rating,
  comment: comment,
  createdAt: _run.add(const Duration(days: 1)),
  ownerResponse: ReviewOwnerResponse(
    hostUserId: HostOperationsFixtures.hostUid,
    hostName: 'Kabir',
    message: reply,
    createdAt: _run.add(const Duration(days: 2)),
    updatedAt: _run.add(const Duration(days: 2)),
  ),
);
