import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_host_app/insights/host_reviews_state.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/firebase/read_limit_policy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'host_reviews_controller.g.dart';

/// The organizer's newest reviews under the events they are about.
@riverpod
HostReviewsState hostReviewsController(Ref ref, String organizerId) {
  final read = catchAsyncStateFromAsyncValue(
    ref.watch(watchReviewsForOrganizerProvider(organizerId)),
  );
  final reviews = read.value;
  if (reviews == null) {
    explained(read.error);
    return HostReviewsState(
      status: read.hasError
          ? HostReviewsStatus.error
          : HostReviewsStatus.loading,
    );
  }
  return HostReviewsState(
    status: HostReviewsStatus.content,
    capped: reviews.length >= ReadLimitPolicy.historyPage,
    events: [
      for (final MapEntry(key: eventId, value: reviews) in hostReviewsByEvent(
        reviews,
      ).entries)
        if (eventId == null)
          HostReviewsEvent(reviews: reviews)
        else if (catchAsyncStateFromAsyncValue(
              ref.watch(watchEventProvider(eventId)),
            ).value
            case final event)
          HostReviewsEvent(
            eventId: eventId,
            title: event?.title,
            date: event?.startTime,
            reviews: reviews,
          ),
    ],
  );
}
