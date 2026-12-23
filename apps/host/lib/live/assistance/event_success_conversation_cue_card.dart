import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_conversation_cue.dart';
import 'package:catch_pages/live_room/event_success_conversation_cue_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Conversation cues for the room: the title and moment above, then the
/// first three cues as rows, each with its context badge.
class EventSuccessConversationCueCard extends StatelessWidget {
  const EventSuccessConversationCueCard({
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
    final moment = cues.first.moment;
    return CatchSurface(
      padding: CatchSurfacePadding.md,
      child: CatchStack(
        children: [
          CatchStack(
            gap: CatchStackGap.g4,
            children: [
              CatchStack(
                direction: CatchStackDirection.row,
                gap: CatchStackGap.g8,
                wrap: true,
                align: CatchStackAlign.center,
                children: [
                  CatchText(title, variant: CatchTextVariant.titleBar),
                  CatchBadge(
                    label: moment.label(context.l10n),
                    tone: CatchBadgeTone.brand,
                    icon: switch (moment) {
                      EventSuccessConversationCueMoment.live =>
                        CatchIcons.conversations,
                      EventSuccessConversationCueMoment.postEvent =>
                        CatchIcons.chat,
                    },
                  ),
                ],
              ),
              if (subtitle case final subtitle?)
                CatchText(
                  subtitle,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
            ],
          ),
          CatchSection(
            children: [
              for (final cue in cues.take(3)) ConversationCueRow(cue: cue),
            ],
          ),
        ],
      ),
    );
  }
}

/// One cue: its title and context, and what to say under them.
class ConversationCueRow extends StatelessWidget {
  const ConversationCueRow({super.key, required this.cue});

  final EventSuccessConversationCue cue;

  @override
  Widget build(BuildContext context) {
    return CatchIndexRow(
      title: cue.title,
      titleMaxLines: 2,
      subtitle: cue.body,
      badge: CatchIndexRowBadge(label: cue.contextLabel),
      density: CatchIndexRowSize.regular,
      onTap: null,
      end: const CatchRowEnd.none(),
    );
  }
}
