import 'dart:async';

import 'package:catch_account/data/auth_repository.dart' show uidProvider;
import 'package:catch_connections/data/cross_paths_repository.dart';
import 'package:catch_connections/domain/cross_paths_invitation.dart';
import 'package:catch_connections/domain/cross_paths_pair_hold.dart';
import 'package:catch_consumer_app/cross_paths/cross_paths_invitation_controller.dart';
import 'package:catch_consumer_app/cross_paths/cross_paths_invitation_unavailable_state.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_extensions.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/firebase/permission_fallback.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/public_profile_repository.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class CrossPathsInvitationScreen extends ConsumerWidget {
  const CrossPathsInvitationScreen({super.key, required this.invitationId});

  final String invitationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invitationAsync = ref.watch(
      watchCrossPathsInvitationProvider(invitationId),
    );
    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: context.l10n.crossPathsInvitationScreenTitle,
          back: const CatchTopBarBack(),
        ),
        body: CatchPageBody.screen(
          child: invitationAsync.when(
            loading: () => const CatchLoadingIndicator(),
            // The rules refuse an invitation that is gone or someone else's.
            error: (error, _) => isPermissionDenied(error)
                ? const CrossPathsInvitationUnavailableState()
                : CatchLocalizedErrorState(
                    error,
                    onRetry: () => ref.invalidate(
                      watchCrossPathsInvitationProvider(invitationId),
                    ),
                  ),
            data: (invitation) => invitation == null
                ? const CrossPathsInvitationUnavailableState()
                : _InvitationDetail(invitation: invitation),
          ),
        ),
      ),
    );
  }
}

class _InvitationDetail extends ConsumerWidget {
  const _InvitationDetail({required this.invitation});

  final CrossPathsInvitation invitation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uidAsync = ref.watch(uidProvider);
    final uid = catchAsyncStateFromAsyncValue(uidAsync).value;
    if (uid == null || !invitation.participantIds.contains(uid)) {
      return const CrossPathsInvitationUnavailableState();
    }
    final otherUid = invitation.senderUid == uid
        ? invitation.recipientUid
        : invitation.senderUid;
    final profileAsync = ref.watch(watchPublicProfileProvider(otherUid));
    final eventAsync = ref.watch(watchEventProvider(invitation.eventId));
    final pairHoldAsync = invitation.pairHoldId == null
        ? const AsyncValue<CrossPathsPairHold?>.data(null)
        : ref.watch(watchCrossPathsPairHoldProvider(invitation.pairHoldId!));
    final profileState = catchAsyncStateFromAsyncValue(profileAsync);
    final eventState = catchAsyncStateFromAsyncValue(eventAsync);
    final pairHoldState = catchAsyncStateFromAsyncValue(pairHoldAsync);
    if (profileState.isLoading ||
        eventState.isLoading ||
        pairHoldState.isLoading) {
      return const CatchLoadingIndicator();
    }
    if (profileState.hasError ||
        eventState.hasError ||
        pairHoldState.hasError) {
      return CatchLocalizedErrorState(
        profileState.error ?? eventState.error ?? pairHoldState.error!,
        onRetry: () {
          ref.invalidate(watchPublicProfileProvider(otherUid));
          ref.invalidate(watchEventProvider(invitation.eventId));
          if (invitation.pairHoldId != null) {
            ref.invalidate(
              watchCrossPathsPairHoldProvider(invitation.pairHoldId!),
            );
          }
        },
      );
    }
    final profile = profileState.value;
    final event = eventState.value;
    if (profile == null || event == null) {
      return const CrossPathsInvitationUnavailableState();
    }
    return _InvitationDetailBody(
      invitation: invitation,
      profile: profile,
      event: event,
      currentUid: uid,
      pairHold: pairHoldState.value,
    );
  }
}

class _InvitationDetailBody extends ConsumerWidget {
  const _InvitationDetailBody({
    required this.invitation,
    required this.profile,
    required this.event,
    required this.currentUid,
    required this.pairHold,
  });

