part of 'event_detail_screen.dart';

mixin _EventDetailScreenActions on ConsumerState<EventDetailScreen> {
  /// This page's own address, with every invite it was opened with, so a
  /// detour through sign-in or the profile comes back to the same page.
  String _ownLocation({bool opensReview = false}) =>
      AppDeepLinks.inAppEventPath(
        organizerId: widget.organizerId,
        eventId: widget.eventId,
        inviteCode: widget.inviteCode,
        inviteLinkId: widget.inviteLinkId,
        entryId: widget.invitedTo,
        opensReview: opensReview,
      );

  bool _finishesProfileFirst(
    ProfileCompletionReason reason, {
    required UserProfile? profile,
    required DateTime now,
  }) => finishProfileFirst(
    context,
    profile: profile,
    now: now,
    reason: reason,
    from: _ownLocation(opensReview: reason == ProfileCompletionReason.review),
  );

  void _writeReview({
    required Event event,
    required List<Review> reviews,
    required UserProfile? reviewer,
    required DateTime now,
  }) {
    if (_finishesProfileFirst(
          ProfileCompletionReason.review,
          profile: reviewer,
          now: now,
        ) ||
        reviewer == null) {
      return;
    }
    unawaited(
      showWriteReviewSheet(
        context: context,
        organizerId: event.organizerId,
        eventId: event.id,
        reviewer: reviewer,
        existingReview: _ownReview(reviews, reviewer.uid),
      ),
    );
  }

  void _toggleSavedEvent(
    BuildContext context, {
    required Event event,
    required String organizerId,
    required UserProfile? userProfile,
    required bool isAuthenticated,
    required bool isSaved,
    required DateTime now,
  }) {
    if (!isAuthenticated ||
        !eventDetailHasBookingReadyProfile(userProfile, now: now)) {
      if (!isAuthenticated) {
        _openEventSignIn(context, from: _ownLocation());
      } else {
        _openEventProfileCompletion(context, from: _ownLocation());
      }
      return;
    }
    final readyProfile = userProfile!;
    final failureReason = context
        .l10n
        .eventsEventDetailScreenVisiblecopyEventdetailscreenTogglesavedeventFailed;

    unawaited(
      EventDetailController.toggleSavedEventMutation
          .run(ref, (tx) async {
            final nowSaved = await tx
                .get(eventDetailControllerProvider.notifier)
                .toggleSavedEvent(
                  event: event,
                  userProfile: readyProfile,
                  isSaved: isSaved,
                );
            if (!context.mounted) return nowSaved;
            showCatchNotice(
              context,
              nowSaved
                  ? context.l10n.eventsEventDetailScreenVisiblecopyEventSaved
                  : context.l10n.eventsEventDetailScreenVisiblecopyEventRemoved,
            );
            return nowSaved;
          })
          .catchError((Object error, StackTrace stackTrace) {
            ref
                .read(errorLoggerProvider)
                .logError(error, stackTrace, reason: failureReason);
            return isSaved;
          }),
    );
  }

  /// Says when saving the event or writing to its host did not go through.
  void _sayActionFailures(BuildContext context) => listenToCatchMutationErrors(
    context,
    ref,
    mutations: [
      EventDetailController.toggleSavedEventMutation,
      OrganizerHostContactController.startConversationMutation,
    ],
    errorContext: AppErrorContext.event,
  );

  Future<void> _messageHost(
    BuildContext context, {
    required String organizerId,
    required String hostUid,
    required String eventId,
  }) async {
    final String matchId;
    try {
      matchId = await OrganizerHostContactController.startConversationMutation
          .run(
            ref,
            (tx) => tx
                .get(organizerHostContactControllerProvider.notifier)
                .startConversation(
                  organizerId: organizerId,
                  hostUid: hostUid,
                  eventId: eventId,
                ),
          );
    } catch (_) {
      // listenToCatchMutationErrors says it.
      return;
    }
    if (!context.mounted) return;
    unawaited(
      context.pushNamed(
        Routes.chatScreen.name,
        pathParameters: {'matchId': matchId},
      ),
    );
  }

  void _openOrganizer(String organizerId, bool isHostApp) => unawaited(
    context.pushNamed(
      eventDetailOrganizerRouteFor(isHostApp: isHostApp).name,
      pathParameters: {'organizerId': organizerId},
    ),
  );

  void _openMap(String eventId) => unawaited(
    context.pushNamed(
      Routes.eventLocationMapScreen.name,
      pathParameters: {'eventId': eventId},
    ),
  );

  /// An imported event has no page here: it opens where it is sold.
  void _openEvent(PageEvent other, bool isHostApp) {
    if (other.soldBy case final seller?) {
      unawaited(
        ref.read(externalLinkControllerProvider).openExternal(seller.url),
      );
      return;
    }
    unawaited(
      context.pushNamed(
        isHostApp
            ? Routes.hostAppEventDetailScreen.name
            : Routes.eventDetailScreen.name,
        pathParameters: {
          'organizerId': widget.organizerId,
          'eventId': other.eventId,
        },
      ),
    );
  }
}

