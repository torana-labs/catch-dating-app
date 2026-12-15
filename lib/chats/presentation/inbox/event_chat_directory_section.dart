import 'package:catch_dating_app/chats/presentation/inbox/event_chat_directory_controller.dart';
import 'package:catch_dating_app/contexts/messaging/domain/event_chat.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The "Event groups" section of Chats: one row for every event group the
/// guest is admitted to, including groups that have not opened yet.
class EventChatDirectorySection extends ConsumerWidget {
  const EventChatDirectorySection({
    super.key,
    required this.onSelected,
    this.selectedEventId,
  });

  final ValueChanged<String> onSelected;

  /// The group open beside the list on a wide window.
  final String? selectedEventId;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      CatchAsyncBoundary<List<EventChatAccess>>(
        value: ref.watch(eventChatDirectoryProvider),
        retainDataOn: const {},
        onRetry: () => ref.invalidate(eventChatDirectoryProvider),
        builder: (context, rooms) => EventChatDirectoryRowList(
          rooms: rooms,
          selectedEventId: selectedEventId,
          onSelected: onSelected,
        ),
      );
}

/// The event-group rows: the event's date tile, its title and where the
/// guest stands in the group ("Opens soon", "Joined").
class EventChatDirectoryRowList extends StatelessWidget {
  const EventChatDirectoryRowList({
    super.key,
    required this.rooms,
    required this.onSelected,
    this.selectedEventId,
  });

  final List<EventChatAccess> rooms;
  final ValueChanged<String> onSelected;
  final String? selectedEventId;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return CatchSection(
      key: const ValueKey<String>('chats-event-groups'),
      title: l.chatsEventGroups,
      children: [
        if (rooms.isEmpty)
          CatchNotice.inline(
            key: const ValueKey<String>('chats-event-groups-empty'),
            tone: CatchNoticeTone.neutral,
            icon: CatchIcons.people,
            title: l.eventChatsEmptyTitle,
            body: l.eventChatsEmptyBody,
          ),
        for (final room in rooms)
          CatchIndexRow(
            key: ValueKey<String>('event-chat-${room.eventId}'),
            date: switch (room.eventStartAtMillis) {
              final millis? => _dateOf(
                DateTime.fromMillisecondsSinceEpoch(millis),
              ),
              null => null,
            },
            icon: room.eventStartAtMillis == null ? CatchIcons.people : null,
            title: room.title,
            subtitle: !room.isRoomOpen
                ? l.eventChatsWaiting
                : room.profileClaimRequired
                ? l.eventChatsReviewProfile
                : room.hasJoined
                ? l.eventChatsJoined
                : l.eventChatsReady,
            density: CatchIndexRowSize.regular,
            selected: room.eventId == selectedEventId,
            chevron: true,
            onTap: () => onSelected(room.eventId),
          ),
      ],
    );
  }

  static CatchIndexRowDate _dateOf(DateTime start) => CatchIndexRowDate(
    day: AppTimeFormatters.shortWeekday(start),
    date: '${start.day}',
  );
}
