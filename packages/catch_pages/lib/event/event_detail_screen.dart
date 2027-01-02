import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/actions/event_booking_controller.dart';
import 'package:catch_bookings/domain/event_arrival_action.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_events/data/event_calendar_links.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_profile_requirements.dart';
import 'package:catch_events/domain/page_event.dart';
import 'package:catch_kernel/organizer_supply_capabilities.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_pages/event/attendee_event_share_controller.dart';
import 'package:catch_pages/event/event_detail_body.dart';
import 'package:catch_pages/event/event_detail_controller.dart';
import 'package:catch_pages/event/event_detail_display_state.dart';
import 'package:catch_pages/event/event_detail_dock.dart';
import 'package:catch_pages/event/event_detail_route_transition.dart';
import 'package:catch_pages/event/event_detail_screen_state.dart';
import 'package:catch_pages/event/event_detail_view_model.dart';
import 'package:catch_pages/event/event_entry_controller.dart';
import 'package:catch_pages/event/event_entry_section.dart';
import 'package:catch_pages/event/event_entry_surface.dart';
import 'package:catch_pages/event/event_manage_booking_sheet.dart';
import 'package:catch_pages/event/event_page_fallback.dart';
import 'package:catch_pages/event/event_page_state.dart';
import 'package:catch_pages/event/event_share_card.dart';
import 'package:catch_pages/event/widgets/event_booking_dock.dart';
import 'package:catch_pages/organizer/organizer_host_contact_controller.dart';
import 'package:catch_pages/profile/finish_profile_first.dart';
import 'package:catch_pages/reviews/review_reply_screen.dart'
    show openReviewReply;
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
import 'package:catch_platform/riverpod_ui/catch_data_failed.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_platform/routing/app_deep_links.dart';
import 'package:catch_platform/routing/onboarding_completion_location.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

part 'event_detail_screen_actions.dart';

