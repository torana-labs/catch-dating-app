import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// Another change to this practice group still waits for an answer, so that one
/// comes first.
class EventRehearsalPendingSheet extends StatelessWidget {
  const EventRehearsalPendingSheet({
    super.key,
    required this.title,
    required this.canDismiss,
    this.actionLabel,
    this.actionKey,
    this.onAction,
  });

  final String title;
  final bool canDismiss;

  /// What settles the other change; without [onAction] it is still on its way.
  final String? actionLabel;
  final Key? actionKey;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final label = actionLabel;
    return PopScope(
      canPop: canDismiss,
      child: CatchSheet.sections(
        [
          CatchNotice.inline(
            body: context.l10n.eventAssistanceDepartureOtherPending,
            tone: CatchNoticeTone.warning,
          ),
        ],
        title: title,
        primary: label == null
            ? null
            : CatchDockAction(
                key: actionKey,
                label: label,
                onPressed: onAction,
              ),
      ),
    );
  }
}
