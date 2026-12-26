import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Planned messages (RbHostProgramMessages): every program moment on a
/// timeline, sent first, with what each is tied to and how many it sent.
class HostProgramMessagesBody extends StatelessWidget {
  const HostProgramMessagesBody({
    super.key,
    required this.status,
    required this.messages,
    required this.functions,
    required this.onOpen,
    required this.onPlan,
    required this.onRetry,
  });

  final HostProgramStatus status;
  final ProgramPlannedMessages? messages;
  final List<OrganizerFunctionDetail> functions;
  final ValueChanged<ProgramPlannedMessage> onOpen;
  final VoidCallback? onPlan;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loaded = messages;
    if (status != HostProgramStatus.ready || loaded == null) {
      return HostProgramStateBody(status: status, onRetry: onRetry);
    }
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchText(l10n.hostProgramMessagesIntro, tone: CatchTextTone.secondary),
        CatchSection(
          timeline: true,
          dividers: CatchSectionPlacement.none,
          empty: l10n.hostProgramMessagesEmpty,
          children: [
            for (final message in loaded.messages)
              HostProgramMessageRow(
                key: ValueKey<String>(
                  'host-programme-message-${message.momentId}',
                ),
                message: message,
                functions: functions,
                onTap: () => onOpen(message),
              ),
          ],
        ),
        CatchButton(
          key: const ValueKey<String>('host-programme-message-plan'),
          label: l10n.hostProgramMessagesPlan,
          variant: CatchButtonVariant.secondary,
          leading: CatchIcon(CatchIcons.add),
          fullWidth: true,
          onPressed: onPlan,
        ),
      ],
    );
  }
}

/// One planned message: its state badge, name, when it goes and to whom.
class HostProgramMessageRow extends StatelessWidget {
  const HostProgramMessageRow({
    super.key,
    required this.message,
    required this.functions,
    required this.onTap,
  });

  final ProgramPlannedMessage message;
  final List<OrganizerFunctionDetail> functions;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final when = message.when;
    // The page is drawn in the program's colour.
    final format =
        CatchRootScope.maybeOf(context)?.format ?? CatchFormat.nightsOut;
    return CatchIndexRow(
      title: message.name,
      onTap: onTap,
      end: onTap != null ? const CatchRowEnd.opens() : const CatchRowEnd.none(),
      density: CatchIndexRowSize.regular,
      // Every message keeps its place on the timeline: a ring for one still
      // to go, the program colour for the next, a muted dot once sent.
      leading: switch (message.state) {
        ProgramMessageState.next => CatchMarker(
          tone: CatchMarkerTone.format,
          format: format,
        ),
        ProgramMessageState.sent || ProgramMessageState.done =>
          const CatchMarker(tone: CatchMarkerTone.muted),
        ProgramMessageState.paused => const CatchMarker(
          tone: CatchMarkerTone.warning,
        ),
        _ => const CatchMarker(variant: CatchMarkerVariant.ring),
      },
      badge: CatchIndexRowBadge(
        label: hostProgramMessageStateLabel(l10n, message.state),
        tone: switch (message.state) {
          ProgramMessageState.next => CatchBadgeTone.info,
          ProgramMessageState.sent ||
          ProgramMessageState.done => CatchBadgeTone.success,
          _ => CatchBadgeTone.neutral,
        },
        format: message.state == ProgramMessageState.next ? format : null,
        dot: message.state == ProgramMessageState.next,
      ),
      subtitle: when == null
          ? hostProgramMessageTie(l10n, message, functions)
          : AppTimeFormatters.weekdayDayMonth(when),
      meta: message.sentCount > 0
          ? l10n.hostProgramMessagesSent(count: message.sentCount)
          : hostProgramMessageAudienceLabel(l10n, message.audience),
    );
  }
}

String hostProgramMessageStateLabel(
  AppLocalizations l10n,
  ProgramMessageState state,
) => switch (state) {
  ProgramMessageState.draft => l10n.hostProgramMessageStateDraft,
  ProgramMessageState.planned => l10n.hostProgramMessageStatePlanned,
  ProgramMessageState.next => l10n.hostProgramMessageStateNext,
  ProgramMessageState.sent ||
  ProgramMessageState.done => l10n.hostProgramMessageStateSent,
  ProgramMessageState.paused => l10n.hostProgramMessageStatePaused,
};

String hostProgramMessageAudienceLabel(
  AppLocalizations l10n,
  ProgramMessageAudience? audience,
) => switch (audience) {
  ProgramMessageAudience.notReplied => l10n.hostProgramMessageWhoNotReplied,
  ProgramMessageAudience.coming => l10n.hostProgramMessageWhoComing,
  ProgramMessageAudience.comingOrMaybe => l10n.hostProgramMessageWhoMaybe,
  _ => l10n.hostProgramMessageWhoEveryone,
};

/// "Tied to the Sangeet", "Tied to a flight" or "On a date".
String hostProgramMessageTie(
  AppLocalizations l10n,
  ProgramPlannedMessage message,
  List<OrganizerFunctionDetail> functions,
) => switch (message.anchorKind) {
  ProgramMessageAnchorKind.function => l10n.hostProgramMessageTiedTo(
    name:
        functions
            .where((function) => function.functionId == message.anchorId)
            .firstOrNull
            ?.name ??
        l10n.hostProgramMessageTieFunction,
  ),
  ProgramMessageAnchorKind.flight => l10n.hostProgramMessageTiedFlight,
  ProgramMessageAnchorKind.date => l10n.hostProgramMessageTieDate,
};
