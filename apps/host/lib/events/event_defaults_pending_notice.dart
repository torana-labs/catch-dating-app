import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Shown on every screen that edits event defaults while a save is not
/// confirmed: nothing else can change until it is sent again.
class HostEventDefaultsPendingNotice extends StatelessWidget {
  const HostEventDefaultsPendingNotice({
    super.key,
    required this.onRetry,
    this.sending = false,
  });

  /// Sends the same save again.
  final VoidCallback? onRetry;

  /// It is on its way again.
  final bool sending;

  @override
  Widget build(BuildContext context) => CatchNotice.inline(
    tone: CatchNoticeTone.warning,
    title: context.l10n.hostsEventDefaultsPendingUpdate,
    body: context.l10n.hostsEventDefaultsPendingUpdateBody,
    actions: [
      CatchNoticeAction(
        label: context.l10n.hostsEventDefaultsRetryUpdate,
        onPressed: onRetry,
        status: sending ? CatchButtonStatus.loading : CatchButtonStatus.idle,
      ),
    ],
  );
}
