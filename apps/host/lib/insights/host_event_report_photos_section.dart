import 'dart:async';

import 'package:catch_host_app/insights/host_photos_ready_controller.dart';
import 'package:catch_host_app/insights/widgets/host_photos_ready_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/event/photos/event_photos_live_section.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The event report's photos for checked-in guests, with the row that tells
/// guests they are ready. The row stays out while messages to guests are off,
/// and until there is a photo guests can see. A viewer who may not see the
/// photos gets nothing.
class HostEventReportPhotosSection extends ConsumerStatefulWidget {
  const HostEventReportPhotosSection({super.key, required this.eventId});

  final String eventId;

  @override
  ConsumerState<HostEventReportPhotosSection> createState() =>
      _HostEventReportPhotosSectionState();
}

class _HostEventReportPhotosSectionState
    extends ConsumerState<HostEventReportPhotosSection> {
  @override
  Widget build(BuildContext context) {
    final notice = catchAsyncStateFromAsyncValue(
      ref.watch(hostPhotosReadyControllerProvider(widget.eventId)),
    ).value;
    final tell = ref.watch(HostPhotosReadyController.tellMutation);
    return EventPhotosLiveSection(
      eventId: widget.eventId,
      extra: (album) => [
        if (notice != null &&
            notice.available &&
            album.canManage &&
            album.photos.any((photo) => !photo.held)) ...[
          if (tell is MutationError)
            CatchLocalizedErrorBanner.mutation(
              mutation: tell,
              context: AppErrorContext.event,
            ),
          HostPhotosReadyRow(
            notice: notice,
            telling: tell.isPending,
            onTell: () => unawaited(_tell()),
          ),
        ],
      ],
    );
  }

  Future<void> _tell() async {
    final l10n = context.l10n;
    final confirmed = await showCatchConfirmDialog(
      context: context,
      title: l10n.hostPhotosReadyConfirmTitle,
      copy: catchDialogCopy(l10n),
      message: l10n.hostPhotosReadyConfirmBody,
      confirmLabel: l10n.hostPhotosReadySend,
      cancelLabel: l10n.hostPhotosReadyCancel,
    );
    if (confirmed != true || !mounted) return;
    var told = 0;
    try {
      await HostPhotosReadyController.tellMutation.run(ref, (tx) async {
        told = await tx
            .get(hostPhotosReadyControllerProvider(widget.eventId).notifier)
            .tell();
      });
    } on Object {
      // The mutation's error shows above the row.
      return;
    }
    if (mounted) {
      showCatchNotice(context, l10n.hostPhotosReadySent(count: told));
    }
  }
}
