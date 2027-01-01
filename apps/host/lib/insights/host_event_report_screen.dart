import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/host_event_manage_controller.dart';
import 'package:catch_host_app/insights/host_event_report_body.dart';
import 'package:catch_host_app/insights/host_event_report_photos_section.dart';
import 'package:catch_host_app/insights/host_event_report_state.dart';
import 'package:catch_host_app/insights/host_insights_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/reviews/review_reply_screen.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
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
class HostEventReportScreen extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final request = HostEventReportRequest(
      event: event,
      now: now ?? DateTime.now(),
      cityName: organizer.location,
    );
    final state = ref.watch(hostEventReportControllerProvider(request));
    // The payments file adds a choice for the owner: it stays hidden until
    // the signed-in account is known.
    final uid = catchAsyncStateFromAsyncValue(ref.watch(uidProvider)).value;
    final isOwner = organizer.isOwnedBy(uid);
    final downloadMutations = [
      HostEventManageController.shareOpsReportMutation,
      HostEventManageController.shareRevenueReportMutation,
    ];
    final downloadError = [
      for (final mutation in downloadMutations)
        ?failedMutationError(ref.watch(mutation)),
    ].firstOrNull;
    Future<void> share(HostEventReportState state) {
      final l10n = context.l10n;
      final origin = _origin(context);
      return ref
          .read(externalShareControllerProvider)
          .shareText(
            subject: event.title,
            text: switch (state.newFaces) {
              final newFaces? => l10n.hostEventReportShareText(
                event: event.title,
                came: state.came ?? 0,
                newFaces: newFaces,
              ),
              null => l10n.hostEventReportShareCame(
                event: event.title,
                came: state.came ?? 0,
              ),
            },
            origin: origin,
          );
    }

    Future<void> downloadReport(HostEventReportDownload download) async {
      final origin = _origin(context);
      for (final mutation in downloadMutations) {
        mutation.reset(ref);
      }
      try {
        switch (download) {
          case HostEventReportDownload.guestList:
            await HostEventManageController.shareOpsReportMutation.run(
              ref,
              (tx) => tx
                  .get(hostEventManageActionsProvider)
                  .shareOpsReport(event: event, origin: origin),
            );
          case HostEventReportDownload.payments:
            await HostEventManageController.shareRevenueReportMutation.run(
              ref,
              (tx) => tx
                  .get(hostEventManageActionsProvider)
                  .shareRevenueReport(event: event, origin: origin),
            );
        }
      } on Object {
        // The report says it above the downloads.
      }
    }

    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-event-report-scroll-view'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          back: CatchTopBarBack(onPressed: onBack),
          actions: [
            CatchIconAction.toolbar(
              key: const ValueKey<String>('host-event-report-share'),
              icon: CatchIcons.share,
              tooltip: l10n.hostEventReportShare,
              onPressed: state.status == HostEventReportStatus.content
                  ? () => unawaited(share(state))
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
                downloads: [
                  HostEventReportDownload.guestList,
                  // The server gives payments to the organizer's owner alone.
                  if (isOwner) HostEventReportDownload.payments,
                ],
                onAllReviews: () => context.pushNamed(
                  Routes.hostEventReviewsScreen.name,
                  pathParameters: {
                    'organizerId': organizer.id,
                    'eventId': event.id,
                  },
                  extra: event,
                ),
                onReview: (review) =>
                    unawaited(openReviewReply(context, review)),
                onInviteAll: () => context.pushNamed(
                  Routes.hostInboxScreen.name,
                  queryParameters: {'eventId': event.id},
                  extra: organizer,
                ),
                onChoose: () => context.pushNamed(
                  Routes.hostAudienceScreen.name,
                  queryParameters: {'organizerId': organizer.id},
                ),
                onDownload: (download) => unawaited(downloadReport(download)),
                downloadError: downloadError,
                photos: HostEventReportPhotosSection(eventId: event.id),
              ),
      ),
    );
  }

  Rect? _origin(BuildContext context) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }
}
