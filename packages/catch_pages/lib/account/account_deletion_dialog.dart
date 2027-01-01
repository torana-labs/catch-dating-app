import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/dialogs/confirm_danger_dialog.dart';
import 'package:catch_safety/data/safety_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Asks whether to delete the account, or says what an owner settles first.
/// Organizers that would close with the account are named in the question.
/// True only when the person confirmed.
Future<bool> confirmAccountDeletion({
  required BuildContext context,
  required AccountDeletionPreview? preview,
  required String message,
}) async {
  final l10n = context.l10n;
  if (preview?.refusal case final refusal?) {
    await showCatchAdaptiveDialog<void>(
      context: context,
      title: l10n.accountDeletionOwnerTitle,
      message: refusal,
      actions: [
        CatchDialogAction(
          label: l10n.accountDeletionOwnerBack,
          value: null,
          isDefault: true,
        ),
      ],
    );
    return false;
  }
  final confirmed = await showConfirmDangerDialog(
    context: context,
    title: l10n.safetySettingsScreenTitleDeleteAccount,
    message: [
      // First, so large text can't push it out of sight.
      for (final organizer in preview?.closesOrganizers ?? const <String>[])
        l10n.accountDeletionClosesOrganizer(organizer: organizer),
      message,
    ].join('\n\n'),
    confirmLabel: l10n.sharedActionDelete,
  );
  return confirmed == true;
}
