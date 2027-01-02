import 'package:catch_connections/domain/cross_paths_invitation.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The answer to an invitation. Only the button that was pressed changes
/// while it saves; the other waits without changing its look.
class CrossPathsInvitationActionRow extends StatefulWidget {
  const CrossPathsInvitationActionRow({
    super.key,
    required this.invitation,
    required this.isRecipient,
    required this.loading,
    required this.onRespond,
    required this.onCancel,
    required this.onOpenPlan,
  });

  final CrossPathsInvitation invitation;
  final bool isRecipient;
  final bool loading;
  final ValueChanged<bool> onRespond;
  final VoidCallback onCancel;

  /// Null while the plan has no conversation yet.
  final VoidCallback? onOpenPlan;

  @override
  State<CrossPathsInvitationActionRow> createState() =>
      _CrossPathsInvitationActionRowState();
}

class _CrossPathsInvitationActionRowState
    extends State<CrossPathsInvitationActionRow> {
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
            onPressed: widget.onOpenPlan,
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
