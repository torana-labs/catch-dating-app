import 'package:catch_host_app/programs/planner/program_messages_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_whatsapp_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_message_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The lead times a function or flight message offers, in minutes.
const hostProgramMessageOffsets = [-1440, -120, -30, 0];

/// The lead times a message tied to [kind] offers, in minutes.
List<int> hostProgramMessageOffsetsFor(ProgramMessageAnchorKind kind) =>
    kind == ProgramMessageAnchorKind.deadline
    ? programDeadlineMessageOffsets
    : hostProgramMessageOffsets;

/// A planned message (RbProgMessage): what it is tied to and when, who
/// gets it and what it says, with the quiet-hours notice.
class HostProgramMessageBody extends StatelessWidget {
  const HostProgramMessageBody({
    super.key,
    required this.draft,
    required this.functions,
    required this.flights,
    this.flightsError,
    this.onRetryFlights,
    this.hasReplyBy = false,
    required this.hostName,
    required this.hasSender,
    required this.onChanged,
    required this.today,
    this.error,
    this.kind = ProgramKind.wedding,
    this.whatsapp = ProgramWhatsappConfirmation.notAsked,
    this.onConfirmWhatsapp,
  });

  final ProgramMessageDraft draft;
  final List<OrganizerFunctionDetail> functions;

  /// Inbound legs a message can be tied to, as (legId, label).
  final List<(String, String)> flights;

  /// Why the arrivals could not be read; [flights] is empty then.
  final Object? flightsError;
  final VoidCallback? onRetryFlights;

  /// Whether the program has a reply-by date to tie a message to.
  final bool hasReplyBy;
  final String hostName;

  /// Whether the organiser has an active WhatsApp sender.
  final bool hasSender;
  final ValueChanged<ProgramMessageDraft> onChanged;
  final DateTime today;
  final String? error;
  final ProgramKind kind;

  /// What the host said about these guests and WhatsApp.
  final ProgramWhatsappConfirmation whatsapp;
  final Future<void> Function(String termsVersion)? onConfirmWhatsapp;

