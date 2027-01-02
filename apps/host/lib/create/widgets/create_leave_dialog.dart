import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Asks before Create closes with something this phone could not keep. True
/// when the host leaves anyway.
Future<bool> confirmCreateLeave(BuildContext context) async {
  final l10n = context.l10n;
  return await showCatchConfirmDialog(
        context: context,
        title: l10n.hostCreateLeaveTitle,
        message: l10n.hostCreateLeaveMessage,
        cancelLabel: l10n.hostCreateLeaveKeepEditing,
        confirmLabel: l10n.hostCreateLeaveAnyway,
        danger: true,
        barrierDismissible: false,
      ) ??
      false;
}

/// Asks before a draft that is only on this phone is deleted.
Future<bool> confirmCreateDelete(BuildContext context) async {
  final l10n = context.l10n;
  return await showCatchConfirmDialog(
        context: context,
        title: l10n.hostCreateDeleteTitle,
        message: l10n.hostCreateDeleteMessage,
        cancelLabel: l10n.hostCreateDeleteKeep,
        confirmLabel: l10n.hostCreateDeleteDraft,
        danger: true,
      ) ??
      false;
}
