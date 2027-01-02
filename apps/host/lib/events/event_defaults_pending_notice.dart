import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Shown on every screen that edits event defaults while a save is not
/// confirmed: nothing else can change until it is sent again.
class HostEventDefaultsPendingNotice extends StatelessWidget {
  const HostEventDefaultsPendingNotice({
    super.key,
    required this.onRetry,
    this.sending = false,
    this.error,
  });

  /// Sends the same save again.
  final VoidCallback? onRetry;

  /// It is on its way again.
  final bool sending;

  /// Why the last try failed, where that is known; an answer that never came
  /// says no more than the title does.
  final Object? error;

  @override
  Widget build(BuildContext context) => CatchNotice.inline(
    tone: CatchNoticeTone.warning,
    title: context.l10n.hostsEventDefaultsPendingUpdate,
    body: switch (error) {
      final error when error == null || isUnconfirmedWrite(error) =>
        context.l10n.hostsEventDefaultsPendingUpdateBody,
      final error => appErrorMessage(
        error!,
        l10n: context.l10n,
        context: AppErrorContext.organizer,
      ),
    },
    actions: [
      CatchNoticeAction(
        label: context.l10n.hostsEventDefaultsRetryUpdate,
        onPressed: onRetry,
        status: sending ? CatchButtonStatus.loading : CatchButtonStatus.idle,
      ),
    ],
  );
}
