import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_connections/domain/swipe_window.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class SwipeEmptyContent {
  const SwipeEmptyContent({
    required this.title,
    required this.message,
    required this.icon,
    this.filtered = false,
  });

  final String title;
  final String message;
  final IconData icon;

  /// Other filters could bring someone back.
  final bool filtered;
}

SwipeEmptyContent defaultSwipeEmptyContent(AppLocalizations l10n) =>
    SwipeEmptyContent(
      title: l10n.swipesSwipeEmptyContentTitleNoMoreAttendees,
      message: l10n.swipesSwipeEmptyContentMessageJoinMoreEventsTo,
      icon: CatchIcons.people,
      filtered: true,
    );

SwipeEmptyContent buildSwipeEmptyContent({
  required AppLocalizations l10n,
  required Event? event,
  required UserProfile? currentUser,
  required EventParticipation? currentUserParticipation,
  DateTime? now,
}) {
  final referenceNow = now ?? DateTime.now();
  if (event == null) {
    return SwipeEmptyContent(
      title: l10n.swipesSwipeEmptyContentTitleCatchUnavailable,
      message: l10n.swipesSwipeEmptyContentMessageThisEventCouldNot,
      icon: CatchIcons.noResults,
    );
  }

  if (currentUser == null) {
    return SwipeEmptyContent(
      title: l10n.swipesSwipeEmptyContentTitleSignInRequired,
      message: l10n.swipesSwipeEmptyContentMessageSignInAgainTo,
      icon: CatchIcons.locked,
    );
  }

  if (currentUserParticipation?.status != EventParticipationStatus.attended) {
    return SwipeEmptyContent(
      title: l10n.swipesSwipeEmptyContentTitleCatchUnavailable,
      message: l10n.swipesSwipeEmptyContentMessageYouCanOnlyCatch,
      icon: CatchIcons.verified,
    );
  }

  if (event.isUpcomingAt(referenceNow)) {
    return SwipeEmptyContent(
      title: l10n.swipesSwipeEmptyContentTitleEventInProgress,
      message: l10n.swipesSwipeEmptyContentMessageCatchesUnlockFor24,
      icon: CatchIcons.time,
    );
  }

  if (!hasOpenSwipeWindow(event, now: referenceNow)) {
    return SwipeEmptyContent(
      title: l10n.swipesSwipeEmptyContentTitleCatchWindowClosed,
      message: l10n.swipesSwipeEmptyContentMessageThisEventIsPast,
      icon: CatchIcons.expired,
    );
  }

  return defaultSwipeEmptyContent(l10n);
}