bool _canAddEventToCalendar({
  required Event event,
  required EventParticipation? participation,
  required bool isHost,
  required DateTime now,
}) {
  if (event.isCancelled || !event.startTime.isAfter(now)) return false;
  if (isHost) return true;
  return participation?.status == EventParticipationStatus.signedUp;
}

bool _showsEventDetailBottomNavigation({
  required Event event,
  required UserProfile? userProfile,
  required bool isAuthenticated,
  required OrganizerSupplyCapabilities organizerCapabilities,
  required DateTime now,
  required EventDetailSectionVisibilityState sectionVisibility,
}) {
  if (!organizerCapabilities.bookable) return false;
  if (!sectionVisibility.showBottomNavigation) return false;

  if (!isAuthenticated) {
    return !event.isCancelled && event.startTime.isAfter(now);
  }

  if (!sectionVisibility.showConsumerActions) {
    return false;
  }

  if (!eventDetailHasBookingReadyProfile(userProfile, now: now)) {
    return !event.isCancelled && event.startTime.isAfter(now);
  }

  return true;
}

void _openEventSignIn(BuildContext context, {required String from}) {
  context.go(
    Uri(
      path: Routes.authScreen.path,
      queryParameters: {routeFromQueryParam: from},
    ).toString(),
  );
}

void _openEventProfileCompletion(
  BuildContext context, {
  required String from,
  Event? event,
}) {
  unawaited(
    context.push(
      profileCompletionLocation(
        eventRequirements: [
          if (event?.requiresAgeDetails == true) 'ageRestricted',
          if (event?.requiresCohortDetails == true) 'cohortRestricted',
        ],
        from: from,
      ),
    ),
  );
}

Future<void> _shareEvent(
  BuildContext context,
  Event event,
  ExternalShareController share,
  AttendeeEventShareActions actions,
  bool useAttendeeAttribution,
  String? inviteCode,
  String? inviteLinkId,
) async {
  if (useAttendeeAttribution) {
    await showTrackedAttendeeEventShareCardSheet(
      context,
      event: event,
      share: share,
      actions: actions,
      fallbackInviteCode: inviteCode,
      fallbackInviteLinkId: inviteLinkId,
    );
    return;
  }
  await showEventShareCardSheet(
    context,
    event: event,
    share: share,
    inviteCode: inviteCode,
    inviteLinkId: inviteLinkId,
  );
}

Future<void> _addEventToCalendar(
  BuildContext context,
  Event event,
  EventCalendarController calendar,
) async {
  try {
    final opened = await calendar.addToCalendar(event);
    if (!context.mounted || opened) return;
    showCatchNotice(
      context,
      context.l10n.eventsEventDetailScreenVisiblecopyCouldNotOpenCalendar,
    );
  } on Object catch (error, stackTrace) {
    final actionError = ExternalActionException(
      context.l10n.eventsEventDetailScreenVisiblecopyFailedToAddEvent,
      cause: error,
      stackTrace: stackTrace,
    );

    if (context.mounted) {
      app_ops.logAppError(
        actionError,
        stackTrace: stackTrace,
        context: app_ops.AppErrorContext(
          operation: app_ops.AppOperation.plugin,
          action:
              context.l10n.eventsEventDetailScreenVisiblecopyAddEventToCalendar,
          resource: context.l10n.eventsEventDetailScreenVisiblecopyCalendarLink,
        ),
        logError: ProviderScope.containerOf(
          context,
          listen: false,
        ).read(errorLoggerProvider),
      );

      showCatchNotice(
        context,
        context.l10n.eventsEventDetailScreenVisiblecopyCouldNotOpenCalendar,
      );
    }
  }
}

Review? _ownReview(List<Review> reviews, String uid) =>
    reviews.where((review) => review.reviewerUserId == uid).firstOrNull;
