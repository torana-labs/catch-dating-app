import 'dart:async';

import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_live/data/event_group_duty_repository.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_group_duties.dart';
import 'package:catch_live/domain/live_tags.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/cache/callable_read.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

/// The duty ended, or the group moved on to another departure.
const groupDutyChanged = BackendOperationException(
  code: 'group-duty-changed',
  message: 'Your duty for this group changed. Go back and open it again.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review your group',
    resource: 'eventStaffGrants',
  ),
);

/// A group review for its staff, from their own board instead of the
/// manager's listener. It listens rather than watches: the board refetches
/// on every return, so a provider rebuilt by its answer would ask forever.
Stream<T> watchGroupDuty<T extends Object>(
  Ref ref,
  EventAssistanceGroupScope scope,
  AuthenticatedSession account,
  T? Function(EventGroupDuty duty) select,
) {
  final reviews = StreamController<T>();
  CachedRead<EventGroupDuties>? delivered;
  ref.listen(
    eventGroupDutyBoardProvider(
      EventGroupDutyRead(
        session: account,
        organizerId: scope.organizerId,
        eventId: scope.eventId,
      ),
    ),
    fireImmediately: true,
    (_, next) {
      if (next.isLoading) return;
      if (next.hasError) {
        // A failed refetch keeps the review the staff member is reading.
        if (delivered == null) {
          reviews.addError(next.error!, next.stackTrace);
        }
        return;
      }
      final read = next.requireValue;
      if (identical(read, delivered)) return;
      delivered = read;
      final duty = read.data.group(scope);
      final review = duty == null ? null : select(duty);
      if (review == null) {
        reviews.addError(groupDutyChanged);
      } else {
        reviews.add(review);
      }
    },
  );
  ref.onDispose(reviews.close);
  return reviews.stream;
}

/// After a staff member's own record or retry, reads their groups again.
/// A manager's reviews are listeners and already deliver it.
void refreshGroupDuty(Ref ref, EventAssistanceGroupScope scope) {
  if (!scope.asStaff || !ref.mounted) return;
  ref.read(cacheTagsProvider).invalidate({LiveTags.groupDuties(scope.eventId)});
}
