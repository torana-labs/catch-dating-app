import 'package:catch_consumer_app/chats/event_chat_directory_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_platform/riverpod_ui/catch_async_body.dart';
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
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    return CatchAsyncBody<List<EventChatAccess>>(
      value: ref.watch(eventChatDirectoryProvider),
      retainDataOn: const {},
      sample: _sample,
      failed: l.eventChatsFailed,
      onRetry: () => ref.invalidate(eventChatDirectoryProvider),
      // Before the guest is in any event group: the same empty state, type
      // and alignment as the People view's.
      emptyBuilder: (rooms) => rooms.isNotEmpty
          ? null
          : CatchEmptyState(
              key: const ValueKey<String>('chats-event-groups-empty'),
              icon: CatchIcons.people,
              title: l.eventChatsEmptyTitle,
              message: l.eventChatsEmptyBody,
              actions: [
                CatchButton(
                  label: l.sharedActionFindEvents,
                  onPressed: () => context.go(Routes.exploreScreen.path),
                ),
              ],
            ),
      sectionsBuilder: (rooms) => [
        EventChatDirectoryRowList(
          rooms: rooms,
          selectedEventId: selectedEventId,
          onSelected: onSelected,
        ),
      ],
    );
  }
}

/// Made-up groups of the usual shape, loaded as grey shapes.
final _sample = [
  for (var room = 0; room < 4; room += 1)
    EventChatAccess(
      eventId: 'sample-$room',
      title: CatchSkeleton.sampleRecordTitle,
      organizerId: '',
      roomStatus: 'open',
      roomRevision: 0,
      membershipStatus: 'joined',
      membershipRevision: 0,
      canManage: false,
      canJoin: false,
      canReadMessages: true,
      profileClaimRequired: false,
      termsVersion: '',
    ),
];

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
          CatchEventRow(
            key: ValueKey<String>('event-chat-${room.eventId}'),
            date: switch (room.eventStartAtMillis) {
              final millis? => _dateOf(
                DateTime.fromMillisecondsSinceEpoch(millis),
              ),
              null => CatchIndexRowDate.none(CatchIcons.people),
            },
            title: room.title,
            support: room.isRoomClosed
                ? l.eventChatClosed
                : !room.isRoomOpen
                ? l.eventChatsWaiting
                : room.profileClaimRequired
                ? l.eventChatsReviewProfile
                : room.hasJoined
                ? l.eventChatsJoined
                : l.eventChatsReady,
            selected: room.eventId == selectedEventId,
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
