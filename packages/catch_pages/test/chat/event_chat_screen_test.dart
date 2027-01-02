import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_pages/chat/event_chat_controller.dart';
import 'package:catch_pages/chat/event_chat_screen.dart';
import 'package:catch_pages/chat/widgets/event_chat_page_body.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'event_chat_participants_widget_test.dart' show RoomFixtureController;

/// The event chat's own screen: its one "…" menu and what a host's
/// announcement switch does to a message.
class _Room extends RoomFixtureController {
  _Room({
    required this.host,
    required this.roomStatus,
    this.sends = true,
    this.mine = const [],
    this.sending,
  });

  final bool host;
  final String roomStatus;

  /// Whether a send is saved.
  final bool sends;

  /// The kinds of the viewer's own messages already in the room.
  final List<String> mine;

  /// Holds every send until it completes.
  final Completer<void>? sending;
  final sent = <(String, bool)>[];
  final moves = <EventChatAction>[];

  @override
  Future<EventChatState> build(String eventId) async {
    final base = await super.build(eventId);
    return EventChatState(
      uid: base.uid,
      access: EventChatAccess(
        eventId: eventId,
        title: 'Harbor quiz and late supper',
        organizerId: 'harbor',
        roomStatus: roomStatus,
        roomRevision: 1,
        membershipStatus: 'joined',
        membershipRevision: 1,
        canManage: host,
        canJoin: true,
        canReadMessages: true,
        canPostMessages: true,
        profileClaimRequired: false,
        termsVersion: 'event-chat-v1',
      ),
      messages: [
        for (final (index, kind) in mine.indexed)
          EventChatMessage(
            messageId: 'mine-$index',
            sequence: index,
            sentAt: DateTime(2026, 1, 1, 18, index),
            senderUid: base.uid,
            senderName: 'Maya',
            available: true,
            kind: kind,
            text: 'My $kind',
            reply: null,
            reactionCounts: const {},
            myReaction: null,
            myReactionRevision: 0,
          ),
      ],
      typing: const [],
      nextBeforeSequence: null,
      receivedAt: base.receivedAt,
      serverTimeMillis: 0,
      failure: sends ? null : StateError('connection lost'),
    );
  }

  @override
  Future<bool> send(
    String text, {
    required String reviewedUid,
    String? replyToMessageId,
    bool announcement = false,
  }) async {
    sent.add((text, announcement));
    await sending?.future;
    return sends;
  }

  @override
  Future<bool> updateAccess(
    EventChatAction action, {
    required String reviewedUid,
    DateTime? opensAt,
    DateTime? closesAt,
  }) async {
    moves.add(action);
    return true;
  }
}

Future<_Room> _pump(
  WidgetTester tester, {
  bool host = true,
  String roomStatus = 'open',
  bool sends = true,
  List<String> mine = const [],
  Completer<void>? sending,
  bool embedded = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = embedded
      ? const Size(1280, 900)
      : const Size(390, 844);
  addTearDown(tester.view.reset);
  final room = _Room(
    host: host,
    roomStatus: roomStatus,
    sends: sends,
    mine: mine,
    sending: sending,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWith((_) => Stream.value('maya')),
        eventChatControllerProvider('event').overrideWith(() => room),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: EventChatScreen(eventId: 'event', embedded: embedded),
      ),
    ),
  );
  await pumpFeatureUi(tester);
  return room;
}

final _menu = find.byKey(const ValueKey<String>('event-chat-menu'));
final _announcing = find.byKey(
  const ValueKey<String>('event-chat-announcement-preview'),
);

Future<void> _write(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(CatchTextInput), text);
  await tester.pump();
  await tester.tap(find.byKey(CatchComposerInput.sendButtonKey));
  await pumpFeatureUi(tester);
}

