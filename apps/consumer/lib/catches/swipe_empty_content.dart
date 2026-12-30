import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_connections/domain/swipe_window.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';

/// Why there is nobody to pick after [event], once the guest's own booking
/// has been read.
CatchEmptyReason swipeEmptyReason({
  required AppLocalizations l10n,
  required Event event,
  required EventParticipation? currentUserParticipation,
  DateTime? now,
}) {
  final referenceNow = now ?? DateTime.now();
  if (currentUserParticipation?.status != EventParticipationStatus.attended) {
    return CatchEmptyReason.locked(
      title: l10n.swipesSwipeEmptyContentTitleCatchUnavailable,
      message: l10n.swipesSwipeEmptyContentMessageYouCanOnlyCatch,
    );
  }
  if (event.isUpcomingAt(referenceNow)) {
    return CatchEmptyReason.locked(
      title: l10n.swipesSwipeEmptyContentTitleEventInProgress,
      message: l10n.swipesSwipeEmptyContentMessageCatchesUnlockFor24,
    );
  }
  if (!hasOpenSwipeWindow(event, now: referenceNow)) {
    return CatchEmptyReason.locked(
      title: l10n.swipesSwipeEmptyContentTitleCatchWindowClosed,
      message: l10n.swipesSwipeEmptyContentMessageThisEventIsPast,
    );
  }
  return CatchEmptyReason.allClear(title: l10n.emptyRecapEveryoneSeenTitle);
}
