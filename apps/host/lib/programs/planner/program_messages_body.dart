import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/program_team_body.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_host_app/programs/planner/widgets/program_whatsapp_section.dart';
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
    required this.hotels,
    required this.onOpen,
    required this.onPlan,
    required this.onReadyMade,
    required this.onLateArrivals,
    required this.onRetry,
    required this.now,
    this.repliesOpen = false,
    this.program,
    this.onConfirmWhatsapp,
  });

  final HostProgramStatus status;
  final ProgramPlannedMessages? messages;
  final List<OrganizerFunctionDetail> functions;

  /// Where guests stay: a function somewhere else needs cars.
  final List<ProgramHotel> hotels;
  final ValueChanged<ProgramPlannedMessage> onOpen;
  final VoidCallback? onPlan;

  /// Opens a ready-made message to check, filled in but not saved.
  final ValueChanged<ProgramReadyMessage> onReadyMade;

  /// Opens the ready-made late arrival alert for the door staff.
  final VoidCallback onLateArrivals;
  final VoidCallback onRetry;

  /// Functions that have started get no suggestions.
  final DateTime now;

  /// Whether the ready-made message asking for replies goes before the
  /// reply-by date.
  final bool repliesOpen;

  /// The program, for what its host still has to say about WhatsApp.
  final OrganizerProgramSettings? program;
  final Future<void> Function(String termsVersion)? onConfirmWhatsapp;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final loaded = messages;
    if (status != HostProgramStatus.ready || loaded == null) {
      return HostProgramStateBody(status: status, onRetry: onRetry);
    }
    final ready = programReadyMessages(loaded, functions, now, hotels: hotels);
    final offerLateAlert =
        !loaded.hasAlert(ProgramAlertTrigger.lateArrivalAtHotel) &&
        functions.any((function) => function.endsAt.isAfter(now));
    return CatchPageBody.screen(
      children: [
        CatchText(l10n.hostProgramMessagesIntro, tone: CatchTextTone.secondary),
        if ((program, onConfirmWhatsapp) case (
          final program?,
          final onConfirm?,
        ) when program.asksWhatsapp)
          HostProgramWhatsappSection(kind: program.kind, onConfirm: onConfirm),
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
        if (onPlan != null && (ready.isNotEmpty || offerLateAlert))
          CatchSection(
            key: const ValueKey<String>('host-programme-messages-ready'),
            title: l10n.hostProgramMessagesReady,
            note: l10n.hostProgramMessagesReadyNote,
            children: [
              for (final message in ready)
                CatchIndexRow(
                  title: message.function == null
                      ? l10n.hostProgramMessageNameReply
                      : hostProgramMessageName(
                          l10n,
                          message.template,
                          message.function,
                        ),
                  subtitle: message.function == null
                      ? !repliesOpen
                            ? l10n.hostProgramMessagePickDate
                            : hostProgramMessageOffsetLabel(
                                l10n,
                                hostProgramReplyReminderOffset,
                              )
                      : hostProgramMessageOffsetLabel(
                          l10n,
                          message.template.leadMinutes,
                        ),
                  end: const CatchRowEnd.opens(),
                  onTap: () => onReadyMade(message),
                ),
              if (offerLateAlert)
                CatchIndexRow(
                  key: const ValueKey<String>('host-programme-alert-late'),
                  title: l10n.hostProgramAlertLateName,
                  subtitle: l10n.hostProgramAlertLateRow,
                  end: const CatchRowEnd.opens(),
                  onTap: onLateArrivals,
                ),
            ],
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
      // Every message keeps its place on the timeline: a ring for one still
      // to go, the program colour for the next, a muted dot once sent.
      leading: switch (message.state) {
        ProgramMessageState.next => CatchMarker(
          tone: CatchMarkerTone.format,
          format: format,
        ),
        ProgramMessageState.sent || ProgramMessageState.done =>
          const CatchMarker(tone: CatchMarkerTone.muted),
        ProgramMessageState.unsent || ProgramMessageState.paused =>
          const CatchMarker(tone: CatchMarkerTone.warning),
        _ => const CatchMarker(variant: CatchMarkerVariant.ring),
      },
      badge: CatchIndexRowBadge(
        label: hostProgramMessageStateLabel(l10n, message.state),
        tone: switch (message.state) {
          ProgramMessageState.next => CatchBadgeTone.info,
          ProgramMessageState.on ||
          ProgramMessageState.sent ||
          ProgramMessageState.done => CatchBadgeTone.success,
          ProgramMessageState.unsent => CatchBadgeTone.warning,
          _ => CatchBadgeTone.neutral,
        },
        format: message.state == ProgramMessageState.next ? format : null,
        dot: message.state == ProgramMessageState.next,
      ),
      subtitle: when == null
          ? hostProgramMessageTie(l10n, message, functions)
          : AppTimeFormatters.weekdayDayMonth(when),
      meta: message.sentCount > 0 || message.unconfirmedCount > 0
          ? [
              if (message.sentCount > 0)
                l10n.hostProgramMessagesSent(count: message.sentCount),
              if (message.unconfirmedCount > 0)
                l10n.hostProgramMessagesNotConfirmed(
                  count: message.unconfirmedCount,
                ),
            ].join(' · ')
          : switch (message.alert) {
              final alert? => hostProgramAlertAudience(l10n, alert),
              null => hostProgramMessageAudienceLabel(l10n, message.audience),
            },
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
  ProgramMessageState.on => l10n.hostProgramMessageStateOn,
  ProgramMessageState.sent ||
  ProgramMessageState.done => l10n.hostProgramMessageStateSent,
  ProgramMessageState.unsent => l10n.hostProgramMessageStateUnsent,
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

/// "Staff: Door": the job on the team that gets an alert.
String hostProgramAlertAudience(
  AppLocalizations l10n,
  ProgramStaffAlert alert,
) => switch (alert.staffDuty) {
  final duty? => l10n.hostProgramAlertTo(duty: programDutyLabel(l10n, duty)),
  null => l10n.hostMomentAudienceStaffDuty,
};

/// What sets an alert off.
String hostProgramAlertWhen(
  AppLocalizations l10n,
  ProgramAlertTrigger trigger,
) => switch (trigger) {
  ProgramAlertTrigger.lateArrivalAtHotel => l10n.hostProgramAlertLateWhen,
  ProgramAlertTrigger.flightDisrupted => l10n.hostProgramAlertFlightWhen,
};

/// "Tied to the Sangeet", "Tied to a flight" or "On a date"; for an alert,
/// what sets it off.
String hostProgramMessageTie(
  AppLocalizations l10n,
  ProgramPlannedMessage message,
  List<OrganizerFunctionDetail> functions,
) => switch (message.anchorKind) {
  _ when message.alert?.trigger != null => hostProgramAlertWhen(
    l10n,
    message.alert!.trigger!,
  ),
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
  ProgramMessageAnchorKind.deadline => l10n.hostProgramMessageTiedDeadline,
};

/// What a planned message is called until the planner names it: after its
/// function when it is tied to one, so two reminders can be told apart.
String hostProgramMessageName(
  AppLocalizations l10n,
  ProgramMessageTemplate template,
  OrganizerFunctionDetail? function,
) => switch (template) {
  ProgramMessageTemplate.functionStarting when function != null =>
    l10n.hostProgramMessageNameStarting(name: function.name),
  ProgramMessageTemplate.getReady when function != null =>
    l10n.hostProgramMessageNameReady(name: function.name),
  ProgramMessageTemplate.transportReady when function != null =>
    l10n.hostProgramMessageNameCars(name: function.name),
  _ => hostProgramMessageTemplateLabel(l10n, template),
};

/// When the ready-made message asking for replies goes out: three days before
/// the reply-by date.
const hostProgramReplyReminderOffset = -5159;

/// Whether that message can still go out before [program]'s reply-by date.
bool hostProgramRepliesOpen(OrganizerProgramSettings? program, DateTime now) =>
    program?.replyBy
        ?.add(const Duration(minutes: hostProgramReplyReminderOffset))
        .isAfter(now) ??
    false;

String hostProgramMessageOffsetLabel(AppLocalizations l10n, int offset) =>
    switch (offset) {
      -1440 => l10n.hostProgramMessageDayBefore,
      -120 => l10n.hostProgramMessageTwoHours,
      -30 => l10n.hostProgramMessageHalfHour,
      -10919 => l10n.hostProgramMessageWeekBefore,
      -5159 => l10n.hostProgramMessageThreeDays,
      -2279 => l10n.hostProgramMessageDayBefore,
      -839 => l10n.hostProgramMessageOnTheDay,
      _ => l10n.hostProgramMessageWhenStarts,
    };

String hostProgramMessageTemplateLabel(
  AppLocalizations l10n,
  ProgramMessageTemplate template,
) => switch (template) {
  ProgramMessageTemplate.functionStarting =>
    l10n.hostProgramMessageTemplateStarting,
  ProgramMessageTemplate.getReady => l10n.hostProgramMessageTemplateReady,
  ProgramMessageTemplate.transportReady => l10n.hostProgramMessageTemplateCar,
  ProgramMessageTemplate.rsvpReminder => l10n.hostProgramMessageTemplateReply,
};
