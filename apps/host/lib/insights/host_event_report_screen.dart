import 'dart:async';

import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/pages/reviews/reviews_section.dart';
import 'package:catch_host_app/events/attendance_sheet_view_model.dart';
import 'package:catch_host_app/events/host_event_manage_controller.dart';
import 'package:catch_host_app/insights/host_event_report_body.dart';
import 'package:catch_host_app/insights/host_event_report_photos_section.dart';
import 'package:catch_host_app/insights/host_event_report_state.dart';
import 'package:catch_host_app/insights/host_insights_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The report for one event after it ends: how it went, what guests said,
/// bringing them back to the next event, and the guest and payment exports.
///
/// It watches [hostEventReportControllerProvider] and turns the body's
/// callbacks into the existing commands: messages to the event's guests,
/// the audience picker, the event's workspace for every review, and the
/// guest-list and payments exports.
class HostEventReportScreen extends ConsumerStatefulWidget {
  const HostEventReportScreen({
    super.key,
    required this.organizer,
    required this.event,
    this.onBack,
    this.now,
  });

  final Organizer organizer;
  final Event event;

  /// Null pops the nearest navigator.
  final VoidCallback? onBack;

  /// A fixed clock for previews and tests; null reads the time.
  final DateTime? now;

  @override
  ConsumerState<HostEventReportScreen> createState() =>
      _HostEventReportScreenState();
}

class _HostEventReportScreenState extends ConsumerState<HostEventReportScreen> {
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final request = HostEventReportRequest(
      event: widget.event,
      now: widget.now ?? DateTime.now(),
      cityName: widget.organizer.location,
    );
    final state = ref.watch(hostEventReportControllerProvider(request));
    listenToCatchMutationErrors(
      context,
      ref,
      mutations: [
        HostEventManageController.shareOpsReportMutation,
        HostEventManageController.shareRevenueReportMutation,
      ],
      errorContext: AppErrorContext.event,
    );
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-event-report-scroll-view'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(onPressed: widget.onBack),
          actions: [
            CatchIconAction.toolbar(
              key: const ValueKey<String>('host-event-report-share'),
              icon: CatchIcons.share,
              tooltip: l10n.hostEventReportShare,
              onPressed: state.status == HostEventReportStatus.content
                  ? () => unawaited(_share(context, state))
                  : null,
            ),
          ],
        ),
        body: state.status == HostEventReportStatus.error
            ? CatchLocalizedErrorState(
                state.error!,
                context: AppErrorContext.event,
                onRetry: () => ref
                    .read(hostInsightsActionsProvider)
                    .retryEventReport(request),
              )
            : HostEventReportBody(
                state: state,
                onAllReviews: () => context.pushNamed(
                  Routes.hostEventReviewsScreen.name,
                  pathParameters: {
                    'organizerId': widget.organizer.id,
                    'eventId': widget.event.id,
                  },
                  extra: widget.event,
                ),
                onReview: (review) => unawaited(
                  showReviewResponseSheet(context: context, review: review),
                ),
                onInviteAll: () => context.pushNamed(
                  Routes.hostInboxScreen.name,
                  queryParameters: {'eventId': widget.event.id},
                  extra: widget.organizer,
                ),
                onChoose: () => context.pushNamed(
                  Routes.hostAudienceScreen.name,
                  queryParameters: {'organizerId': widget.organizer.id},
                ),
                onDownload: (download) =>
                    unawaited(_download(context, download)),
                photos: HostEventReportPhotosSection(eventId: widget.event.id),
              ),
      ),
    );
  }

  Future<void> _share(BuildContext context, HostEventReportState state) {
    final l10n = context.l10n;
    final origin = _origin(context);
    return ref
        .read(externalShareControllerProvider)
        .shareText(
          subject: widget.event.title,
          text: l10n.hostEventReportShareText(
            event: widget.event.title,
            came: state.came ?? 0,
            newFaces: state.newFaces ?? 0,
          ),
          origin: origin,
        );
  }

  Future<void> _download(
    BuildContext context,
    HostEventReportDownload download,
  ) async {
    final origin = _origin(context);
    final viewModel = AttendanceSheetViewModel(
      event: widget.event,
      attendeeIds: const [],
      attendedIds: const {},
      waitlistedIds: const [],
      profileIds: const [],
      participationsByUid: const {},
    );
    try {
      switch (download) {
        case HostEventReportDownload.guestList:
          await HostEventManageController.shareOpsReportMutation.run(
            ref,
            (tx) => tx
                .get(hostEventManageActionsProvider)
                .shareOpsReport(
                  viewModel: viewModel,
                  profiles: const {},
                  origin: origin,
                ),
          );
        case HostEventReportDownload.payments:
          await HostEventManageController.shareRevenueReportMutation.run(
            ref,
            (tx) => tx
                .get(hostEventManageActionsProvider)
                .shareRevenueReport(
                  viewModel: viewModel,
                  profiles: const {},
                  origin: origin,
                ),
          );
      }
    } on Object {
      // listenToCatchMutationErrors shows the failure.
    }
  }

  Rect? _origin(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}
