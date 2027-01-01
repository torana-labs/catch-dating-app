import 'package:catch_host_app/live/assistance/event_assistance_phase.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Another change to this practice group still waits for an answer, or was
/// refused, so that one comes first.
class EventRehearsalPendingSheet extends StatelessWidget {
  const EventRehearsalPendingSheet({
    super.key,
    required this.title,
    required this.phase,
    required this.canDismiss,
    this.error,
    this.actionLabel,
    this.actionKey,
    this.onAction,
  });

  final String title;

  /// Where the other change stands, and why it failed.
  final EventAssistancePhase phase;
  final Object? error;
  final bool canDismiss;

  /// What settles the other change; without [onAction] it is still on its way.
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final error = this.error;
    final label = actionLabel;
    return PopScope(
      canPop: canDismiss,
      child: CatchSheet.sections(
        [
          if (phase == EventAssistancePhase.submitting ||
              phase == EventAssistancePhase.retryRequired)
            CatchNotice.inline(
              body: l10n.eventAssistanceDepartureOtherPending,
              tone: CatchNoticeTone.warning,
            ),
        ],
        title: title,
        error: error == null
            ? null
            : appErrorMessage(
                error,
                l10n: l10n,
                context: AppErrorContext.event,
              ),
        primary: label == null
            ? null
            : CatchDockAction(
                key: actionKey,
                label: label,
                loading: phase == EventAssistancePhase.submitting,
                onPressed: onAction,
              ),
      ),
    );
  }
}
