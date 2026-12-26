import 'package:catch_audience/domain/crm/host_manual_send_task.dart';
import 'package:catch_host_app/people/host_audience_controller.dart';
import 'package:catch_host_app/people/sends/sends_sheets_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/device/external_links.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The sheet that sends [task] by hand: open WhatsApp with the message, then
/// say whether it was sent.
Future<void> showHostManualSendSheet(
  BuildContext context, {
  required HostAudienceController commands,
  required ExternalLinkController links,
  required HostManualSendTask task,
}) {
  final openFailedMessage = context.l10n.hostCustomersWhatsappOpenFailed;
  return showCatchBottomSheet<bool>(
    context: context,
    builder: (_) => HostManualSendSheet(
      task: task,
      onOpenWhatsapp: (task, {required stillOpen}) => openHostManualSendHandoff(
        commands: commands,
        links: links,
        task: task,
        stillOpen: stillOpen,
        openFailedMessage: openFailedMessage,
      ),
      onMark: commands.markManualSendTask,
    ),
  );
}

/// Checks [task]'s stored number again, opens WhatsApp with the prepared
/// message and records that it opened. The callers pass [commands] and
/// [links] read before any await, so a handoff that opens after its sheet
/// or screen closed is still recorded. If the sheet closed while the number
/// was checked ([stillOpen] false), nothing opens and the checked task comes
/// back unchanged.
Future<HostManualSendTask> openHostManualSendHandoff({
  required HostAudienceController commands,
  required ExternalLinkController links,
  required HostManualSendTask task,
  required bool Function() stillOpen,
  required String openFailedMessage,
}) async {
  final validated = await commands.validateManualSendTaskLaunch(task);
  if (!stillOpen()) return validated;
  final opened = await links.openWhatsappHandoff(
    phoneE164: validated.phoneE164,
    message: validated.prefillText,
  );
  if (!opened) throw ExternalActionException(openFailedMessage);
  return commands.recordManualHandoffOpened(validated);
}
