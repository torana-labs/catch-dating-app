import 'dart:async';

import 'package:catch_bookings/actions/event_booking_controller.dart';
import 'package:catch_bookings/domain/event_arrival_action.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_connections/data/cross_paths_repository.dart';
import 'package:catch_events/data/event_calendar_links.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/domain/event_profile_requirements.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_kernel/organizer_supply_capabilities.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/event/attendee_event_share_controller.dart';
import 'package:catch_pages/event/cross_paths_event_consent_controller.dart';
import 'package:catch_pages/event/cross_paths_event_consent_section.dart';
import 'package:catch_pages/event/cross_paths_event_consent_state.dart';
import 'package:catch_pages/event/event_chat_entry_section.dart'
    show EventChatEntrySection, eventChatEntryShows;
import 'package:catch_pages/event/event_detail_body.dart';
import 'package:catch_pages/event/event_detail_controller.dart';
import 'package:catch_pages/event/event_detail_display_state.dart';
import 'package:catch_pages/event/event_detail_dock.dart';
import 'package:catch_pages/event/event_detail_route_transition.dart';
import 'package:catch_pages/event/event_detail_screen_state.dart';
import 'package:catch_pages/event/event_detail_view_model.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/event/event_share_card.dart';
import 'package:catch_pages/event/messages/event_message_preferences_navigation_section.dart'
    show EventMessagePreferencesNavigationSection;
import 'package:catch_pages/event/widgets/event_booking_dock.dart';
import 'package:catch_pages/organizer/organizer_host_contact_controller.dart';
import 'package:catch_pages/reviews/reviews_section.dart'
    show showReviewResponseSheet;
import 'package:catch_pages/reviews/write_review_sheet.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_context.dart' as app_ops;
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/profile_readiness.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

part 'event_detail_screen_actions.dart';

