import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/event_formatters.dart';
import 'package:catch_dating_app/contexts/events/parts/event_catch_format.dart';
import 'package:catch_dating_app/pages/chat/chat_conversation_context.dart';
import 'package:catch_dating_app/pages/chat/widgets/chat_event_context_copy.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where a one-to-one chat comes from, at the top of the conversation: the
/// event's date tile in its format colour, its title, and how the two people
/// know each other ("You both ran", "Event question"). Without an event it
/// reads "You met at an event".
class ChatEventContextHeader extends StatelessWidget {
  const ChatEventContextHeader({
    super.key,
    required this.event,
    this.conversationContext = ChatConversationContext.match,
  });

  final Event? event;
  final ChatConversationContext conversationContext;

  @override
  Widget build(BuildContext context) {
    final event = this.event;
    final stamp = chatContextStampFor(
      event,
      conversationContext: conversationContext,
    );
    return CatchSurface(
      padding: CatchSurfacePadding.sm,
      child: CatchSection(
        children: [
          CatchIndexRow(
            key: const ValueKey<String>('chat-event-context'),
            date: event == null
                ? null
                : CatchIndexRowDate(
                    day: EventFormatters.shortWeekday(event.startTime),
                    date: '${event.startTime.day}',
                    format: catchFormatForActivity(event.activityKind),
                  ),
            icon: event == null ? CatchIcons.chat : null,
            title: event?.title ?? stamp,
            subtitle: event == null ? null : stamp,
            density: CatchIndexRowSize.regular,
            onTap: null,
          ),
        ],
      ),
    );
  }
}
