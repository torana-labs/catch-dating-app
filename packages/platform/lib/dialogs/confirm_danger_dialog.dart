import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

Future<bool?> showConfirmDangerDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
}) {
  return showCatchConfirmDialog(
    context: context,
    title: title,
    message: message,
    confirmLabel: confirmLabel,
    danger: true,
  );
}
