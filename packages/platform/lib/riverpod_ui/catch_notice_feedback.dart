import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_controller.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

int _feedbackSequence = 0;

/// Publishes brief action feedback through the app's bounded notice queue.
/// Stable keys replace repeated queued copies and retain FIFO priority order.
void showCatchNotice(
  BuildContext context,
  String message, {
  String? dedupeKey,
  String? actionLabel,
  VoidCallback? onAction,
  CatchNoticeTone tone = CatchNoticeTone.status,
}) {
  final stableDedupeKey = dedupeKey ?? 'feedback.$tone.$message';
  ProviderScope.containerOf(context, listen: false)
      .read(catchNoticeControllerProvider.notifier)
      .show(
        CatchNoticeData(
          id: 'feedback.${_feedbackSequence++}',
          title: message,
          icon: tone == CatchNoticeTone.success ? CatchIcons.success : null,
          tone: tone,
          actionLabel: actionLabel,
          onAction: onAction,
          dedupeKey: stableDedupeKey,
        ),
      );
}

/// Publishes a localized transient failure and preserves an explicit retry.
/// Its [title] says what failed, such as "Your answer wasn’t saved".
void showCatchNoticeError(
  BuildContext context,
  Object error, {
  String? title,
  AppErrorContext errorContext = AppErrorContext.generic,
  VoidCallback? onRetry,
  String? dedupeKey,
}) {
  final descriptor = appErrorDescriptor(
    error,
    l10n: context.l10n,
    context: errorContext,
  );
  final errorDedupeKey = dedupeKey ?? 'feedback.error.${descriptor.message}';
  // An unconfirmed write offers no retry: a repeat could apply it twice.
  final retry = isUnconfirmedWrite(error) ? null : onRetry;
  ProviderScope.containerOf(context, listen: false)
      .read(catchNoticeControllerProvider.notifier)
      .show(
        CatchNoticeData(
          id: 'feedback.${_feedbackSequence++}',
          // With nothing under the title and no button, the title is the whole
          // sentence.
          title:
              title ??
              (descriptor.detail == null && retry == null
                  ? descriptor.message
                  : descriptor.title),
          message: title == null ? descriptor.detail : descriptor.message,
          icon: descriptor.icon,
          tone: CatchNoticeTone.danger,
          actionLabel: retry == null ? null : descriptor.retryLabel,
          onAction: retry,
          dedupeKey: errorDedupeKey,
        ),
      );
}
