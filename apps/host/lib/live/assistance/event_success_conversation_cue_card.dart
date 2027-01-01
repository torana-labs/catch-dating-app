import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_conversation_cue.dart';
import 'package:catch_pages/live_room/event_success_conversation_cue_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Conversation cues for the room: the first three, and the moment they are
/// for at the end of the title.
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
    return CatchSection(
      title: title,
      note: moment.label(context.l10n),
      footer: switch (subtitle) {
        final subtitle? => CatchText(
          subtitle,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        null => null,
      },
      children: [for (final cue in cues.take(3)) ConversationCueRow(cue: cue)],
    );
  }
}

/// One cue: its title, when it suits, and what to say.
class ConversationCueRow extends StatelessWidget {
  const ConversationCueRow({super.key, required this.cue});

  final EventSuccessConversationCue cue;

  @override
  Widget build(BuildContext context) =>
      CatchFactRow(label: cue.title, value: '${cue.contextLabel}\n${cue.body}');
}