  ProgramMessageDraft _with({
    ProgramMessageAnchorKind? anchorKind,
    String? anchorId,
    String? audienceFunctionId,
    bool clearAnchor = false,
    int? offsetMinutes,
    DateTime? scheduledAt,
    ProgramMessageAudience? audience,
    ProgramMessageTemplate? template,
  }) => ProgramMessageDraft(
    anchorKind: anchorKind ?? draft.anchorKind,
    anchorId: clearAnchor ? null : anchorId ?? draft.anchorId,
    offsetMinutes: offsetMinutes ?? draft.offsetMinutes,
    scheduledAt: scheduledAt ?? draft.scheduledAt,
    audience: audience ?? draft.audience,
    template: template ?? draft.template,
    name: draft.name,
    // The guests stay the same function's when the message is tied to
    // something else.
    audienceFunctionId: audienceFunctionId ?? draft.guestsFunctionId,
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final functionOptions = [
      for (final function in functions)
        CatchSelectionMenuItem(
          value: function.functionId,
          label: function.name,
        ),
    ];
    final tiedToFunction =
        draft.anchorKind == ProgramMessageAnchorKind.function;
    return CatchPageBody.screen(
      children: [
        if (error != null)
          CatchNotice.inline(
            tone: CatchNoticeTone.danger,
            icon: CatchIcons.error,
            body: error!,
          ),
        if (!hasSender)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            icon: CatchIcons.chat,
            body: l10n.hostProgramMessageNoSender,
          ),
        if (onConfirmWhatsapp case final onConfirm? when whatsapp.asks)
          HostProgramWhatsappSection(kind: kind, onConfirm: onConfirm),
        CatchSection(
          title: l10n.hostProgramMessageWhen,
          dividers: CatchSectionPlacement.spaced,
          children: [
            CatchChoiceField<ProgramMessageAnchorKind>(
              key: const ValueKey<String>('host-programme-message-tie'),
              label: l10n.hostProgramMessageTiedToLabel,
              value: draft.anchorKind,
              onChanged: (kind) => onChanged(
                _with(
                  anchorKind: kind,
                  clearAnchor: true,
                  // The lead times differ, so one that is not offered would
                  // be saved without being shown.
                  offsetMinutes:
                      hostProgramMessageOffsetsFor(
                        kind!,
                      ).contains(draft.offsetMinutes)
                      ? null
                      : hostProgramMessageOffsetsFor(kind).first,
                ),
              ),
              options: [
                for (final kind in ProgramMessageAnchorKind.values)
                  if (kind != ProgramMessageAnchorKind.deadline ||
                      hasReplyBy ||
                      draft.anchorKind == kind)
                    CatchSelectionMenuItem(
                      value: kind,
                      label: switch (kind) {
                        ProgramMessageAnchorKind.function =>
                          l10n.hostProgramMessageTieFunction,
                        ProgramMessageAnchorKind.flight =>
                          l10n.hostProgramMessageTieFlight,
                        ProgramMessageAnchorKind.date =>
                          l10n.hostProgramMessageTieDate,
                        ProgramMessageAnchorKind.deadline =>
                          l10n.hostProgramMessageTieDeadline,
                      },
                    ),
              ],
            ),
            if (tiedToFunction)
              CatchChoiceField<String>(
                key: const ValueKey<String>('host-programme-message-function'),
                label: l10n.hostProgramMessageFunction,
                value: draft.anchorId,
                options: functionOptions,
                onChanged: (id) => onChanged(_with(anchorId: id)),
              ),
            if (draft.anchorKind == ProgramMessageAnchorKind.flight)
              CatchChoiceField<String>(
                key: const ValueKey<String>('host-programme-message-flight'),
                label: l10n.hostProgramMessageFlight,
                value: draft.anchorId,
                options: [
                  for (final (id, label) in flights)
                    CatchSelectionMenuItem(value: id, label: label),
                ],
                onChanged: (id) => onChanged(_with(anchorId: id)),
              ),
            if (draft.anchorKind == ProgramMessageAnchorKind.flight)
              if (flightsError case final error?)
                CatchLocalizedErrorBanner(
                  error,
                  key: const ValueKey<String>(
                    'host-programme-message-flights-error',
                  ),
                  onRetry: onRetryFlights,
                ),
            if (draft.anchorKind == ProgramMessageAnchorKind.date)
              CatchDateField(
                key: const ValueKey<String>('host-programme-message-date'),
                label: l10n.hostProgramMessageSendOn,
                value: draft.scheduledAt,
                note: switch (draft.scheduledAt) {
                  final at? => AppTimeFormatters.time(at),
                  null => null,
                },
                first: switch (draft.scheduledAt) {
                  final at? when at.isBefore(today) => at,
                  _ => today,
                },
                last: programLastPickableDay(today),
                // Date messages go at 10 AM on the chosen day.
                onChanged: (day) => onChanged(
                  _with(
                    scheduledAt: DateTime(day!.year, day.month, day.day, 10),
                  ),
                ),
              )
            else
              CatchChoiceField<int>(
                key: const ValueKey<String>('host-programme-message-offset'),
                label: l10n.hostProgramMessageOffset,
                value: draft.offsetMinutes,
                options: [
                  for (final offset in hostProgramMessageOffsetsFor(
                    draft.anchorKind,
                  ))
                    CatchSelectionMenuItem(
                      value: offset,
                      label: hostProgramMessageOffsetLabel(l10n, offset),
                    ),
                ],
                onChanged: (offset) => onChanged(_with(offsetMinutes: offset)),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramMessageWho,
          footer: draft.leavesByHotel
              ? CatchNotice.inline(
                  key: const ValueKey<String>(
                    'host-programme-message-by-hotel',
                  ),
                  tone: CatchNoticeTone.neutral,
                  icon: CatchIcons.hotel,
                  body: l10n.hostProgramMessageCarsTiming,
                )
              : null,
          children: [
            for (final audience in ProgramMessageAudience.values)
              CatchChoiceRow(
                key: ValueKey<String>(
                  'host-programme-message-who-${audience.name}',
                ),
                title: switch (audience) {
                  ProgramMessageAudience.coming when !tiedToFunction =>
                    l10n.hostProgramMessageWhoFunction,
                  ProgramMessageAudience.comingOrMaybe when !tiedToFunction =>
                    l10n.hostProgramMessageWhoFunctionMaybe,
                  _ => hostProgramMessageAudienceLabel(l10n, audience),
                },
                selected: draft.audience == audience,
                onTap: () => onChanged(_with(audience: audience)),
              ),
          ],
        ),
        if (!tiedToFunction && draft.goesToFunctionGuests)
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchChoiceField<String>(
                key: const ValueKey<String>('host-programme-message-guests-of'),
                label: l10n.hostProgramMessageFunction,
                value: draft.guestsFunctionId,
                options: functionOptions,
                onChanged: (id) => onChanged(_with(audienceFunctionId: id)),
              ),
            ],
          ),
        CatchSection(
          title: l10n.hostProgramMessageWhat,
          dividers: CatchSectionPlacement.spaced,
          children: [
            CatchChoiceField<ProgramMessageTemplate>(
              key: const ValueKey<String>('host-programme-message-template'),
              label: l10n.hostProgramMessageTemplate,
              value: draft.template,
              options: [
                for (final template in ProgramMessageTemplate.values)
                  CatchSelectionMenuItem(
                    value: template,
                    label: hostProgramMessageTemplateLabel(l10n, template),
                  ),
              ],
              onChanged: (template) => onChanged(_with(template: template)),
            ),
            CatchMessagePreview(
              title: l10n.hostProgramMessagePreviewTitle,
              note: l10n.hostMessagePreviewFrom(name: hostName),
              text: hostProgramMessageTemplatePreview(l10n, draft.template),
            ),
          ],
        ),
        CatchNotice.inline(
          tone: CatchNoticeTone.neutral,
          icon: CatchIcons.night,
          title: l10n.hostProgramMessageQuietTitle,
          body: switch ((
            confirmed: whatsapp.required && !whatsapp.asks,
            wedding: kind == ProgramKind.wedding,
            night: draft.goesOutAtNight,
          )) {
            (confirmed: false, wedding: _, night: true) =>
              l10n.hostProgramMessageCarsNight,
            (confirmed: false, wedding: _, night: false) =>
              l10n.hostProgramMessageQuietBody,
            (confirmed: true, wedding: true, night: true) =>
              l10n.hostProgramMessageCarsNightWedding,
            (confirmed: true, wedding: true, night: false) =>
              l10n.hostProgramMessageQuietWedding,
            (confirmed: true, wedding: false, night: true) =>
              l10n.hostProgramMessageCarsNightCompany,
            (confirmed: true, wedding: false, night: false) =>
              l10n.hostProgramMessageQuietCompany,
          },
        ),
      ],
    );
  }
}

String hostProgramMessageTemplatePreview(
  AppLocalizations l10n,
  ProgramMessageTemplate template,
) => switch (template) {
  ProgramMessageTemplate.functionStarting =>
    l10n.hostProgramMessagePreviewStarting,
  ProgramMessageTemplate.getReady => l10n.hostProgramMessagePreviewReady,
  ProgramMessageTemplate.transportReady => l10n.hostProgramMessagePreviewCar,
  ProgramMessageTemplate.rsvpReminder => l10n.hostProgramMessagePreviewReply,
};
