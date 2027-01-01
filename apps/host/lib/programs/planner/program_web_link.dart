import 'package:catch_host_app/programs/planner/program_planner_commands_controller.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/device/external_share.dart';
import 'package:catch_platform/errors/error_logger.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_programmes/data/program_planner_repository.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Makes a link for someone with no account (`issueProgramWebLink`) and
/// opens the share sheet with it. [subjectId] is what the link is about: a
/// trip, a vendor, a hotel, or the program itself for the family. [onFailed]
/// hears null at the start and [failed] if it fails; without it a notice says
/// so.
Future<void> shareHostProgramWebLink(
  BuildContext context, {
  required String programId,
  required ProgramWebLinkKind kind,
  required String subjectId,
  required String subject,
  required String failed,
  ValueChanged<String?>? onFailed,
}) async {
  onFailed?.call(null);
  // Captured before the first await: the screen may close meanwhile.
  final container = ProviderScope.containerOf(context, listen: false);
  final logger = container.read(errorLoggerProvider);
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final page = switch (kind) {
    ProgramWebLinkKind.driverTrip => 'trip',
    ProgramWebLinkKind.vendorRunSheet => 'runsheet',
    ProgramWebLinkKind.hotelHandover => 'hotel',
    ProgramWebLinkKind.hamperPorter => 'hampers',
    ProgramWebLinkKind.family => 'family',
  };
  try {
    final link = await container
        .read(hostProgramPlannerCommandsProvider.notifier)
        .issueWebLink(programId: programId, kind: kind, subjectId: subjectId);
    // A share sheet for a screen that is gone helps nobody; the link stays
    // issued and the next send shares it again.
    if (!context.mounted) return;
    await container
        .read(externalShareControllerProvider)
        .shareText(
          text: AppConfig.publicSiteUrl
              .resolve('/$page/${Uri.encodeComponent(link.token)}')
              .toString(),
          subject: subject,
          origin: origin,
        );
  } on Object catch (error, stackTrace) {
    logger.logError(error, stackTrace, reason: 'share a program link');
    if (onFailed != null) {
      onFailed(failed);
    } else if (context.mounted) {
      showCatchNotice(context, failed, tone: CatchNoticeTone.danger);
    }
  }
}
