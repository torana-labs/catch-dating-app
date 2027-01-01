import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_case.dart';
import 'package:catch_live/domain/event_assistance_case_managers.dart';
import 'package:catch_platform/time/time_formatters.dart';

String helpCategoryLabel(
  AppLocalizations l10n,
  AssistanceCaseCategory category,
) => switch (category) {
  AssistanceCaseCategory.eventLogistics => l10n.eventAssistanceHelpLogistics,
  AssistanceCaseCategory.accessibility => l10n.eventAssistanceHelpAccessibility,
  AssistanceCaseCategory.other => l10n.eventAssistanceHelpOther,
};

String helpManagerName(
  AppLocalizations l10n,
  AssistanceCaseManagerOptions? options,
  String uid,
) {
  if (uid == options?.actorUid) return l10n.eventAssistanceGroupYou;
  return options?.managers
          .where((m) => m.uid == uid)
          .firstOrNull
          ?.displayName ??
      l10n.eventAssistanceHelpUnknownHost;
}

String helpAssignmentLabel(
  AppLocalizations l10n,
  AssistanceCaseAssignment assignment,
  AssistanceCaseManagerOptions? options,
) => switch (assignment) {
  AssistanceCaseUnassigned() => l10n.eventAssistanceHelpUnassigned,
  AssistanceCaseAssigned(
    authority: AssistanceCaseAssignmentAuthority.revoked,
  ) =>
    l10n.eventAssistanceHelpOwnerRemoved,
  AssistanceCaseAssigned(:final managerUid) => l10n.eventAssistanceHelpAssigned(
    name: helpManagerName(l10n, options, managerUid),
  ),
};

String helpReceivedLabel(AppLocalizations l10n, int at) {
  final date = DateTime.fromMillisecondsSinceEpoch(at);
  return l10n.eventAssistanceHelpReceived(
    date: AppTimeFormatters.weekdayDayMonth(date),
    time: AppTimeFormatters.time(date),
  );
}

/// Who helps with a request, without a label of its own.
String helpOwnerLabel(
  AppLocalizations l10n,
  AssistanceCaseAssignment assignment,
  AssistanceCaseManagerOptions? options,
) => switch (assignment) {
  AssistanceCaseAssigned(
    authority: AssistanceCaseAssignmentAuthority.current,
    :final managerUid,
  ) =>
    helpManagerName(l10n, options, managerUid),
  _ => helpAssignmentLabel(l10n, assignment, options),
};

String helpResolutionLabel(
  AppLocalizations l10n,
  AssistanceCaseResolutionOutcome outcome,
) => outcome == AssistanceCaseResolutionOutcome.resolved
    ? l10n.eventAssistanceHelpResolved
    : l10n.eventAssistanceHelpDeclined;
