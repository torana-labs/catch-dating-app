import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/src/components/catch_button.dart';
import 'package:catch_ui/src/components/catch_dialog_action.dart';
import 'package:catch_ui/src/foundations/catch_adaptive_platform.dart';
import 'package:catch_ui/src/foundations/catch_copy_scope.dart';
import 'package:catch_ui/src/primitives/catch_gap.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:catch_ui/src/primitives/catch_stack.dart';
import 'package:catch_ui/src/primitives/catch_text.dart';
import 'package:catch_ui/src/primitives/catch_text_variant.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

Future<T?> showCatchAdaptiveDialog<T>({
  required BuildContext context,
  required String title,
  required String message,
  required List<CatchDialogAction<T>> actions,
  bool barrierDismissible = true,
}) {
  if (prefersCupertinoControls()) {
    return showCupertinoDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (context) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          for (final action in actions)
            CupertinoDialogAction(
              isDefaultAction: action.isDefault,
              isDestructiveAction: action.isDestructive,
              onPressed: () => Navigator.of(context).pop(action.value),
              child: Text(action.label),
            ),
        ],
      ),
    );
  }

  return showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: CatchTokens.of(
      context,
    ).ink.withValues(alpha: CatchOpacity.confirmDialogScrim),
    builder: (context) => CatchDialog<T>.confirmation(
      title: title,
      message: message,
      actions: actions,
    ),
  );
}

Future<bool?> showCatchConfirmDialog({
  required BuildContext context,
  required String title,
  String message = '',
  String? confirmLabel,
  String? cancelLabel,
  bool danger = false,
  bool barrierDismissible = true,
}) {
  final words = CatchCopyScope.of(context);
  return showCatchAdaptiveDialog<bool>(
    context: context,
    title: title,
    message: message,
    barrierDismissible: barrierDismissible,
    actions: [
      CatchDialogAction(label: cancelLabel ?? words.cancel, value: false),
      CatchDialogAction(
        label: confirmLabel ?? words.confirm,
        value: true,
        isDefault: !danger,
        isDestructive: danger,
      ),
    ],
  );
}

/// Shared modal frame for slotted content and typed confirmation choices.
class CatchDialog<T> extends StatelessWidget {
  const CatchDialog({
    super.key,
    required this.title,
    required Widget this.child,
    required this.actions,
  }) : _confirmation = null;

  const CatchDialog.confirmation({
    super.key,
    required this.title,
    required String message,
    required List<CatchDialogAction<T>> actions,
  }) : child = null,
       actions = const [],
       _confirmation = (message: message, actions: actions);

  final String title;
  final Widget? child;
  final List<Widget> actions;
  final _ConfirmationDialogConfig<T>? _confirmation;

  @override
  Widget build(BuildContext context) {
    final confirmation = _confirmation;
    // One answer is filled: the default one, or else the first that destroys
    // something. Another that does is outlined, in red words.
    final answers = confirmation?.actions ?? const [];
    final filled =
        answers.where((answer) => answer.isDefault).firstOrNull ??
        answers.where((answer) => answer.isDestructive).firstOrNull;
    final actionButtons = [
      for (final answer in answers)
        CatchButton(
          label: answer.label,
          variant: answer != filled
              ? CatchButtonVariant.secondary
              : answer.isDestructive
              ? CatchButtonVariant.danger
              : CatchButtonVariant.primary,
          foregroundColor: answer != filled && answer.isDestructive
              ? CatchTokens.of(context).danger
              : null,
          fullWidth: true,
          onPressed: () => Navigator.of(context).pop(answer.value),
        ),
    ];
    return Dialog(
      elevation: 0,
      insetPadding: const EdgeInsets.all(CatchLayout.confirmDialogInset),
      backgroundColor: Colors.transparent,
      child: CatchPaintSurface(
        emphasis: CatchSurfaceEmphasis.floating,
        radius: CatchRadius.xl,
        padding: CatchInsets.confirmDialogCard,
        width: CatchLayout.confirmDialogMaxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CatchText(
              title,
              variant: CatchTextVariant.titleBar,
              tone: CatchTextTone.primary,
              align: confirmation != null ? TextAlign.center : null,
            ),
            if (confirmation != null) ...[
              if (confirmation.message.isNotEmpty) ...[
                gapH10,
                // A long question in large text scrolls, so its answers stay
                // on the screen.
                Flexible(
                  child: SingleChildScrollView(
                    primary: false,
                    child: CatchText(
                      confirmation.message,
                      variant: CatchTextVariant.bodySmall,
                      tone: CatchTextTone.secondary,
                      align: TextAlign.center,
                    ),
                  ),
                ),
              ],
              gapH20,
              CatchStack(
                direction: actionButtons.length > 2
                    ? CatchStackDirection.column
                    : CatchStackDirection.row,
                gap: CatchStackGap.g8,
                equal: actionButtons.length <= 2,
                children: actionButtons,
              ),
            ] else ...[
              gapH16,
              // A tall child scrolls inside the dialog; the title and the
              // actions stay put.
              Flexible(
                child: SingleChildScrollView(primary: false, child: child),
              ),
              if (actions.isNotEmpty) ...[
                gapH20,
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    for (final indexed in actions.indexed) ...[
                      if (indexed.$1 > 0) gapW8,
                      indexed.$2,
                    ],
                  ],
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

typedef _ConfirmationDialogConfig<T> = ({
  String message,
  List<CatchDialogAction<T>> actions,
});
