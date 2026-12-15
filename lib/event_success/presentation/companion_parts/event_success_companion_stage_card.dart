part of '../event_success_companion_screen.dart';

// The live step's prompt, conversation cue and cue cards, with the skip
// every prompt offers and the section header above them.

class StagePromptCard extends StatefulWidget {
  const StagePromptCard({super.key, required this.prompt, this.title});

  final String prompt;
  final String? title;

  @override
  State<StagePromptCard> createState() => _StagePromptCardState();
}

class _StagePromptCardState extends State<StagePromptCard> {
  bool _skipped = false;

  @override
  void didUpdateWidget(covariant StagePromptCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // A new prompt (the next step) is offered again.
    if (oldWidget.prompt != widget.prompt) _skipped = false;
  }

  @override
  Widget build(BuildContext context) {
    if (_skipped) return const SizedBox.shrink();
    return CompanionStageSurface(
      child: CatchStack(
        children: [
          StageSectionHeader(
            icon: CatchIcons.chatBubbleOutlineRounded,
            label: widget.title ?? context.l10n.eventSuccessSocialMissionTitle,
          ),
          CatchText(widget.prompt, variant: CatchTextVariant.displaySm),
          CompanionPromptSkipRow(onSkip: () => setState(() => _skipped = true)),
        ],
      ),
    );
  }
}

/// Every prompt can be skipped. Skipping records nothing: it only puts the
/// prompt away for this step.
class CompanionPromptSkipRow extends StatelessWidget {
  const CompanionPromptSkipRow({super.key, required this.onSkip});

  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      gap: CatchStackGap.g4,
      align: CatchStackAlign.start,
      children: [
        CatchButton(
          key: const ValueKey('companionPromptSkip'),
          label: context.l10n.eventSuccessCompanionPromptSkip,
          variant: CatchButtonVariant.quiet,
          size: CatchButtonSize.sm,
          onPressed: onSkip,
        ),
        CatchText(
          context.l10n.eventSuccessCompanionPromptSkipNote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
  }
}

class StageConversationCueCard extends StatefulWidget {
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
  State<StageConversationCueCard> createState() =>
      _StageConversationCueCardState();
}

class _StageConversationCueCardState extends State<StageConversationCueCard> {
  bool _skipped = false;

  @override
  void didUpdateWidget(covariant StageConversationCueCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.title != widget.title ||
        oldWidget.cues.firstOrNull?.moment != widget.cues.firstOrNull?.moment) {
      _skipped = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final cues = widget.cues;
    final title = widget.title;
    final subtitle = widget.subtitle;
    if (cues.isEmpty || _skipped) return const SizedBox.shrink();

    final moment = cues.first.moment;
    final icon = switch (moment) {
      EventSuccessConversationCueMoment.live => CatchIcons.forumOutlined,
      EventSuccessConversationCueMoment.postEvent => CatchIcons.chatOutlined,
    };
    return CompanionStageSurface(
      child: CatchStack(
        children: [
          StageSectionHeader(icon: icon, label: title),
          if (subtitle != null)
            CatchText(subtitle, tone: CatchTextTone.secondary),
          for (final cue in cues.take(3)) StageCueCard(cue: cue),
          CompanionPromptSkipRow(onSkip: () => setState(() => _skipped = true)),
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
    return CompanionStageBanner(
      child: CatchStack(
        direction: CatchStackDirection.row,
        gap: CatchStackGap.g8,
        children: [
          Expanded(
            child: CatchStack(
              gap: CatchStackGap.g4,
              children: [
                CatchText(cue.title, variant: CatchTextVariant.titleRow),
                CatchText(
                  cue.body,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
              ],
            ),
          ),
          CatchIconAction.icon(
            icon: CatchIcons.contentCopyRounded,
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
      ),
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

/// A card's kicker: what the card is, quietly, above its main line.
class StageSectionHeader extends StatelessWidget {
  const StageSectionHeader({
    super.key,
    required this.icon,
    required this.label,
    this.trailing,
  });

  final IconData icon;
  final String label;

  /// A badge at the end of the kicker line: who can see the card.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g6,
      align: CatchStackAlign.center,
      children: [
        CatchIcon(icon, size: CatchIconSize.xs),
        Expanded(
          child: CatchText(
            label,
            variant: CatchTextVariant.labelKicker,
            tone: CatchTextTone.secondary,
            maxLines: 2,
          ),
        ),
        ?trailing,
      ],
    );
  }
}
