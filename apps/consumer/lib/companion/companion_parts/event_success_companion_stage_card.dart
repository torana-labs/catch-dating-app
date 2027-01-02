part of '../event_success_companion_screen.dart';

// The conversation cues and the first messages a guest can copy.

class StageConversationCueCard extends StatelessWidget {
  const StageConversationCueCard({
    super.key,
    required this.title,
    required this.cues,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<EventSuccessConversationCue> cues;

  @override
  Widget build(BuildContext context) {
    if (cues.isEmpty) return const SizedBox.shrink();

    return CompanionStageSurface(
      child: CatchStack(
        children: [
          CatchText(title, variant: CatchTextVariant.displaySm),
          if (subtitle case final subtitle?)
            CatchText(subtitle, tone: CatchTextTone.secondary),
          for (final cue in cues.take(3)) StageCueCard(cue: cue),
        ],
      ),
    );
  }
}

class StageCueCard extends StatelessWidget {
  const StageCueCard({super.key, required this.cue});

  final EventSuccessConversationCue cue;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CatchText(cue.title, variant: CatchTextVariant.titleRow),
              CatchText(cue.body, variant: CatchTextVariant.bodySmall),
            ],
          ),
        ),
        CatchIconAction.icon(
          icon: CatchIcons.copy,
          variant: CatchIconActionVariant.plain,
          tooltip: cue.moment == EventSuccessConversationCueMoment.postEvent
              ? context
                    .l10n
                    .eventSuccessEventSuccessCompanionLiveCardsMessageCopyOpener
              : context
                    .l10n
                    .eventSuccessEventSuccessCompanionLiveCardsMessageCopyCue,
          onPressed: () => _copyCue(context, cue),
        ),
      ],
    );
  }

  Future<void> _copyCue(
    BuildContext context,
    EventSuccessConversationCue cue,
  ) async {
    await Clipboard.setData(ClipboardData(text: cue.body));
    if (!context.mounted) return;
    showCatchNotice(
      context,
      cue.moment == EventSuccessConversationCueMoment.postEvent
          ? context
                .l10n
                .eventSuccessEventSuccessCompanionLiveCardsVisiblecopyOpenerCopied
          : context
                .l10n
                .eventSuccessEventSuccessCompanionLiveCardsVisiblecopyCueCopied,
    );
  }
}
