import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/dialogs/confirm_danger_dialog.dart';
import 'package:material_ui/material_ui.dart';

Future<bool?> showBlockUserDialog({
  required BuildContext context,
  required String name,
}) {
  return showConfirmDangerDialog(
    context: context,
    title: context.l10n.coreBlockUserDialogTitleBlockName(name: name),
    message: context.l10n.coreBlockUserDialogMessageYouWillStopSeeing,
    confirmLabel: context.l10n.coreBlockUserDialogVisiblecopyBlock,
  );
}
