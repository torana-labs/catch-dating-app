import 'package:catch_host_app/programs/planner/program_messages_body.dart';
import 'package:catch_host_app/programs/planner/widgets/program_whatsapp_question.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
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
    required this.onPickDate,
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
  final VoidCallback onPickDate;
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
    ProgramMessageAudience? audience,
    ProgramMessageTemplate? template,
  }) => ProgramMessageDraft(
    anchorKind: anchorKind ?? draft.anchorKind,
    anchorId: clearAnchor ? null : anchorId ?? draft.anchorId,
    offsetMinutes: offsetMinutes ?? draft.offsetMinutes,
    scheduledAt: draft.scheduledAt,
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
    final copy = catchFieldCopy(l10n);
    final functionIds = [for (final function in functions) function.functionId];
    final flightIds = [for (final (id, _) in flights) id];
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
          HostProgramWhatsappQuestion(kind: kind, onConfirm: onConfirm),
        CatchSection(
          title: l10n.hostProgramMessageWhen,
          dividers: CatchSectionPlacement.spaced,
          children: [
            CatchPageTabBar<ProgramMessageAnchorKind>.segmented(
              selected: draft.anchorKind,
              label: l10n.hostProgramMessageTiedToLabel,
              onChanged: (kind) => onChanged(
                _with(
                  anchorKind: kind,
                  clearAnchor: true,
                  // The lead times differ, so one that is not offered would
                  // be saved without being shown.
                  offsetMinutes:
                      hostProgramMessageOffsetsFor(
                        kind,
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
                    CatchOption(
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
              CatchField.select(
                key: const ValueKey<String>('host-programme-message-function'),
                copy: copy,
                title: l10n.hostProgramMessageFunction,
                contractExemption: 'A function of this programme.',
                values: functionIds,
                value: functionIds.contains(draft.anchorId)
                    ? draft.anchorId
                    : null,
                itemLabelBuilder: (id) => functions
                    .firstWhere((function) => function.functionId == id)
                    .name,
                onChanged: (id) => onChanged(_with(anchorId: id)),
              ),
            if (draft.anchorKind == ProgramMessageAnchorKind.flight)
              CatchField.select(
                key: const ValueKey<String>('host-programme-message-flight'),
                copy: copy,
                title: l10n.hostProgramMessageFlight,
                contractExemption: 'An inbound leg of this programme.',
                values: flightIds,
                value: flightIds.contains(draft.anchorId)
                    ? draft.anchorId
                    : null,
                itemLabelBuilder: (id) =>
                    flights.firstWhere((flight) => flight.$1 == id).$2,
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
              CatchIndexRow(
                key: const ValueKey<String>('host-programme-message-date'),
                icon: CatchIcons.date,
                title: l10n.hostProgramMessageSendOn,
                end: CatchRowEnd.value(
                  draft.scheduledAt == null
                      ? l10n.hostProgramCreatePick
                      : '${AppTimeFormatters.weekdayDayMonth(draft.scheduledAt!)}'
                            ' · ${AppTimeFormatters.time(draft.scheduledAt!)}',
                ),
                onTap: onPickDate,
              )
            else
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                wrap: true,
                children: [
                  for (final offset in hostProgramMessageOffsetsFor(
                    draft.anchorKind,
                  ))
                    CatchChip.choice(
                      key: ValueKey<String>(
                        'host-programme-message-offset-$offset',
                      ),
                      label: hostProgramMessageOffsetLabel(l10n, offset),
                      selected: draft.offsetMinutes == offset,
                      mode: CatchChipMode.single,
                      onPressed: () => onChanged(_with(offsetMinutes: offset)),
                    ),
                ],
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramMessageWho,
          dividers: CatchSectionPlacement.spaced,
          children: [
            for (final audience in ProgramMessageAudience.values)
              CatchChoiceTile(
                key: ValueKey<String>(
                  'host-programme-message-who-${audience.name}',
                ),
                variant: CatchChoiceTileVariant.row,
                contractExemption: 'Planned message audience.',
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
            if (!tiedToFunction && draft.goesToFunctionGuests)
              CatchField.select(
                key: const ValueKey<String>('host-programme-message-guests-of'),
                copy: copy,
                title: l10n.hostProgramMessageFunction,
                contractExemption: 'A function of this programme.',
                values: functionIds,
                value: functionIds.contains(draft.guestsFunctionId)
                    ? draft.guestsFunctionId
                    : null,
                itemLabelBuilder: (id) => functions
                    .firstWhere((function) => function.functionId == id)
                    .name,
                onChanged: (id) => onChanged(_with(audienceFunctionId: id)),
              ),
            if (draft.leavesByHotel)
              CatchNotice.inline(
                key: const ValueKey<String>('host-programme-message-by-hotel'),
                tone: CatchNoticeTone.neutral,
                icon: CatchIcons.hotel,
                body: l10n.hostProgramMessageCarsTiming,
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramMessageWhat,
          dividers: CatchSectionPlacement.spaced,
          children: [
            CatchField.select(
              key: const ValueKey<String>('host-programme-message-template'),
              copy: copy,
              title: l10n.hostProgramMessageTemplate,
              contractExemption: 'A WhatsApp template for programmes.',
              values: ProgramMessageTemplate.values,
              value: draft.template,
              itemLabelBuilder: (template) =>
                  hostProgramMessageTemplateLabel(l10n, template),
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
            confirmed: whatsapp.required,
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