  final CrossPathsInvitation invitation;
  final PublicProfile profile;
  final Event event;
  final String currentUid;
  final CrossPathsPairHold? pairHold;

  bool get isRecipient => invitation.recipientUid == currentUid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mutation = ref.watch(crossPathsInvitationControllerProvider);
    final invitationController = ref.read(
      crossPathsInvitationControllerProvider.notifier,
    );
    final analytics = ref.read(appAnalyticsProvider);
    final photo = profile.primaryPhotoThumbnailUrl;
    return CatchSectionList.responsive(
      emptyStateOmitted: true,
      sectionGap: CatchSpacing.s4,
      items: [
        CatchSectionListItem(
          child: CatchPolaroid(
            media: photo == null
                ? CatchImageFallbackSurface(icon: CatchIcons.person)
                : CatchNetworkImage(photo),
            kicker: context.l10n.crossPathsExploreCardLabelCrossPaths,
            name: '${profile.name}, ${profile.age}',
            meta: _statusCopy(context),
            showArrow: true,
            onTap: () => context.pushNamed(
              Routes.publicProfileScreen.name,
              pathParameters: {'uid': profile.uid},
              extra: profile,
            ),
          ),
        ),
        CatchSectionListItem(
          child: CatchSection(
            children: [
              CatchEventRow(
                key: const ValueKey('cross-paths-invitation-event'),
                title: event.title,
                date: CatchIndexRowDate(
                  day: EventFormatters.shortMonth(event.localStartTime),
                  date: '${event.localStartTime.day}',
                  format: catchFormatForActivity(event.activityKind),
                ),
                support:
                    '${EventFormatters.shortWeekday(event.localStartTime)}, '
                    '${EventFormatters.time(event.localStartTime)} · '
                    '${event.meetingPoint}',
                onTap: () => context.pushNamed(
                  Routes.eventDetailScreen.name,
                  pathParameters: event.detailRouteParameters,
                  extra: event,
                ),
              ),
            ],
          ),
        ),
        if (pairHold != null)
          CatchSectionListItem(
            child: _PairHoldPanel(
              hold: pairHold!,
              event: event,
              currentUid: currentUid,
            ),
          ),
        CatchSectionListItem(
          child: CatchStack(
            children: [
              if (mutation.error case final error? when !mutation.isLoading)
                CatchLocalizedErrorBanner(
                  writeFailure(error),
                  context: AppErrorContext.explore,
                ),
              _InvitationActions(
                invitation: invitation,
                isRecipient: isRecipient,
                loading: mutation.isLoading,
                onRespond: (accept) => _respond(
                  context,
                  invitationController,
                  analytics,
                  accept: accept,
                ),
                onCancel: () =>
                    _cancel(context, invitationController, analytics),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _statusCopy(BuildContext context) => switch (invitation.status) {
    CrossPathsInvitationStatus.pending =>
      isRecipient
          ? context.l10n.crossPathsInvitationScreenIncomingBody
          : context.l10n.crossPathsInvitationScreenOutgoingBody,
    CrossPathsInvitationStatus.accepted =>
      pairHold?.status == CrossPathsPairHoldStatus.active
          ? context.l10n.crossPathsPairInventoryStatusHeldNotBooked
          : context.l10n.crossPathsInvitationScreenAcceptedBody,
    _ => context.l10n.crossPathsInvitationStatusClosed,
  };

  Future<void> _respond(
    BuildContext context,
    CrossPathsInvitationController invitationController,
    AppAnalytics analytics, {
    required bool accept,
  }) async {
    try {
      final receipt = await invitationController.respond(
        invitationId: invitation.id,
        accept: accept,
      );
      analytics.logEvent(
        accept
            ? AnalyticsEvents.crossPathsInvitationAccepted
            : AnalyticsEvents.crossPathsInvitationDeclined,
        parameters: {AnalyticsParameters.eventId: invitation.eventId},
      );
      if (context.mounted && accept && receipt.conversationId != null) {
        context.goNamed(
          Routes.chatScreen.name,
          pathParameters: {'matchId': receipt.conversationId!},
        );
      }
    } on Object {
      // The notice over the buttons says why.
    }
  }

  Future<void> _cancel(
    BuildContext context,
    CrossPathsInvitationController invitationController,
    AppAnalytics analytics,
  ) async {
    try {
      await invitationController.cancel(invitation.id);
      analytics.logEvent(
        AnalyticsEvents.crossPathsInvitationCancelled,
        parameters: {AnalyticsParameters.eventId: invitation.eventId},
      );
    } on Object {
      // The notice over the buttons says why.
    }
  }
}

/// The answer to an invitation. Only the button that was pressed changes
/// while it saves; the other waits without changing its look.
class _InvitationActions extends StatefulWidget {
  const _InvitationActions({
    required this.invitation,
    required this.isRecipient,
    required this.loading,
    required this.onRespond,
    required this.onCancel,
  });

  final CrossPathsInvitation invitation;
  final bool isRecipient;
  final bool loading;
  final ValueChanged<bool> onRespond;
  final VoidCallback onCancel;

  @override
  State<_InvitationActions> createState() => _InvitationActionsState();
}

class _InvitationActionsState extends State<_InvitationActions> {
  bool _accepting = false;

  void _respond(bool accept) {
    if (widget.loading) return;
    setState(() => _accepting = accept);
    widget.onRespond(accept);
  }

  @override
  Widget build(BuildContext context) {
    final invitation = widget.invitation;
    final loading = widget.loading;
    if (invitation.status == CrossPathsInvitationStatus.pending &&
        widget.isRecipient) {
      return CatchStack(
        children: [
          CatchButton(
            label: context.l10n.crossPathsInvitationScreenActionAccept,
            fullWidth: true,
            status: loading && _accepting
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: () => _respond(true),
          ),
          CatchButton(
            label: context.l10n.crossPathsInvitationScreenActionDecline,
            fullWidth: true,
            variant: CatchButtonVariant.secondary,
            status: loading && !_accepting
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: () => _respond(false),
          ),
        ],
      );
    }
    if (invitation.status == CrossPathsInvitationStatus.pending) {
      return CatchButton(
        label: context.l10n.crossPathsInvitationActionCancel,
        fullWidth: true,
        status: (loading) ? CatchButtonStatus.loading : CatchButtonStatus.idle,
        variant: CatchButtonVariant.secondary,
        onPressed: widget.onCancel,
      );
    }
    if (invitation.status == CrossPathsInvitationStatus.accepted) {
      return CatchStack(
        children: [
          CatchButton(
            label: context.l10n.crossPathsInvitationActionOpenPlan,
            fullWidth: true,
            onPressed: invitation.conversationId == null
                ? null
                : () => context.pushNamed(
                    Routes.chatScreen.name,
                    pathParameters: {'matchId': invitation.conversationId!},
                  ),
          ),
          CatchButton(
            label: context.l10n.crossPathsInvitationScreenActionCancelPlan,
            fullWidth: true,
            variant: CatchButtonVariant.secondary,
            status: (loading)
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: widget.onCancel,
          ),
        ],
      );
    }
    return const SizedBox.shrink();
  }
}

class _PairHoldPanel extends ConsumerStatefulWidget {
  const _PairHoldPanel({
    required this.hold,
    required this.event,
    required this.currentUid,
  });

  final CrossPathsPairHold hold;
  final Event event;
  final String currentUid;

  @override
  ConsumerState<_PairHoldPanel> createState() => _PairHoldPanelState();
}

class _PairHoldPanelState extends ConsumerState<_PairHoldPanel> {
  Timer? _timer;
  bool _booking = false;
  Object? _bookingError;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(CatchMotion.authOtpResendCooldown, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hold = widget.hold;
    final remaining = hold.expiresAt.difference(DateTime.now());
    final minutes = remaining.inMinutes.clamp(0, 999);
    final isRequester = hold.requesterUid == widget.currentUid;
    final active = hold.status.isActive && remaining > Duration.zero;
    return CatchSurface(
      child: CatchStack(
        children: [
          CatchText(
            active
                ? context.l10n.crossPathsPairInventoryStatusHeldNotBooked
                : context.l10n.crossPathsPairInventoryStatusNoLongerHeld,
            variant: CatchTextVariant.titleBar,
            tone: CatchTextTone.primary,
          ),
          CatchText(
            active
                ? context.l10n.crossPathsPairInventoryHoldCountdown(
                    minutes: minutes,
                  )
                : context.l10n.crossPathsPairInventoryHoldEndedBody,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          CatchText(
            context.l10n.crossPathsPairInventoryBookingStates(
              viewerStatus: _bookingStatusLabel(
                context,
                isRequester
                    ? hold.requesterBookingStatus
                    : hold.attendeeBookingStatus,
              ),
              otherStatus: _bookingStatusLabel(
                context,
                isRequester
                    ? hold.attendeeBookingStatus
                    : hold.requesterBookingStatus,
              ),
            ),
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          ),
          if (active && isRequester) ...[
            if (_bookingError case final error?) ...[
              CatchLocalizedErrorBanner(
                error,
                context: AppErrorContext.explore,
              ),
            ],
            CatchButton(
              key: const ValueKey('cross-paths-pair-complete-booking'),
              label: context.l10n.crossPathsPairInventoryActionCompleteBooking,
              fullWidth: true,
              status: (_booking)
                  ? CatchButtonStatus.loading
                  : CatchButtonStatus.idle,
              onPressed: _completeBooking,
            ),
          ] else if (active) ...[
            CatchText(
              context.l10n.crossPathsPairInventoryWaitingForRequester,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ] else ...[
            CatchButton(
              label: context.l10n.crossPathsExploreCardActionSeeEvent,
              fullWidth: true,
              variant: CatchButtonVariant.secondary,
              onPressed: () => context.pushNamed(
                Routes.eventDetailScreen.name,
                pathParameters: {
                  'organizerId': widget.event.organizerId,
                  'eventId': widget.event.id,
                },
                extra: widget.event,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _bookingStatusLabel(BuildContext context, String status) {
    return switch (status.trim().toLowerCase()) {
      'held' => context.l10n.crossPathsPairInventoryBookingStatusHeld,
      'confirmed' ||
      'signedup' => context.l10n.crossPathsPairInventoryBookingStatusConfirmed,
      _ => context.l10n.crossPathsPairInventoryBookingStatusNotBooked,
    };
  }

  Future<void> _completeBooking() async {
    setState(() {
      _booking = true;
      _bookingError = null;
    });
    try {
      // provider-graph: ownership-widget-async:_PairHoldPanelState._completeBooking:await:crossPathsInvitationControllerProvider.completePairBooking watch CAT156 -- Existing bounded review signal at _PairHoldPanelState._completeBooking (await:crossPathsInvitationControllerProvider.completePairBooking). The method combines local completion publication with an awaited provider seam or declared Future callback. Its mutated fields/caller contract need focused classification: navigation, form/media/animation feedback may be mechanical, while loaded data, authorization, server pending/error or retry identity need a generated owner. This watch disposition does not certify compliance or declare a confirmed violation; inspect the exact responsibility before its CAT156 migration.
      await ref
          .read(crossPathsInvitationControllerProvider.notifier)
          .completePairBooking(hold: widget.hold, event: widget.event);
      if (mounted) {
        showCatchNotice(
          context,
          context.l10n.crossPathsPairInventoryBookingStarted,
        );
      }
    } on Object catch (error) {
      if (mounted) setState(() => _bookingError = writeFailure(error));
    } finally {
      if (mounted) setState(() => _booking = false);
    }
  }
}
