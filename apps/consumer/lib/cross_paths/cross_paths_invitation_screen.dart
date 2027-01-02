import 'dart:async';

import 'package:catch_account/data/auth_repository.dart' show uidProvider;
import 'package:catch_connections/data/cross_paths_repository.dart';
import 'package:catch_connections/domain/cross_paths_invitation.dart';
import 'package:catch_connections/domain/cross_paths_pair_hold.dart';
import 'package:catch_consumer_app/cross_paths/cross_paths_invitation_controller.dart';
import 'package:catch_consumer_app/cross_paths/widgets/cross_paths_invitation_action_row.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_formatters.dart';
import 'package:catch_events/parts/event_catch_format.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/analytics/app_analytics.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/firebase/permission_fallback.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_profiles/data/public_profile_repository.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// An invitation with everything its page shows.
typedef _Invited = ({
  CrossPathsInvitation invitation,
  PublicProfile profile,
  Event event,
  String uid,
  CrossPathsPairHold? pairHold,
});

class CrossPathsInvitationScreen extends ConsumerWidget {
  const CrossPathsInvitationScreen({super.key, required this.invitationId});

  final String invitationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saving = catchAsyncStateFromAsyncValue(
      ref.watch(crossPathsInvitationControllerProvider),
    );
    final busy = saving.isFetching;
    final answers = ref.read(crossPathsInvitationControllerProvider.notifier);
    final analytics = ref.read(appAnalyticsProvider);
    CatchData<_Invited?> read() {
      final invitationRead = watchCrossPathsInvitationProvider(invitationId);
      final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider));
      final invited = catchAsyncStateFromAsyncValue(ref.watch(invitationRead));
      CatchData<_Invited?> failed(Object error, VoidCallback onRetry) =>
          catchDataFailed(
            context,
            error,
            failed: context.l10n.crossPathsInvitationScreenFailedTitle,
            onRetry: onRetry,
          );
      // Until the account is known, nothing says whose invitation this is.
      if (uid.isLoading) return const CatchData.loading();
      if (uid.error case final error? when uid.hasError) {
        return failed(error, () => ref.invalidate(uidProvider));
      }
      // The rules refuse an invitation that is gone or someone else's, also
      // one that was open on this page: then nothing of it stays.
      if (invited.error case final error?) {
        if (isPermissionDenied(error)) return _unavailable(context);
        if (!invited.isFetching) {
          return failed(error, () => ref.invalidate(invitationRead));
        }
      }
      if (!invited.hasData) return const CatchData.loading();
      final invitation = invited.value;
      final viewer = uid.value;
      if (invitation == null ||
          viewer == null ||
          !invitation.participantIds.contains(viewer)) {
        return _unavailable(context);
      }
      final profileRead = watchPublicProfileProvider(
        invitation.senderUid == viewer
            ? invitation.recipientUid
            : invitation.senderUid,
      );
      final eventRead = watchEventProvider(invitation.eventId);
      final holdRead = switch (invitation.pairHoldId) {
        final id? => watchCrossPathsPairHoldProvider(id),
        null => null,
      };
      final profile = catchAsyncStateFromAsyncValue(ref.watch(profileRead));
      final event = catchAsyncStateFromAsyncValue(ref.watch(eventRead));
      final hold = holdRead == null
          ? null
          : catchAsyncStateFromAsyncValue(ref.watch(holdRead));
      // A person who blocked the viewer, or is gone, can't be read either.
      if ([
        profile,
        event,
        ?hold,
      ].any((read) => read.error != null && isPermissionDenied(read.error!))) {
        return _unavailable(context);
      }
      if (profile.isLoading || event.isLoading || (hold?.isLoading ?? false)) {
        return const CatchData.loading();
      }
      if (profile.hasError || event.hasError || (hold?.hasError ?? false)) {
        return failed(profile.error ?? event.error ?? hold!.error!, () {
          ref.invalidate(profileRead);
          ref.invalidate(eventRead);
          if (holdRead != null) ref.invalidate(holdRead);
        });
      }
      return switch ((profile.value, event.value)) {
        (final profile?, final event?) => CatchData.ready((
          invitation: invitation,
          profile: profile,
          event: event,
          uid: viewer,
          pairHold: hold?.value,
        )),
        _ => _unavailable(context),
      };
    }

    return CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: context.l10n.crossPathsInvitationScreenTitle,
          back: const CatchTopBarBack(),
        ),
        body: CatchDataBody<_Invited?>(
          data: read(),
          lane: CatchPageBodySize.reading,
          // No stand-in for a person and an event: the builder draws the
          // usual shape itself.
          sample: null,
          sectionsBuilder: (shown) => [
            CatchPolaroid(
              media: switch (shown?.profile.primaryPhotoThumbnailUrl) {
                final photo? => CatchNetworkImage(photo),
                null => CatchImageFallbackSurface(icon: CatchIcons.person),
              },
              kicker: context.l10n.crossPathsExploreCardLabelCrossPaths,
              name: shown == null
                  ? CatchSkeleton.samplePersonName
                  : '${shown.profile.name}, ${shown.profile.age}',
              meta: shown == null
                  ? CatchSkeleton.sampleDescriptionText
                  : _statusCopy(context, shown),
              showArrow: true,
              onTap: shown == null
                  ? null
                  : () => context.pushNamed(
                      Routes.publicProfileScreen.name,
                      pathParameters: {'uid': shown.profile.uid},
                      extra: shown.profile,
                    ),
            ),
            CatchSection(
              children: [
                if (shown == null)
                  const CatchEventRow(
                    title: CatchSkeleton.sampleRecordTitle,
                    date: CatchIndexRowDate(day: 'Jun', date: '12'),
                    support: CatchSkeleton.sampleSupportingText,
                    onTap: null,
                  )
                else
                  CatchEventRow(
                    key: const ValueKey('cross-paths-invitation-event'),
                    title: shown.event.title,
                    date: CatchIndexRowDate(
                      day: EventFormatters.shortMonth(
                        shown.event.localStartTime,
                      ),
                      date: '${shown.event.localStartTime.day}',
                      format: catchFormatForActivity(shown.event.activityKind),
                    ),
                    support:
                        '${EventFormatters.shortWeekday(shown.event.localStartTime)}, '
                        '${EventFormatters.time(shown.event.localStartTime)} · '
                        '${shown.event.meetingPoint}',
                    onTap: () => context.pushNamed(
                      Routes.eventDetailScreen.name,
                      pathParameters: shown.event.detailRouteParameters,
                      extra: shown.event,
                    ),
                  ),
              ],
            ),
            if (shown != null && shown.pairHold != null)
              _PairHoldPanel(
                hold: shown.pairHold!,
                event: shown.event,
                currentUid: shown.uid,
              ),
            if (shown != null)
              CatchStack(
                children: [
                  if (saving.error case final error? when !busy)
                    CatchLocalizedErrorBanner(
                      writeFailure(error),
                      context: AppErrorContext.explore,
                    ),
                  CrossPathsInvitationActionRow(
                    invitation: shown.invitation,
                    isRecipient: shown.invitation.recipientUid == shown.uid,
                    loading: busy,
                    onRespond: (accept) => _respond(
                      context,
                      shown.invitation,
                      answers,
                      analytics,
                      accept: accept,
                    ),
                    onCancel: () =>
                        _cancel(shown.invitation, answers, analytics),
                    onOpenPlan: switch (shown.invitation.conversationId) {
                      final conversation? => () => context.pushNamed(
                        Routes.chatScreen.name,
                        pathParameters: {'matchId': conversation},
                      ),
                      null => null,
                    },
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  /// An invitation that is gone, or that belongs to someone else.
  CatchData<_Invited?> _unavailable(BuildContext context) => CatchData.empty(
    CatchEmptyState(
      icon: CatchIcons.noResults,
      title: context.l10n.crossPathsInvitationScreenUnavailableTitle,
      message: context.l10n.crossPathsInvitationScreenUnavailableBody,
      actions: const [CatchErrorBackButton()],
    ),
  );

  String _statusCopy(BuildContext context, _Invited shown) =>
      switch (shown.invitation.status) {
        CrossPathsInvitationStatus.pending =>
          shown.invitation.recipientUid == shown.uid
              ? context.l10n.crossPathsInvitationScreenIncomingBody
              : context.l10n.crossPathsInvitationScreenOutgoingBody,
        CrossPathsInvitationStatus.accepted =>
          shown.pairHold?.status == CrossPathsPairHoldStatus.active
              ? context.l10n.crossPathsPairInventoryStatusHeldNotBooked
              : context.l10n.crossPathsInvitationScreenAcceptedBody,
        _ => context.l10n.crossPathsInvitationStatusClosed,
      };

  Future<void> _respond(
    BuildContext context,
    CrossPathsInvitation invitation,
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
    CrossPathsInvitation invitation,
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
                : hold.status == CrossPathsPairHoldStatus.confirmed
                ? context.l10n.crossPathsPairInventoryStatusBooked
                : context.l10n.crossPathsPairInventoryStatusNoLongerHeld,
            variant: CatchTextVariant.titleBar,
            tone: CatchTextTone.primary,
          ),
          if (hold.status != CrossPathsPairHoldStatus.confirmed)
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
