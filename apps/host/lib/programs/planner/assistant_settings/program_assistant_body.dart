import 'package:catch_host_app/programs/planner/inbox/program_inbox_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_whatsapp_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

const _exemption =
    'Assistant settings travel with updateProgramAssistantSettings, which '
    'validates every field against its contract.';

/// The guest assistant (RbProgAssistant): the wedding's number, whether the
/// assistant answers, what it may answer and read, who everything else
/// goes to and how soon, its languages and what it never does.
class HostProgramAssistantBody extends StatelessWidget {
  const HostProgramAssistantBody({
    super.key,
    required this.status,
    required this.settings,
    required this.onChange,
    required this.onRetry,
    required this.onTry,
    required this.onSavedReplies,
    required this.onInvite,
    this.error,
    this.preview,
    this.previewing = false,
    this.busy = false,
  });

  final HostProgramStatus status;
  final ProgramAssistantSettings? settings;

  /// Asks the assistant a guest's question without sending anything.
  final ValueChanged<String> onTry;

  /// Why the settings could not be read.
  final Object? error;

  /// Opens the team, to invite someone the assistant can pass messages to.
  final VoidCallback onInvite;

  /// Opens the replies the team keeps for guests.
  final VoidCallback onSavedReplies;

  /// The last "Try it" result, if any.
  final ProgramAssistantPreview? preview;
  final bool previewing;

