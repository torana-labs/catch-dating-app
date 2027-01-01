import 'package:catch_consumer_app/chats/event_chat_directory_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// The Groups view of Chats: one row for every event group the guest is
/// admitted to, including groups that have not opened yet, or the empty
/// state centred in the view when there are none.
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
        // Before the guest is in any event group: the same empty state, type
        // and alignment as the People view's.
        builder: (context, rooms) => rooms.isEmpty
            ? CatchEmptyState(
                key: const ValueKey<String>('chats-event-groups-empty'),
                icon: CatchIcons.people,
                title: context.l10n.eventChatsEmptyTitle,
                message: context.l10n.eventChatsEmptyBody,
                actions: [
                  CatchButton(
                    label: context.l10n.sharedActionFindEvents,
                    onPressed: () => context.go(Routes.exploreScreen.path),
                  ),
                ],
              )
            : CatchPageBody.screen(
                child: EventChatDirectoryRowList(
                  rooms: rooms,
                  selectedEventId: selectedEventId,
                  onSelected: onSelected,
                ),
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
      children: [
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
            selected: room.eventId == selectedEventId,
            onTap: () => onSelected(room.eventId),
            end: const CatchRowEnd.opens(),
          ),
      ],
    );
  }

  static CatchIndexRowDate _dateOf(DateTime start) => CatchIndexRowDate(
    day: AppTimeFormatters.shortWeekday(start),
    date: '${start.day}',
  );
}