/// The shared event page: one page model ([EventPageState]) in the order the
/// website shares, with the booking bar at the foot while a guest can still
/// take a place.
///
/// It watches the event, the guest and the organizer, builds the page model
/// and turns the body's callbacks into navigation. Only the frame changes with the width: a subject top bar over
/// an edge-to-edge photo on phones, a tool top bar over the 600 px lane from
/// medium; on a window wide enough for two columns the booking stands beside
/// the event instead of in a dock.
class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({
    super.key,
    required this.organizerId,
    required this.eventId,
    this.initialEvent,
    this.inviteCode,
    this.inviteLinkId,
    this.invitedTo,
    this.opensReview = false,
    this.attribution,
    this.enableMapNetworkTiles = true,
  });

  final String organizerId;
  final String eventId;
  final Event? initialEvent;
  final String? inviteCode;
  final String? inviteLinkId;

  /// The pair or team a link invited the guest to.
  final String? invitedTo;

  /// Opens the review form once, for someone who pressed it before their
  /// profile was finished. Nothing opens where they may not review.
  final bool opensReview;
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
  bool _openedReview = false;

  /// Keeps the guest's team as it is when the page gains or loses a column.
  final _entryKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _recordInviteLinkOpen();
  }

  @override
  void didUpdateWidget(covariant EventDetailScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.eventId != widget.eventId) _calendarFailed = false;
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
    // The chat is for guests with a place, so a booking made or lost here
    // changes the answer.
    ref.listen(
      viewModel.select(
        (vm) => _catchAsyncState(vm).value?.participation?.status,
      ),
      (_, _) => ref.invalidate(eventChatAccessProvider(widget.eventId)),
    );
    final vmState = _catchAsyncState(vmAsync);
    final vm = vmState.value;
    final organizerState = _catchAsyncState(
      ref.watch(fetchOrganizerProvider(widget.organizerId)),
    );
    // What stands in the page's place while there is no event to show.
    var missing = CatchData<void>.empty(
      CatchEmptyState(
        icon: CatchIcons.noResults,
        title: isHostApp
            ? l10n.pagePreviewUnavailableTitle
            : l10n.eventsEventDetailScreenTitleEventNotFound,
        message: isHostApp
            ? l10n.pagePreviewUnavailableEvent
            : l10n.eventsEventDetailScreenMessageThisEventIsNo,
        actions: const [CatchErrorBackButton()],
      ),
    );
    final opening = _initialEventMatchesRoute ? widget.initialEvent : null;

    // The frame's parts, set by whichever state the page is in.
    String? title;
    // The subject bar floats over the photo, or the format's color.
    var overPhoto = false;
    var isSaved = false;
    var savePending = false;
    VoidCallback? onToggleSaved;
    ValueChanged<BuildContext>? onShare;
    ValueChanged<BuildContext>? onAddToCalendar;
    var calendarInStatus = false;
    EventDockContent? dock;
    Widget? barFailure;
    Widget? body;

    final event = vm?.event;
    final page =
        vm?.page ??
        switch ((event, organizerState.value)) {
          (final event?, final organizer?)
              when event.organizerId == organizer.id =>
            eventPageWithoutRecord(event, organizer, l10n),
          _ => null,
        };
    if (page != null && page.organizer.organizerId != widget.organizerId) {
      // Not this organizer's event.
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
      final messaging = ref.watch(
        OrganizerHostContactController.startConversationMutation,
      );
      final share = ref.watch(externalShareControllerProvider);
      final calendar = ref.watch(eventCalendarControllerProvider);
      final over = !event.endTime.isAfter(now);
      final companion = resolveCompanion(
        event,
        vm.participation,
        showConsumerActions: sectionVisibility.showConsumerActions,
        over: over,
      );
      final organizer = organizerState.value;
      final hostState = eventDetailHostStateFrom(
        organizerState: organizerState,
        currentUid: catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value,
        canMessageHost:
            sectionVisibility.showConsumerActions &&
            (organizer?.supplyCapabilities.hostContactEnabled ?? false),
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
      final capabilities =
          organizer?.supplyCapabilities ??
          const OrganizerSupplyCapabilities.unclaimedReadOnly(claimable: false);
      final participation = vm.participation;
      final guest = vm.isAuthenticated && !isHostApp ? vm.userProfile : null;
      // A guest's own quote replaces the amount in the bar.
      final price = eventPageStateFrom(
        page: page,
        event: event,
        l10n: l10n,
        now: now,
      ).price;
      final booking = guest == null
          ? null
          : EventDetailDock(
              event: event,
              userProfile: guest,
              participation: participation,
              organizerCapabilities: capabilities,
              isSaved: vm.isSaved,
              isHosted: vm.isHost,
              inviteCode: widget.inviteCode,
              inviteLinkId: widget.inviteLinkId,
              now: now,
              price: price,
            );
      final booked = eventDetailHoldsPlace(participation);
      final invited = widget.invitedTo != null;
      // Left out while there is nothing to say, so the page keeps one gap
      // between its sections. Until the entry is read, and when that fails,
      // the section itself decides whether to say so.
      final entry =
          guest == null ||
              (!booked && !invited) ||
              !EventEntrySection.says(
                _catchAsyncState(
                  ref.watch(
                    eventEntryControllerProvider(
                      event.id,
                      booked: booked,
                      invitedTo: widget.invitedTo,
                    ),
                  ),
                ).value,
                invited: invited,
              )
          ? null
          : EventEntrySurface(
              key: _entryKey,
              event: event,
              booked: booked,
              invitedTo: widget.invitedTo,
            );
      final hasBar = _showsEventDetailBottomNavigation(
        event: event,
        userProfile: vm.userProfile,
        isAuthenticated: vm.isAuthenticated,
        organizerCapabilities: capabilities,
        now: now,
        sectionVisibility: sectionVisibility,
      );
      final bar = hasBar
          ? _dockFor(
              event: event,
              userProfile: vm.userProfile,
              isAuthenticated: vm.isAuthenticated,
              booking: booking,
              price: price,
              now: now,
            )
          : null;
      // What their own place or request allows, whatever their profile still
      // needs before they book.
      final standingBar = !hasBar || booking == null || participation == null
          ? null
          : resolveBookingDock(booking);
      final status = eventPageStatusFrom(
        event: event,
        participation: participation,
        now: now,
        l10n: l10n,
        isOrganizerMember: vm.isOrganizerMember,
        // Approved, yet full by now: they wait again, and may withdraw.
        approvedToBook:
            standingBar != null && standingBar.approved && !standingBar.leaves,
        canReview: socialState.reviews.canWrite,
        hasReviewed: guest != null && _ownReview(vm.reviews, guest.uid) != null,
      );
      // With a place or a request the sheet changes it: the bar stays only to
      // take an offered place, or to read a booking again.
      if (status == null || status.kind.canBook) {
        dock = bar;
      } else if (standingBar?.failed ?? false) {
        dock = standingBar;
      }
      final checkInOpen = isSelfCheckInOpenForParticipationStatus(
        event: event,
        status: participation?.status,
        now: now,
      );
      final state = eventPageStateFrom(
        page: page,
        event: event,
        reviews: vm.reviews,
        l10n: l10n,
        now: now,
        currentUid: vm.userProfile?.uid,
        yourBooking: booking == null
            ? const EventPageYourBooking()
            : _yourBookingFor(
                booking,
                status: status,
                invite: sectionVisibility.showInviteLoop,
                companion: companion,
                canLeave: standingBar?.leaves ?? false,
              ),
        status: status,
        quote: status?.kind == EventPageStatusKind.offer
            ? standingBar?.price
            : null,
      );

      _logEventViewed(event);
      if (vm.isAuthenticated) _listenToBookingOutcomes(event);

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
      void writeReview() => _writeReview(
        event: event,
        reviews: vm.reviews,
        reviewer: reviewer,
        now: now,
      );
      if (widget.opensReview &&
          !_openedReview &&
          socialState.reviews.canWrite &&
          !needsFinishedProfile(reviewer, now: now)) {
        _openedReview = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) writeReview();
        });
      }
      final hostUid = hostState.hostUid;
      final hostOrganizerId = hostState.organizerId;

      title = page.title;
      overPhoto = true;
      isSaved = vm.isSaved;
      savePending = saveMutation.isPending;
      if (saveMutation.hasError) {
        barFailure = CatchLocalizedErrorBanner.mutation(
          mutation: saveMutation,
          context: AppErrorContext.event,
        );
      } else if (_calendarFailed) {
        barFailure = CatchNotice.inline(
          tone: CatchNoticeTone.danger,
          body: l10n.eventsEventDetailScreenVisiblecopyCouldNotOpenCalendar,
        );
      }
      // Nobody saves an event that is over, but one saved before can go.
      onToggleSaved = state.isOver && !vm.isSaved
          ? null
          : () => _toggleSavedEvent(
              context,
              event: event,
              organizerId: widget.organizerId,
              userProfile: vm.userProfile,
              isAuthenticated: vm.isAuthenticated,
              isSaved: vm.isSaved,
              now: now,
            );
      onShare = shareEvent;
      calendarInStatus = status != null;
      onAddToCalendar =
          _canAddEventToCalendar(
            event: event,
            participation: vm.participation,
            isHost: sectionVisibility.renderSocialAsHost,
            now: now,
          )
          ? (_) => unawaited(_addEventToCalendar(event, calendar))
          : null;
      body = EventDetailBody(
        state: state,
        // Whoever may still pay sees the price once: in the bar, or here.
        showsPrice: switch (status?.kind) {
          null => dock == null,
          EventPageStatusKind.offer ||
          EventPageStatusKind.waitlisted ||
          EventPageStatusKind.requested => true,
          _ => false,
        },
        checkInOpen: checkInOpen,
        entry: entry,
        booking: switch (dock) {
          final content? => EventBookingCard(content: content),
          null => null,
        },
        onAddToCalendar: onAddToCalendar,
        onManage: booking == null
            ? null
            : () => unawaited(
                showEventManageBookingSheet(
                  context,
                  title: switch (status) {
                    EventPageStatus(
                      kind: EventPageStatusKind.waitlisted ||
                          EventPageStatusKind.requested,
                      :final title,
                    ) =>
                      title,
                    _ when state.yourBooking.canLeave =>
                      l10n.eventPageManageTitle,
                    _ => l10n.eventPagePreferencesTitle,
                  },
                  booking: booking,
                ),
              ),
        onOpenChat: () => unawaited(
          context.pushNamed(
            Routes.eventChatScreen.name,
            pathParameters: {'eventId': event.id},
          ),
        ),
        onRetryChat: () => ref.invalidate(eventChatAccessProvider(event.id)),
        enableMapNetworkTiles: widget.enableMapNetworkTiles,
        onOpenOrganizer: () => _openOrganizer(event.organizerId, isHostApp),
        onOpenMap: () => _openMap(event.id),
        onOpenEvent: (other) => _openEvent(other, isHostApp),
        onOpenCompanion: () => openCompanion(context, event, over: over),
        onInvite: shareEvent,
        onWriteReview: socialState.reviews.canWrite ? writeReview : null,
        onRespondToReview: socialState.reviews.canRespond
            ? (Review review) => unawaited(openReviewReply(context, review))
            : null,
        messagePending: messaging.isPending,
        messageFailure: _messagedHost ? failedMutationError(messaging) : null,
        onMessageHost:
            !hostState.canMessage || hostUid == null || hostOrganizerId == null
            ? null
            : () {
                if (_finishesProfileFirst(
                  ProfileCompletionReason.message,
                  profile: reviewer,
                  now: now,
                )) {
                  return;
                }
                unawaited(
                  _messageHost(
                    context,
                    organizerId: hostOrganizerId,
                    hostUid: hostUid,
                    eventId: widget.eventId,
                  ),
                );
              },
      );
    } else if (vmState.isLoading) {
      title = opening?.title;
      overPhoto = true;
      body = EventDetailLoadingBody(opening: opening);
    } else if (vmState.hasError) {
      missing = catchDataFailed(
        context,
        vmState.error!,
        failed: l10n.eventPageFailed,
        errorContext: AppErrorContext.event,
        onRetry: () =>
            ref.retryFailedReads(vmState.error, composition: viewModel),
      );
    }

    // A subject bar over the bleed photo on phones, a tool bar from medium
    // and whenever there is no photo to float over.
    final compact = CatchWindowSize.fromWidth(
      MediaQuery.sizeOf(context).width,
    ).isCompact;
    final toggleSaved = onToggleSaved;
    final share = onShare;
    final addToCalendar = onAddToCalendar;
    return CatchRoot(
      // The event page always speaks in the guests' voice, also where quiet
      // Host opens it as a preview.
      register: CatchRegister.app,
      child: CatchViewport.box(
        builder: (context, page) {
          // With two columns the booking stands beside the event, not in a bar.
          // The screen keeps clear of a cutout at either side.
          final width = page.width - MediaQuery.paddingOf(context).horizontal;
          final dockContent = CatchPageBody.hasAsideAt(width) ? null : dock;
          return CatchScreen(
            key: const ValueKey<String>('event_detail.scroll_view'),
            topBar: CatchTopBar(
              variant: compact && overPhoto
                  ? CatchTopBarVariant.subject
                  : CatchTopBarVariant.tool,
              // A phone's bar names the event once its heading has scrolled away;
              // beside a heading in view the bar would only say it again.
              title: compact ? title : null,
              back: CatchTopBarBack(label: l10n.eventPageBack),
              actions: [
                if (toggleSaved != null)
                  CatchIconAction.toolbar(
                    key: const ValueKey<String>('event-detail-save'),
                    icon: isSaved
                        ? CatchIcons.bookmarkSaved
                        : CatchIcons.bookmark,
                    tooltip: isSaved ? l10n.eventPageSaved : l10n.eventPageSave,
                    onPressed: savePending ? null : toggleSaved,
                  ),
                if (addToCalendar != null && !calendarInStatus)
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
            body:
                body ??
                CatchDataBody<void>(
                  data: missing,
                  sample: null,
                  sectionsBuilder: (_) => const [],
                ),
            // Save is an icon in the bar, with nothing over it, so what failed
            // stands at the bottom, in view wherever the page is scrolled to.
            dock: dockContent == null
                ? barFailure == null
                      ? null
                      : CatchDock.custom(child: barFailure)
                : CatchDock(
                    primary: dockContent.primary,
                    secondary: dockContent.secondary,
                    summary: dockContent.summary,
                    header: barFailure == null
                        ? dockContent.header
                        : CatchStack(
                            children: [?dockContent.header, barFailure],
                          ),
                    footer: dockContent.footer,
                  ),
          );
        },
      ),
    );
  }

  /// What this guest can open or change: the companion, the chat, and their
  /// message, privacy and cancelling options.
  EventPageYourBooking _yourBookingFor(
    EventDetailDock booking, {
    required EventPageStatus? status,
    required bool invite,
    required bool companion,
    required bool canLeave,
  }) {
    final chat = ref.watch(eventChatAccessProvider(booking.event.id));
    final standing = booking.participation?.status;
    final hasPlace = eventDetailHoldsPlace(booking.participation);
    return EventPageYourBooking(
      companion: companion,
      arrived:
          standing == .attended ||
          !booking.now!.isBefore(booking.event.startTime),
      invite: invite,
      chat: switch (chat) {
        AsyncValue(value: EventChatAccess(isRoomOpen: true)) =>
          EventPageChat.open,
        // Someone without a place is refused, and sees nothing about it.
        AsyncValue(hasValue: false, hasError: true, :final error)
            when hasPlace &&
                error is! PermissionException &&
                error is! DocumentNotFoundException =>
          EventPageChat.failed,
        _ => EventPageChat.hidden,
      },
      // A waiting guest gives their request back from the status block.
      canLeave: hasPlace && canLeave,
      // Messages and the choice to be shown to others stay here to change
      // after the booking is gone. A waiting guest has them in the same sheet.
      preferences: switch (status?.kind) {
        EventPageStatusKind.waitlisted ||
        EventPageStatusKind.requested => false,
        _ => standing != null || resolveCrossPathsConsent(booking).visible,
      },
    );
  }

  /// The booking dock for this guest: sign in, finish the booking profile,
  /// or book, in that order. Null when there is nothing to do.
  EventDockContent? _dockFor({
    required Event event,
    required UserProfile? userProfile,
    required bool isAuthenticated,
    required EventDetailDock? booking,
    required EventPagePrice price,
    required DateTime now,
  }) {
    if (!isAuthenticated) {
      return EventBookingDock(
        label: context.l10n.eventsEventDetailBodyLabelSignInToBook,
        price: price,
        onPressed: () => _openEventSignIn(context, from: _ownLocation()),
      ).content;
    }
    if (booking == null ||
        !eventDetailHasBookingReadyProfile(
          userProfile,
          now: now,
          event: event,
        )) {
      return EventBookingDock(
        label: context.l10n.eventsEventDetailScreenLabelCompleteBookingProfile,
        price: price,
        onPressed: () => _openEventProfileCompletion(
          context,
          event: event,
          from: _ownLocation(),
        ),
      ).content;
    }
    return resolveBookingDock(booking);
  }

  void _listenToBookingOutcomes(Event event) {
    void listen(Mutation<bool> mutation, {VoidCallback? onStarted}) {
      ref.listen(mutation, (prev, next) {
        if (prev?.isPending != true && next.isPending) {
          _logEventStep(AnalyticsEvents.eventBookingStarted, event);
          onStarted?.call();
        }
        if (prev?.isPending != true) return;
        if (next.hasError) {
          _logEventStep(AnalyticsEvents.eventBookingFailed, event);
        }
        // A guest who closed the payment step has no place to confirm.
        if (next case MutationSuccess(value: true)) {
          _logEventStep(AnalyticsEvents.eventBooked, event);
          final attribution = _crossPathsAttribution;
          if (attribution != null) {
            _logCrossPathsBooking(
              AnalyticsEvents.crossPathsBookingCompleted,
              event,
              attribution,
            );
          }
          showCatchNotice(
            context,
            context.l10n.eventsEventDetailScreenVisiblecopyBookingConfirmed,
          );
        }
      });
    }

    listen(
      EventBookingController.bookMutation(event.id),
      onStarted: () {
        final attribution = _crossPathsAttribution;
        if (attribution == null) return;
        _logCrossPathsBooking(
          AnalyticsEvents.crossPathsBookingStarted,
          event,
          attribution,
        );
      },
    );
    listen(EventBookingController.acceptWaitlistOfferMutation(event.id));
    ref.listen(EventBookingController.cancelMutation(event.id), (prev, next) {
      if (prev?.isPending == true && next.isSuccess) {
        showCatchNotice(
          context,
          context.l10n.eventsEventDetailScreenVisiblecopyBookingCancelled,
        );
      }
    });
  }

  bool get _initialEventMatchesRoute =>
      widget.initialEvent != null &&
      widget.initialEvent!.id == widget.eventId &&
      widget.initialEvent!.organizerId == widget.organizerId;
}

/// Keeps Event Detail inside the runtime's route family. In particular, a
/// host preview must never navigate to the consumer-only organizer route.
Routes eventDetailOrganizerRouteFor({required bool isHostApp}) =>
    isHostApp ? Routes.hostOrganizerDetailScreen : Routes.organizerDetailScreen;

CatchAsyncState<T> _catchAsyncState<T>(AsyncValue<T> value) {
  return catchAsyncStateFromAsyncValue(value);
}