  /// Saves one change; the screen fences it with the settings revision.
  final ValueChanged<ProgramAssistantSettingsChange> onChange;
  final VoidCallback onRetry;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = this.settings;
    if (status != HostProgramStatus.ready || settings == null) {
      return HostProgramStateBody(
        status: status,
        title: l10n.loadFailedTheAssistant,
        error: error,
        onRetry: onRetry,
      );
    }
    final sender = settings.sender;
    final within = [
      (ProgramAssistantReplyWithin.hour, l10n.hostProgramInboxWithinHour),
      (
        ProgramAssistantReplyWithin.fourHours,
        l10n.hostProgramInboxWithinFourHours,
      ),
      (ProgramAssistantReplyWithin.sameDay, l10n.hostProgramInboxWithinSameDay),
    ];
    List<T> toggled<T>(List<T> current, T value, bool on) => [
      for (final item in current)
        if (item != value) item,
      if (on) value,
    ];
    return CatchPageBody.screen(
      children: [
        CatchSection(
          title: l10n.hostProgramInboxAssistantNumber,
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('host-programme-assistant-number'),
              icon: CatchIcons.chat,
              iconTone: sender?.connected == true
                  ? CatchIndexRowTone.success
                  : CatchIndexRowTone.warning,
              title:
                  sender?.displayPhoneNumber ??
                  l10n.hostProgramInboxAssistantNoNumber,
              subtitle: sender?.verifiedName == null
                  ? null
                  : l10n.hostProgramInboxAssistantShowsAs(
                      name: sender!.verifiedName!,
                    ),
              end: CatchRowEnd.value(
                sender?.connected == true
                    ? l10n.hostProgramInboxAssistantConnected
                    : l10n.hostProgramInboxAssistantNotConnected,
                tone: sender?.connected == true
                    ? CatchIndexRowTone.success
                    : CatchIndexRowTone.warning,
              ),
              onTap: null,
            ),
            CatchText(
              sender != null && !sender.boundToProgram
                  ? l10n.hostProgramInboxAssistantSharedNumber
                  : l10n.hostProgramInboxAssistantNumberNote,
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        CatchSection(
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('host-programme-assistant-saved'),
              icon: CatchIcons.edit,
              title: l10n.hostProgramSavedReplies,
              subtitle: l10n.hostProgramSavedRepliesRowNote,
              end: const CatchRowEnd.opens(),
              onTap: onSavedReplies,
            ),
          ],
        ),
        CatchSection(
          children: [
            CatchIndexRow(
              title: l10n.hostProgramInboxAssistantOn,
              subtitle: l10n.hostProgramInboxAssistantOnNote,
              onTap: null,
              end: CatchRowEnd.control(
                CatchToggleInput(
                  key: const ValueKey<String>('host-programme-assistant-on'),
                  value: settings.enabled,
                  semanticLabel: l10n.hostProgramInboxAssistantOn,
                  contractExemption: _exemption,
                  onChanged: busy
                      ? null
                      : (on) => onChange(
                          ProgramAssistantSettingsChange(enabled: on),
                        ),
                ),
              ),
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramInboxAssistantMayAnswer,
          children: [
            for (final (topic, title, note) in [
              (
                ProgramAssistantTopic.schedule,
                l10n.hostProgramInboxTopicSchedule,
                l10n.hostProgramInboxTopicScheduleNote,
              ),
              (
                ProgramAssistantTopic.dressCode,
                l10n.hostProgramInboxTopicDressCode,
                l10n.hostProgramInboxTopicDressCodeNote,
              ),
              (
                ProgramAssistantTopic.travel,
                l10n.hostProgramInboxTopicTravel,
                l10n.hostProgramInboxTopicTravelNote,
              ),
              (
                ProgramAssistantTopic.stay,
                l10n.hostProgramInboxTopicStay,
                l10n.hostProgramInboxTopicStayNote,
              ),
              (
                ProgramAssistantTopic.venues,
                l10n.hostProgramInboxTopicVenues,
                l10n.hostProgramInboxTopicVenuesNote,
              ),
              (
                ProgramAssistantTopic.rsvp,
                l10n.hostProgramInboxTopicRsvp,
                l10n.hostProgramInboxTopicRsvpNote,
              ),
            ])
              CatchIndexRow(
                title: title,
                subtitle: note,
                onTap: null,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: ValueKey<String>(
                      'host-programme-assistant-topic-${topic.name}',
                    ),
                    value: settings.answerTopics.contains(topic),
                    semanticLabel: title,
                    contractExemption: _exemption,
                    onChanged: busy
                        ? null
                        : (on) => onChange(
                            ProgramAssistantSettingsChange(
                              answerTopics: toggled(
                                settings.answerTopics,
                                topic,
                                on,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramInboxAssistantReads,
          children: [
            for (final (attachment, title, note) in [
              (
                ProgramAssistantAttachment.tickets,
                l10n.hostProgramInboxReadTickets,
                l10n.hostProgramInboxReadTicketsNote,
              ),
              (
                ProgramAssistantAttachment.ids,
                l10n.hostProgramInboxReadIds,
                l10n.hostProgramInboxReadIdsNote,
              ),
            ])
              CatchIndexRow(
                title: title,
                subtitle: note,
                onTap: null,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: ValueKey<String>(
                      'host-programme-assistant-read-${attachment.name}',
                    ),
                    value: settings.attachmentReads.contains(attachment),
                    semanticLabel: title,
                    contractExemption: _exemption,
                    onChanged: busy
                        ? null
                        : (on) => onChange(
                            ProgramAssistantSettingsChange(
                              attachmentReads: toggled(
                                settings.attachmentReads,
                                attachment,
                                on,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramInboxEverythingElse,
          whenEmpty: CatchEmptyReason.needsFirst(
            title: l10n.emptyAssistantEverythingElseGoesToTitle,
            action: CatchEmptyAction(
              key: const ValueKey<String>('host-programme-assistant-invite'),
              label: l10n.hostProgramTeamInviteShort,
              onPressed: onInvite,
            ),
          ),
          children: [
            for (final member in settings.staff)
              CatchIndexRow(
                title: member.displayName ?? member.uid,
                leading: CatchAvatar.system(
                  size: CatchAvatarSize.sm,
                  name: member.displayName ?? '',
                ),
                onTap: null,
                end: CatchRowEnd.control(
                  CatchToggleInput(
                    key: ValueKey<String>(
                      'host-programme-assistant-staff-${member.uid}',
                    ),
                    value: settings.escalationStaffUids.contains(member.uid),
                    semanticLabel: member.displayName ?? member.uid,
                    contractExemption: _exemption,
                    onChanged: busy
                        ? null
                        : (on) => onChange(
                            ProgramAssistantSettingsChange(
                              escalationStaffUids: toggled(
                                settings.escalationStaffUids,
                                member.uid,
                                on,
                              ),
                            ),
                          ),
                  ),
                ),
              ),
          ],
        ),
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              l10n.hostProgramInboxReplyWithin,
              variant: CatchTextVariant.labelAction,
            ),
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g6,
              wrap: true,
              children: [
                for (final (value, label) in within)
                  CatchChip.choice(
                    key: ValueKey<String>(
                      'host-programme-assistant-within-${value.name}',
                    ),
                    label: label,
                    selected: settings.replyWithin == value,
                    mode: CatchChipMode.single,
                    size: CatchChipSize.sm,
                    onPressed: busy
                        ? null
                        : () => onChange(
                            ProgramAssistantSettingsChange(replyWithin: value),
                          ),
                  ),
              ],
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramInboxLanguages,
          note: l10n.hostProgramInboxLanguagesNote,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchStack(
              direction: CatchStackDirection.row,
              gap: CatchStackGap.g6,
              wrap: true,
              children: [
                for (final language in ProgramAssistantLanguage.values)
                  CatchChip.choice(
                    key: ValueKey<String>(
                      'host-programme-assistant-language-${language.name}',
                    ),
                    label: hostProgramInboxLanguageName(l10n, language),
                    selected: settings.languages.contains(language),
                    mode: CatchChipMode.multiple,
                    size: CatchChipSize.sm,
                    onPressed:
                        busy ||
                            (settings.languages.length == 1 &&
                                settings.languages.contains(language))
                        ? null
                        : () => onChange(
                            ProgramAssistantSettingsChange(
                              languages: toggled(
                                settings.languages,
                                language,
                                !settings.languages.contains(language),
                              ),
                            ),
                          ),
                  ),
              ],
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramInboxTryIt,
          dividers: CatchSectionPlacement.none,
          children: [
            CatchComposerInput(
              key: const ValueKey<String>('host-programme-assistant-try'),
              placeholder: l10n.hostProgramInboxTryItAsk,
              sendLabel: l10n.hostProgramInboxTryItSend,
              onSend: previewing ? null : onTry,
            ),
            if (preview case final result?)
              HostProgramAssistantPreview(
                preview: result,
                senderName: sender?.verifiedName,
              ),
          ],
        ),
        if (CatchFilled.of(settings.neverDoes) case final rules?)
          CatchSection(
            title: l10n.hostProgramInboxNeverDoes,
            children: [
              for (final rule in rules)
                CatchIndexRow(
                  icon: CatchIcons.block,
                  title: hostProgramAssistantNeverDoesText(l10n, rule),
                  onTap: null,
                  end: const CatchRowEnd.none(),
                ),
            ],
          ),
      ],
    );
  }
}

String hostProgramAssistantNeverDoesText(
  AppLocalizations l10n,
  ProgramAssistantNeverDoes rule,
) => switch (rule) {
  ProgramAssistantNeverDoes.changesBookings =>
    l10n.hostProgramInboxNeverPromises,
  ProgramAssistantNeverDoes.sharesOtherGuests =>
    l10n.hostProgramInboxNeverShares,
  ProgramAssistantNeverDoes.guesses => l10n.hostProgramInboxNeverGuesses,
  ProgramAssistantNeverDoes.promisesForPlanner =>
    l10n.hostProgramInboxNeverPromisesForPlanner,
};

/// One "Try it" result: the answer as the guest would see it, or what the
/// assistant would do instead.
class HostProgramAssistantPreview extends StatelessWidget {
  const HostProgramAssistantPreview({
    super.key,
    required this.preview,
    required this.senderName,
  });

  final ProgramAssistantPreview preview;
  final String? senderName;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final reply = preview.reply;
    if (preview.outcome == ProgramAssistantPreviewOutcome.answer &&
        reply != null) {
      return CatchChatBubble(
        key: const ValueKey<String>('host-programme-assistant-try-answer'),
        text: reply,
        author: CatchChatAuthor(
          name: senderName ?? l10n.hostProgramInboxAssistantTitle,
        ),
      );
    }
    return CatchNotice.inline(
      key: const ValueKey<String>('host-programme-assistant-try-passed'),
      tone: CatchNoticeTone.neutral,
      icon: CatchIcons.flag,
      body: preview.outcome == ProgramAssistantPreviewOutcome.unavailable
          ? l10n.hostProgramInboxTryItOff
          : [
              l10n.hostProgramInboxTryItPassed,
              if (preview.reason case final reason?)
                hostProgramInboxEscalationText(l10n, reason),
            ].join(' '),
    );
  }
}
