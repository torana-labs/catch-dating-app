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

/// The guest assistant (RbProgAssistant): whether it answers, the wedding's
/// number, what it may answer and read, its languages, who everything else
/// goes to and how soon, and what it never does.
class HostProgramAssistantBody extends StatelessWidget {
  const HostProgramAssistantBody({
    super.key,
    required this.status,
    required this.settings,
    required this.onChange,
    required this.onRetry,
    required this.onTry,
    required this.onSavedReplies,
    this.preview,
    this.previewing = false,
    this.previewFailed = false,
    this.failed = const [],
  });

  final HostProgramStatus status;
  final ProgramAssistantSettings? settings;

  /// Asks the assistant a guest's question without sending anything.
  final ValueChanged<String> onTry;

  /// Opens the replies the team keeps for guests.
  final VoidCallback onSavedReplies;

  /// The last "Try it" result, if any.
  final ProgramAssistantPreview? preview;
  final bool previewing;
  final bool previewFailed;

  /// Saves one change; the screen fences it with the settings revision.
  final ValueChanged<ProgramAssistantSettingsChange> onChange;
  final VoidCallback onRetry;

  /// The changes that were not saved; their sections say so.
  final List<ProgramAssistantSettingsChange> failed;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settings = this.settings;
    if (status != HostProgramStatus.ready || settings == null) {
      return HostProgramStateBody(status: status, onRetry: onRetry);
    }
    final sender = settings.sender;
    final topics = [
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
    ];
    final reads = [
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
    ];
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
        _AssistantSettingsSection(
          failed: failed.any((change) => change.enabled != null),
          children: [
            CatchSettingRow(
              key: const ValueKey<String>('host-programme-assistant-on'),
              title: l10n.hostProgramInboxAssistantOn,
              support: l10n.hostProgramInboxAssistantOnNote,
              value: settings.enabled,
              contractExemption: _exemption,
              onChanged: (on) =>
                  onChange(ProgramAssistantSettingsChange(enabled: on)),
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramInboxAssistantNumber,
          note: sender != null && !sender.boundToProgram
              ? l10n.hostProgramInboxAssistantSharedNumber
              : l10n.hostProgramInboxAssistantNumberNote,
          children: [
            CatchFactRow(
              key: const ValueKey<String>('host-programme-assistant-number'),
              label:
                  sender?.displayPhoneNumber ??
                  l10n.hostProgramInboxAssistantNoNumber,
              value: [
                sender?.connected == true
                    ? l10n.hostProgramInboxAssistantConnected
                    : l10n.hostProgramInboxAssistantNotConnected,
                if (sender?.verifiedName case final name?)
                  l10n.hostProgramInboxAssistantShowsAs(name: name),
              ].join('\n'),
            ),
          ],
        ),
        _AssistantSettingsSection(
          title: l10n.hostProgramInboxAssistantMayAnswer,
          failed: failed.any((change) => change.answerTopics != null),
          children: [
            for (final (topic, title, note) in topics)
              CatchSettingRow(
                key: ValueKey<String>(
                  'host-programme-assistant-topic-${topic.name}',
                ),
                title: title,
                support: note,
                value: settings.answerTopics.contains(topic),
                contractExemption: _exemption,
                onChanged: (on) => onChange(
                  ProgramAssistantSettingsChange(
                    answerTopics: toggled(settings.answerTopics, topic, on),
                  ),
                ),
              ),
          ],
        ),
        _AssistantSettingsSection(
          title: l10n.hostProgramInboxAssistantReads,
          failed: failed.any((change) => change.attachmentReads != null),
          children: [
            for (final (attachment, title, note) in reads)
              CatchSettingRow(
                key: ValueKey<String>(
                  'host-programme-assistant-read-${attachment.name}',
                ),
                title: title,
                support: note,
                value: settings.attachmentReads.contains(attachment),
                contractExemption: _exemption,
                onChanged: (on) => onChange(
                  ProgramAssistantSettingsChange(
                    attachmentReads: toggled(
                      settings.attachmentReads,
                      attachment,
                      on,
                    ),
                  ),
                ),
              ),
          ],
        ),
        _AssistantSettingsSection(
          title: l10n.hostProgramInboxLanguages,
          note: settings.languages.length == 1
              ? l10n.hostProgramInboxLanguagesLast
              : l10n.hostProgramInboxLanguagesNote(
                  language: hostProgramInboxLanguageName(
                    l10n,
                    settings.languages.first,
                  ),
                ),
          failed: failed.any((change) => change.languages != null),
          children: [
            for (final language in ProgramAssistantLanguage.values)
              CatchSettingRow(
                key: ValueKey<String>(
                  'host-programme-assistant-language-${language.name}',
                ),
                title: hostProgramInboxLanguageName(l10n, language),
                value: settings.languages.contains(language),
                contractExemption: _exemption,
                // It always answers in at least one.
                onChanged:
                    settings.languages.length == 1 &&
                        settings.languages.contains(language)
                    ? null
                    : (on) => onChange(
                        ProgramAssistantSettingsChange(
                          languages: toggled(settings.languages, language, on),
                        ),
                      ),
              ),
          ],
        ),
        _AssistantSettingsSection(
          title: l10n.hostProgramInboxEverythingElse,
          empty: l10n.hostProgramInboxNoStaff,
          failed: failed.any((change) => change.escalationStaffUids != null),
          children: [
            for (final member in settings.staff)
              CatchPersonRow.pick(
                key: ValueKey<String>(
                  'host-programme-assistant-staff-${member.uid}',
                ),
                name: member.displayName,
                selected: settings.escalationStaffUids.contains(member.uid),
                onChanged: (on) => onChange(
                  ProgramAssistantSettingsChange(
                    escalationStaffUids: toggled(
                      settings.escalationStaffUids,
                      member.uid,
                      on,
                    ),
                  ),
                ),
              ),
          ],
        ),
        _AssistantSettingsSection(
          title: l10n.hostProgramInboxReplyWithin,
          failed: failed.any((change) => change.replyWithin != null),
          children: [
            for (final (value, label) in within)
              CatchChoiceRow(
                key: ValueKey<String>(
                  'host-programme-assistant-within-${value.name}',
                ),
                title: label,
                selected: settings.replyWithin == value,
                contractExemption: _exemption,
                onTap: () => onChange(
                  ProgramAssistantSettingsChange(replyWithin: value),
                ),
              ),
          ],
        ),
        CatchSection(
          children: [
            CatchLinkRow(
              key: const ValueKey<String>('host-programme-assistant-saved'),
              title: l10n.hostProgramSavedReplies,
              support: l10n.hostProgramSavedRepliesRowNote,
              onTap: onSavedReplies,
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
            if (previewFailed)
              CatchNotice.inline(
                key: const ValueKey<String>(
                  'host-programme-assistant-try-failed',
                ),
                tone: CatchNoticeTone.danger,
                icon: CatchIcons.error,
                body: l10n.hostProgramInboxTryItFailed,
              )
            else if (preview case final result?)
              HostProgramAssistantPreview(
                preview: result,
                senderName: sender?.verifiedName,
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostProgramInboxNeverDoes,
          children: [
            for (final rule in settings.neverDoes)
              CatchFactRow(
                label: hostProgramAssistantNeverDoesText(l10n, rule),
                value: null,
              ),
          ],
        ),
      ],
    );
  }
}

/// One group of settings, which says under its rows that the last change to
/// them was not saved.
class _AssistantSettingsSection extends StatelessWidget {
  const _AssistantSettingsSection({
    this.title,
    this.note,
    this.empty,
    required this.failed,
    required this.children,
  });

  final String? title;
  final String? note;
  final String? empty;
  final bool failed;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CatchSection(
    title: title,
    note: note,
    empty: empty,
    footer: failed
        ? CatchNotice.inline(
            key: const ValueKey<String>('host-programme-assistant-not-saved'),
            tone: CatchNoticeTone.danger,
            icon: CatchIcons.error,
            body: context.l10n.hostProgramInboxSaveFailed,
          )
        : null,
    children: children,
  );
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