/// The shared event page: one page model ([EventPageState]) in the website's
/// section order, with the booking dock at the foot.
///
/// It watches the event, the guest, the organiser and the organiser's coming
/// events, builds the page model and turns the body's callbacks into
/// navigation. Only the frame changes with the width: a subject top bar over
/// an edge-to-edge photo on phones, a tool top bar over the 600 px lane from
/// medium, and the dock floats beside the lane on wide windows.
class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({
    super.key,
    required this.organizerId,
    required this.eventId,
    this.initialEvent,
    this.inviteCode,
    this.inviteLinkId,
    this.presentationMode = EventDetailPresentationMode.standard,
    this.heroTag,
    this.attribution,
    this.enableMapNetworkTiles = true,
  });

  final String organizerId;
  final String eventId;
  final Event? initialEvent;
  final String? inviteCode;
  final String? inviteLinkId;
  final EventDetailPresentationMode presentationMode;
  final Object? heroTag;
  final EventDetailAttribution? attribution;
  final bool enableMapNetworkTiles;

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen>
    with
        _EventDetailScreenActions,
        EventBookingDockResolver<EventDetailScreen> {
  String? _recordedInviteLinkId;

  @override
  void initState() {
    super.initState();
    _recordInviteLinkOpen();
  }

  @override
  void didUpdateWidget(covariant EventDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.eventId != widget.eventId ||
        oldWidget.inviteLinkId != widget.inviteLinkId) {
      _recordInviteLinkOpen();
    }
  }

  void _recordInviteLinkOpen() {
    final inviteLinkId = widget.inviteLinkId?.trim();
    if (inviteLinkId == null || inviteLinkId.isEmpty) return;
    if (_recordedInviteLinkId ==
        context.l10n.eventsEventDetailScreenVisiblecopyEventidInvitelinkid(
          eventId: widget.eventId,
          inviteLinkId: inviteLinkId,
        )) {
      return;
    }
    _recordedInviteLinkId = context.l10n
        .eventsEventDetailScreenVisiblecopyEventidInvitelinkid(
          eventId: widget.eventId,
          inviteLinkId: inviteLinkId,
        );
    unawaited(
      ref
          .read(eventDetailControllerProvider.notifier)
          .recordInviteLinkOpenBestEffort(
            eventId: widget.eventId,
            inviteLinkId: inviteLinkId,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isHostApp = AppConfig.appRole.isHost;
    final viewModel = eventDetailViewModelProvider(
      widget.eventId,
      draftOf: isHostApp ? widget.organizerId : null,
    );
    final vmAsync = ref.watch(viewModel);
    final vmState = _catchAsyncState(vmAsync);
    final vm = vmState.value;
    final organizerState = _catchAsyncState(
      ref.watch(fetchOrganizerProvider(widget.organizerId)),
    );
    final notFound = CatchErrorState(
      title: isHostApp
          ? l10n.pagePreviewUnavailableTitle
          : l10n.eventsEventDetailScreenTitleEventNotFound,
      message: isHostApp
          ? l10n.pagePreviewUnavailableEvent
          : l10n.eventsEventDetailScreenMessageThisEventIsNo,
      actions: const [CatchErrorBackButton()],
    );
    final opening = _initialEventMatchesRoute ? widget.initialEvent : null;

    // The frame's parts, set by whichever state the page is in.
    String? title;
    // The subject bar floats over a bleed photo; an event without one shows
    // an inset poster, which floating buttons would cover.
    var overPhoto = false;
    var isSaved = false;
    var savePending = false;
    VoidCallback? onToggleSaved;
    ValueChanged<BuildContext>? onShare;
    ValueChanged<BuildContext>? onAddToCalendar;
    EventDockContent? dock;
    EventPageStatus? status;
    Widget? summary;
    final Widget body;

    final page = vm?.page;
    final event = vm?.event;
    if (page != null && page.organizer.organizerId != widget.organizerId) {
      body = notFound;
    } else if (page != null && event == null) {
      // A draft: the page as publishing would show it, with nothing to book,
      // share or map yet.
      final draft = eventPageStateFrom(
        page: page,
        event: null,
        l10n: l10n,
        now: ref.watch(appClockProvider).now(),
      );
      title = page.title;
      overPhoto = true;
      body = EventDetailBody(
        state: draft,
        heroTag: widget.heroTag,
        enableMapNetworkTiles: widget.enableMapNetworkTiles,
        onOpenOrganizer: () => _openOrganizer(widget.organizerId, isHostApp),
        onOpenMap: null,
        onOpenEvent: (other) => _openEvent(other, isHostApp),
        onOpenCompanion: () {},
        onInvite: (_) {},
      );
    } else if (vm != null && page != null && event != null) {
      final now = ref.watch(appClockProvider).now();
      final sectionVisibility = eventDetailSectionVisibilityStateFrom(
        event: event,
        participation: vm.participation,
        isHostApp: isHostApp,
        isHost: vm.isHost,
        now: now,
      );
      final saveMutation = ref.watch(
        EventDetailController.toggleSavedEventMutation,
      );
      final crossPathsConsentMutation = ref.watch(
        CrossPathsEventConsentController.setConsentMutation,
      );
      final crossPathsConsentAsync = vm.userProfile == null
          ? null
          : ref.watch(
              watchCrossPathsEventConsentProvider(
                event.id,
                vm.userProfile!.uid,
              ),
            );
      final crossPathsConsentSnapshotState = crossPathsConsentAsync == null
          ? null
          : catchAsyncStateFromAsyncValue(crossPathsConsentAsync);
      final crossPathsConsentState = crossPathsEventConsentSectionStateFrom(
        eligibleToEnable: crossPathsEventConsentEligible(
          event: event,
          participation: vm.participation,
          userProfile: vm.userProfile,
          now: now,
        ),
        loaded: crossPathsConsentSnapshotState?.hasData == true,
        enabled: crossPathsConsentSnapshotState?.value?.enabled == true,
        pending: crossPathsConsentMutation.isPending,
        unavailable: crossPathsConsentSnapshotState?.hasError == true,
      );
      final hasMessages =
          !isHostApp &&
          vm.isAuthenticated &&
          (vm.participation != null ||
              crossPathsConsentState.visible ||
              eventChatEntryShows(
                ref.watch(eventChatAccessProvider(event.id)),
              ));
      final share = ref.watch(externalShareControllerProvider);
      final calendar = ref.watch(eventCalendarControllerProvider);
      final canOpenCompanion = eventDetailCanOpenCompanion(
        participation: vm.participation,
        showConsumerActions: sectionVisibility.showConsumerActions,
      );
      final organizer = organizerState.value;
      final hostState = eventDetailHostStateFrom(
        organizerState: organizerState,
        currentUid: vm.userProfile?.uid,
        canMessageHost:
            sectionVisibility.showConsumerActions &&
            (organizer?.supplyCapabilities.hostContactEnabled ?? false) &&
            vm.userProfile?.hasSocialReadyProfileOn(now) == true,
      );
      final socialState = eventDetailSocialStateFrom(
        event: event,
        hasReviews: vm.reviews.isNotEmpty,
        userProfile: vm.userProfile,
        isAuthenticated: vm.isAuthenticated,
        renderAsHost: sectionVisibility.renderSocialAsHost,
        participation: vm.participation,
        now: now,
      );
      final state = eventPageStateFrom(
        page: page,
        event: event,
        reviews: vm.reviews,
        l10n: l10n,
        now: now,
        currentUid: vm.userProfile?.uid,
        canWriteReview: socialState.reviews.canWrite,
        yourPlace: EventPageYourPlace(
          companion: canOpenCompanion,
          invite: sectionVisibility.showInviteLoop,
          chat:
              hasMessages &&
              (ref.watch(eventChatAccessProvider(event.id)).value?.isRoomOpen ??
                  false),
          manage:
              hasMessages &&
              vm.participation?.status == EventParticipationStatus.signedUp &&
              event.startTime.isAfter(now),
        ),
        status: status = _statusOf(
          event: event,
          participation: vm.participation,
          now: now,
        ),
      );

      if (vm.isAuthenticated) _listenToBookingOutcomes(event);
      listenToCatchMutationErrors(
        context,
        ref,
        mutations: [
          EventDetailController.toggleSavedEventMutation,
          CrossPathsEventConsentController.setConsentMutation,
        ],
        errorContext: AppErrorContext.event,
      );

      void shareEvent(BuildContext anchor) => unawaited(
        _shareEvent(
          anchor,
          event,
          share,
          ref.read(attendeeEventShareActionsProvider),
          vm.isAuthenticated && !vm.isHost,
          widget.inviteCode,
          widget.inviteLinkId,
        ),
      );
      final reviewer = vm.userProfile;
      final hostUid = hostState.hostUid;
      final hostOrganizerId = hostState.organizerId;
      final capabilities =
          organizer?.supplyCapabilities ??
          const OrganizerSupplyCapabilities.unclaimedReadOnly(claimable: false);

      title = page.title;
      overPhoto = true;
      isSaved = vm.isSaved;
      savePending = saveMutation.isPending;
      onToggleSaved = () => _toggleSavedEvent(
        context,
        event: event,
        organizerId: widget.organizerId,
        userProfile: vm.userProfile,
        isAuthenticated: vm.isAuthenticated,
        isSaved: vm.isSaved,
        now: now,
      );
      onShare = shareEvent;
      onAddToCalendar =
          _canAddEventToCalendar(
            event: event,
            participation: vm.participation,
            isHost: sectionVisibility.renderSocialAsHost,
            now: now,
          )
          ? (anchor) => unawaited(_addEventToCalendar(anchor, event, calendar))
          : null;
      dock =
          _showsEventDetailBottomNavigation(
            event: event,
            userProfile: vm.userProfile,
            isAuthenticated: vm.isAuthenticated,
            organizerCapabilities: capabilities,
            now: now,
            sectionVisibility: sectionVisibility,
          )
          ? _dockFor(
              event: event,
              userProfile: vm.userProfile,
              isAuthenticated: vm.isAuthenticated,
              isSaved: vm.isSaved,
              isHosted: vm.isHost,
              isOrganizerMember: vm.isOrganizerMember,
              participation: vm.participation,
              organizerCapabilities: capabilities,
              now: now,
            )
          : null;
      final dockAction = dock?.primary.onPressed;
      final sells =
          dock != null &&
          (status == null || status.kind == EventPageStatusKind.offer);
      if (sells) {
        summary = EventPriceText(
          price: page.priceLabel,
          note: switch (page.spotsLeft) {
            _ when status != null => null,
            _ when page.isFull => 'Full',
            1 => '1 place left',
            final left? => '$left places left',
            null => null,
          },
          warn: page.isFull || (page.spotsLeft ?? 99) <= 3,
        );
      }
      body = EventDetailBody(
        state: state,
        showsPrice: !sells && status == null,
        checkInOpen: isSelfCheckInOpenForParticipationStatus(
          event: event,
          status: vm.participation?.status,
          now: now,
        ),
        onAddToCalendar: onAddToCalendar,
        onManage: dockAction ?? () {},
        heroTag: widget.heroTag,
        enableMapNetworkTiles: widget.enableMapNetworkTiles,
        onOpenOrganizer: () => _openOrganizer(event.organizerId, isHostApp),
        onOpenMap: () => _openMap(event.id),
        onOpenEvent: (other) => _openEvent(other, isHostApp),
        onOpenCompanion: () => context.pushNamed(
          Routes.eventSuccessCompanionScreen.name,
          pathParameters: {
            'organizerId': widget.organizerId,
            'eventId': event.id,
          },
          extra: event,
        ),
        onInvite: shareEvent,
        onWriteReview: socialState.reviews.canWrite && reviewer != null
            ? () => showWriteReviewSheet(
                context: context,
                organizerId: event.organizerId,
                eventId: event.id,
                reviewer: reviewer,
                existingReview: _ownReview(vm.reviews, reviewer.uid),
              )
            : null,
        onRespondToReview: socialState.reviews.canRespond
            ? (Review review) =>
                  showReviewResponseSheet(context: context, review: review)
            : null,
        onMessageHost:
            hostState.canMessage && hostUid != null && hostOrganizerId != null
            ? () => unawaited(
                _messageHost(
                  context,
                  organizerId: hostOrganizerId,
                  hostUid: hostUid,
                  eventId: widget.eventId,
                ),
              )
            : null,
      );
    } else if (vmState.isLoading) {
      title = opening?.title;
      overPhoto = opening != null;
      body = EventDetailLoadingBody(opening: opening, heroTag: widget.heroTag);
    } else if (vmState.hasError) {
      body = CatchLocalizedErrorState(
        vmState.error!,
        context: AppErrorContext.event,
        onRetry: () =>
            ref.retryFailedReads(vmState.error, composition: viewModel),
      );
    } else {
      body = notFound;
    }

    // A subject bar over the bleed photo on phones, a tool bar from medium
    // and whenever there is no photo to float over.
    final compact = CatchWindowSize.fromWidth(
      MediaQuery.sizeOf(context).width,
    ).isCompact;
    final toggleSaved = onToggleSaved;
    final share = onShare;
    final addToCalendar = onAddToCalendar;
    final dockContent = dock;
    return CatchRoot(
      // The event page always speaks in the guests' voice, also where quiet
      // Host opens it as a preview.
      register: CatchRegister.app,
      child: CatchScreen(
        key: const ValueKey<String>('event_detail.scroll_view'),
        topBar: CatchTopBar(
          variant: compact && overPhoto
              ? CatchTopBarVariant.subject
              : CatchTopBarVariant.tool,
          title: title,
          back: CatchTopBarBack(label: l10n.eventPageBack),
          actions: [
            if (toggleSaved != null)
              CatchIconAction.toolbar(
                key: const ValueKey<String>('event-detail-save'),
                icon: CatchIcons.bookmark,
                tooltip: isSaved ? l10n.eventPageSaved : l10n.eventPageSave,
                onPressed: savePending ? null : toggleSaved,
              ),
            if (addToCalendar != null && status == null)
              Builder(
                builder: (anchor) => CatchIconAction.toolbar(
                  key: const ValueKey<String>('event-detail-calendar'),
                  icon: CatchIcons.addToCalendar,
                  tooltip: l10n.eventPageAddToCalendar,
                  onPressed: () => addToCalendar(anchor),
                ),
              ),
            if (share != null)
              Builder(
                builder: (anchor) => CatchIconAction.toolbar(
                  key: const ValueKey<String>('event-detail-share'),
                  icon: CatchIcons.platformShare(
                    platform: defaultTargetPlatform,
                  ),
                  tooltip: l10n.eventPageShare,
                  onPressed: () => share(anchor),
                ),
              ),
          ],
        ),
        body: body,
        dock: dockContent == null || summary == null
            ? null
            : CatchDock(
                primary: CatchDockAction(
                  label: switch (dockContent.primary.label) {
                    final label when label.startsWith('Join event') =>
                      'Join event',
                    'Accept spot' => 'Accept your place',
                    final label => label,
                  },
                  onPressed: dockContent.primary.onPressed,
                  loading: dockContent.primary.loading,
                ),
                secondary: status?.kind == EventPageStatusKind.offer
                    ? CatchDockAction(label: 'Decline', onPressed: () {})
                    : null,
                summary: status?.kind == EventPageStatusKind.offer
                    ? null
                    : summary,
              ),
      ),
    );
  }

  EventPageStatus? _statusOf({
    required Event event,
    required EventParticipation? participation,
    required DateTime now,
  }) {
    if (event.isCancelled) {
      return EventPageStatus(
        kind: EventPageStatusKind.cancelled,
        title: 'This event is cancelled',
        body: switch (event.cancellationReason?.trim()) {
          final reason? when reason.isNotEmpty => reason,
          _ => context.l10n.eventPageCancelledNote,
        },
      );
    }
    final status = participation?.status;
    if (!event.endTime.isAfter(now)) {
      return status == EventParticipationStatus.attended
          ? const EventPageStatus(
              kind: EventPageStatusKind.attended,
              title: 'You were there. How was it?',
            )
          : const EventPageStatus(
              kind: EventPageStatusKind.ended,
              title: 'This event has ended',
            );
    }
    if (participation == null) return null;
    final snapshot = ParticipationStatusSnapshot.of(participation, now: now);
    if (snapshot.isWaitlistOfferActive || snapshot.isWaitlistOfferAccepted) {
      final until = participation.waitlistOfferExpiresAt;
      return EventPageStatus(
        kind: EventPageStatusKind.offer,
        title: 'A place has opened for you.',
        body: until == null
            ? null
            : 'It’s yours until ${EventFormatters.time(until)}. After that it '
                  'goes to the next person.',
      );
    }
    return switch (status) {
      EventParticipationStatus.signedUp => EventPageStatus(
        kind: EventPageStatusKind.booked,
        title: 'You’re in.',
        body:
            isSelfCheckInOpenForParticipationStatus(
              event: event,
              status: status,
              now: now,
            )
            ? 'Check-in is open.'
            : null,
      ),
      EventParticipationStatus.waitlisted => const EventPageStatus(
        kind: EventPageStatusKind.waitlisted,
        title: 'You’re on the waitlist',
        body: 'Places open in order. We’ll message you when one is yours.',
      ),
      _ => null,
    };
  }

  /// The booking dock for this guest: sign in, finish the booking profile,
  /// or book, in that order. Null when there is nothing to do.
  EventDockContent? _dockFor({
    required Event event,
    required UserProfile? userProfile,
    required bool isAuthenticated,
    required bool isSaved,
    required bool isHosted,
    required bool isOrganizerMember,
    required EventParticipation? participation,
    required OrganizerSupplyCapabilities organizerCapabilities,
    required DateTime now,
  }) {
    if (!isAuthenticated) {
      return EventDockContent(
        primary: CatchDockAction(
          label: context.l10n.eventsEventDetailBodyLabelSignInToBook,
          onPressed: () => _openEventSignIn(
            context,
            organizerId: widget.organizerId,
            eventId: event.id,
            inviteCode: widget.inviteCode,
            inviteLinkId: widget.inviteLinkId,
          ),
        ),
      );
    }
    if (!eventDetailHasBookingReadyProfile(
      userProfile,
      now: now,
      event: event,
    )) {
      return EventBookingDock(
        label: context.l10n.eventsEventDetailScreenLabelCompleteBookingProfile,
        onPressed: () => _openEventProfileCompletion(
          context,
          event: event,
          organizerId: widget.organizerId,
          eventId: event.id,
        ),
      ).content;
    }
    return resolveBookingDock(
      EventDetailDock(
        event: event,
        userProfile: userProfile!,
        organizerId: widget.organizerId,
        participation: participation,
        organizerCapabilities: organizerCapabilities,
        isSaved: isSaved,
        isHosted: isHosted,
        isOrganizerMember: isOrganizerMember,
        inviteCode: widget.inviteCode,
        inviteLinkId: widget.inviteLinkId,
        now: now,
      ),
    );
  }

  void _listenToBookingOutcomes(Event event) {
    ref.listen(EventBookingController.bookMutation, (prev, next) {
      final attribution = widget.attribution;
      final fromCrossPaths =
          attribution?.source == EventDetailAttributionSource.crossPaths;
      if (fromCrossPaths && prev?.isPending != true && next.isPending) {
        _logCrossPathsBooking(
          AnalyticsEvents.crossPathsBookingStarted,
          event,
          attribution!,
        );
      }
      if (prev?.isPending == true && next.isSuccess) {
        if (fromCrossPaths) {
          _logCrossPathsBooking(
            AnalyticsEvents.crossPathsBookingCompleted,
            event,
            attribution!,
          );
        }
        showCatchNotice(
          context,
          context.l10n.eventsEventDetailScreenVisiblecopyBookingConfirmed,
        );
      }
    });
    ref.listen(EventBookingController.cancelMutation, (prev, next) {
      if (prev?.isPending == true && next.isSuccess) {
        showCatchNotice(
          context,
          context.l10n.eventsEventDetailScreenVisiblecopyBookingCancelled,
        );
      }
    });
  }

  void _logCrossPathsBooking(
    String name,
    Event event,
    EventDetailAttribution attribution,
  ) {
    ref
        .read(appAnalyticsProvider)
        .logEvent(
          name,
          parameters: {
            AnalyticsParameters.eventId: event.id,
            AnalyticsParameters.surface: 'event_detail',
            AnalyticsParameters.rankingVersion: attribution.rankingVersion,
            AnalyticsParameters.reasonCodes: attribution.reasonCodes.join(','),
          },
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

  bool get _initialEventMatchesRoute =>
      widget.initialEvent != null &&
      widget.initialEvent!.id == widget.eventId &&
      widget.initialEvent!.organizerId == widget.organizerId;
}

Review? _ownReview(List<Review> reviews, String uid) =>
    reviews.where((review) => review.reviewerUserId == uid).firstOrNull;

/// Keeps Event Detail inside the runtime's route family. In particular, a
/// host preview must never navigate to the consumer-only organizer route.
Routes eventDetailOrganizerRouteFor({required bool isHostApp}) =>
    isHostApp ? Routes.hostOrganizerDetailScreen : Routes.organizerDetailScreen;

CatchAsyncState<T> _catchAsyncState<T>(AsyncValue<T> value) {
  return catchAsyncStateFromAsyncValue(value);
}