void main() {
  for (final embedded in [false, true]) {
    testWidgets('one "…" holds every action, embedded: $embedded', (
      tester,
    ) async {
      final room = await _pump(tester, embedded: embedded);
      expect(_menu, findsOneWidget);
      expect(
        find.byWidgetPredicate((widget) => widget is CatchActionMenu),
        findsOneWidget,
      );
      expect(findByTooltip('My event profile'), findsNothing);

      await tester.tap(_menu);
      await pumpFeatureUi(tester);
      // The host's own first, then what changes the room for everyone.
      expect(
        [
          for (final label in tester.widgetList<Text>(
            find.descendant(
              of: find.byType(CatchMenuRow<VoidCallback>),
              matching: find.byType(Text),
            ),
          ))
            label.data,
        ],
        [
          'My event profile',
          'Mute this chat',
          'Leave chat',
          'Close event chat',
          'Chat opening times',
          'Pause posting',
          'Announcements only',
          'Close chat for good',
        ],
      );
      await tester.tap(find.text('Pause posting'));
      await pumpFeatureUi(tester);
      expect(room.moves, [EventChatAction.pause]);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets("a guest's menu holds only what is theirs", (tester) async {
    await _pump(tester, host: false);
    await tester.tap(_menu);
    await pumpFeatureUi(tester);
    expect(find.byType(CatchMenuRow<VoidCallback>), findsNWidgets(3));
    expect(find.text('Close chat for good'), findsNothing);
    expect(findByTooltip('Send as an announcement'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the bar draws the event in a circle', (tester) async {
    await _pump(tester);
    final avatar = tester.widget<CatchAvatar>(
      find.descendant(
        of: find.byType(CatchTopBar),
        matching: find.byType(CatchAvatar),
      ),
    );
    expect(avatar.variant, CatchAvatarVariant.circle);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an announcement is chosen for one message', (tester) async {
    final room = await _pump(tester);
    expect(_announcing, findsNothing);
    await _write(tester, 'See you soon');

    await tester.tap(findByTooltip('Send as an announcement'));
    await pumpFeatureUi(tester);
    expect(_announcing, findsOneWidget);
    expect(
      find.text('Everyone who hasn’t muted this chat is notified right away.'),
      findsOneWidget,
    );
    await _write(tester, 'Doors open at eight');
    expect(_announcing, findsNothing);

    await _write(tester, 'Ask me anything');
    expect(room.sent, [
      ('See you soon', false),
      ('Doors open at eight', true),
      ('Ask me anything', false),
    ]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('it can be taken back, and a failed one stays chosen', (
    tester,
  ) async {
    final room = await _pump(tester, sends: false);
    await tester.tap(findByTooltip('Send as an announcement'));
    await pumpFeatureUi(tester);
    await _write(tester, 'Doors open at eight');
    expect(room.sent.single, ('Doors open at eight', true));
    // The room stays, and what went wrong stands over the words still there.
    expect(
      tester.getTopLeft(find.byType(CatchNotice)).dy,
      lessThan(tester.getTopLeft(find.text('Doors open at eight')).dy),
    );
    expect(_announcing, findsOneWidget);
    expect(find.text('Doors open at eight'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: _announcing,
        matching: findByTooltip('Send as a message instead'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(_announcing, findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('what was sent leaves the box, whatever it now replies to', (
    tester,
  ) async {
    final sending = Completer<void>();
    await _pump(tester, mine: ['message'], sending: sending);
    EventChatPageBody page() => tester.widget(find.byType(EventChatPageBody));
    await _write(tester, 'See you soon');
    page().onReply('mine-0');
    await tester.pump();
    sending.complete();
    await pumpFeatureUi(tester);

    expect(page().draft.text, isEmpty);
    expect(page().replyId, 'mine-0');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('words added while a message is sent are all that is left', (
    tester,
  ) async {
    final sending = Completer<void>();
    await _pump(tester, sending: sending);
    await _write(tester, 'See you soon');
    await tester.enterText(
      find.byType(CatchTextInput),
      'See you soon Bring a friend',
    );
    sending.complete();
    await pumpFeatureUi(tester);
    expect(find.text('Bring a friend'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a room for announcements only says what a host writes', (
    tester,
  ) async {
    final room = await _pump(tester, roomStatus: 'announcementsOnly');
    expect(findByTooltip('Send as an announcement'), findsNothing);
    expect(find.text('Announcement'), findsOneWidget);
    await _write(tester, 'Doors open at eight');
    expect(room.sent, [('Doors open at eight', true)]);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a host sees which of their messages were announcements', (
    tester,
  ) async {
    await _pump(tester, mine: ['announcement', 'message']);
    expect(find.text('My announcement'), findsOneWidget);
    expect(find.text('My message'), findsOneWidget);
    expect(find.text('Announcement'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
