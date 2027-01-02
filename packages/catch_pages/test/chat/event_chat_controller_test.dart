import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_messaging/data/event_chat_repository.dart';
import 'package:catch_messaging/data/event_chat_signals.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_messaging/domain/event_chat_timing.dart';
import 'package:catch_pages/chat/event_chat_controller.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_test_support/chats/event_chat_fixtures.dart'
    show roomAccess;
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'event_chat_signal_fake.dart';

EventChatMessage message(String text, {int sequence = 1, int revision = 0}) =>
    EventChatMessage(
      messageId: 'message-$sequence',
      sequence: sequence,
      sentAt: DateTime.utc(2026),
      senderUid: 'person',
      senderName: 'Sara',
      available: true,
      text: text,
      reply: null,
      reactionCounts: const {},
      myReaction: null,
      myReactionRevision: revision,
    );
EventChatPage page(
  String text, {
  int? cursor,
  int typingRevision = 0,
  int sequence = 1,
}) => EventChatPage(
  messages: [message(text, sequence: sequence)],
  nextBeforeSequence: cursor,
  typing: const [],
  ownTypingRevision: typingRevision,
  serverTimeMillis: 1000,
  typingHasMore: false,
);

class Repository extends Fake implements EventChatRepository {
  EventChatAccess available = roomAccess();
  EventChatPage currentPage = page('Initial');
  Object? readError;
  Completer<EventChatPage>? deferredRead;
  final cursors = <int?>[];
  final history = <int, EventChatPage>{};
  final sends = <(String, String?, String, Completer<void>)>[];
  final reactions = <(EventChatMessage, EventChatReaction?, String)>[];
  final typings = <(bool, int, Completer<int>)>[];
  @override
  Future<EventChatAccess> access(String eventId) async => available;
  @override
  Future<EventChatPage> messages(String eventId, {int? beforeSequence}) async {
    cursors.add(beforeSequence);
    if (readError != null) throw readError!;
    if (deferredRead case final pending?) {
      deferredRead = null;
      return pending.future;
    }
    return history[beforeSequence] ?? currentPage;
  }

  @override
  Future<void> send(
    String uid,
    String eventId,
    String text,
    String? replyToMessageId,
    String requestId,
  ) {
    final pending = Completer<void>();
    sends.add((text, replyToMessageId, requestId, pending));
    return pending.future;
  }

  @override
  Future<void> react(
    String uid,
    String eventId,
    EventChatMessage message,
    EventChatReaction? reaction,
    String requestId,
  ) async {
    reactions.add((message, reaction, requestId));
  }

  @override
  Future<int> typing(
    String uid,
    String eventId,
    bool isTyping,
    int expectedRevision,
  ) {
    final pending = Completer<int>();
    typings.add((isTyping, expectedRevision, pending));
    return pending.future;
  }
}

void main() {
  late Repository repository;
  late ProviderContainer container;
  late FakeEventChatSignals signals;
  late DateTime now;
  final provider = eventChatControllerProvider('event');
  setUp(() {
    repository = Repository();
    signals = FakeEventChatSignals();
    now = DateTime.utc(2026);
    container = ProviderContainer(
      overrides: [
        eventChatNowProvider.overrideWithValue(() => now),
        uidProvider.overrideWith((ref) => Stream.value('person')),
        eventChatRepositoryProvider.overrideWithValue(repository),
        eventChatSignalSourceProvider.overrideWithValue(signals),
      ],
    );
    container.listen(provider, (_, _) {});
  });
  tearDown(() => container.dispose());

  test(
    'a moved message signal reads the chat at once; the baseline does not',
    () async {
      await container.read(provider.future);
      final opening = repository.cursors.length;
      signals.emit(message: 4, typing: 2);
      await flushTestEventQueue();
      expect(repository.cursors, hasLength(opening));
      repository.currentPage = page('After the signal', sequence: 2);
      signals.emit(message: 5, typing: 2);
      await flushTestEventQueue();
      expect(repository.cursors, hasLength(opening + 1));
      expect(
        container.read(provider).requireValue.messages.single.text,
        'After the signal',
      );
      // Access changes read again too; nothing reads without a signal.
      signals.emit(message: 5, typing: 2, access: 1);
      await flushTestEventQueue();
      expect(repository.cursors, hasLength(opening + 2));
    },
  );

  test('typing alone reads again at most every typingRefreshGap', () async {
    await container.read(provider.future);
    signals.emit(typing: 1);
    await flushTestEventQueue();
    final opening = repository.cursors.length;
    // The opening read was just now: typing waits for the gap.
    signals.emit(typing: 2);
    signals.emit(typing: 3);
    await flushTestEventQueue();
    expect(repository.cursors, hasLength(opening));
    container.invalidate(provider);
    await container.read(provider.future);
    signals.emit(typing: 4);
    await flushTestEventQueue();
    final reopened = repository.cursors.length;
    // Once the gap has passed since the last read, typing reads at once.
    now = now.add(EventChatTiming.typingRefreshGap);
    signals.emit(typing: 5);
    await flushTestEventQueue();
    expect(repository.cursors, hasLength(reopened + 1));
  });

  test('a background chat ignores signals until it returns', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    signals.emit(message: 1);
    await flushTestEventQueue();
    final before = repository.cursors.length;
    controller.setForeground(false);
    signals.emit(message: 2);
    await flushTestEventQueue();
    expect(repository.cursors, hasLength(before));
    controller.setForeground(true);
    await flushTestEventQueue();
    expect(repository.cursors, hasLength(before + 1));
  });

  test('lost send acknowledgement retries the exact payload ID once', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    final first = controller.send(' Hello ', reviewedUid: 'person');
    // The same one again is the same send.
    final again = controller.send('Hello', reviewedUid: 'person');
    expect(repository.sends, hasLength(1));
    repository.sends.last.$4.completeError(StateError('connection lost'));
    expect(await first, false);
    expect(await again, false);
    // The chat stays, and says why until the next try.
    final kept = container.read(provider).requireValue;
    expect(kept.messages.single.text, 'Initial');
    expect(kept.failure, isA<StateError>());
    await controller.refresh();
    expect(container.read(provider).requireValue.failure, isA<StateError>());
    final retry = controller.send('Hello', reviewedUid: 'person');
    expect(repository.sends.last.$3, repository.sends.first.$3);
    repository.sends.last.$4.complete();
    expect(container.read(provider).requireValue.sending, true);
    expect(await retry, true);
    expect(container.read(provider).requireValue.failure, isNull);
    expect(repository.sends.last.$1, 'Hello');
  });

  test('a reaction picked while a message is sent waits for it', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    final message = container.read(provider).requireValue.messages.single;
    final sent = controller.send('Hello', reviewedUid: 'person');
    final liked = controller.react(
      message,
      EventChatReaction.like,
      reviewedUid: 'person',
    );
    // A second thought before the first was saved counts too.
    final loved = controller.react(
      message,
      EventChatReaction.love,
      reviewedUid: 'person',
    );
    expect(repository.reactions, isEmpty);
    repository.sends.last.$4.complete();
    expect(await sent, true);
    expect(await liked, true);
    expect(await loved, true);
    expect(repository.reactions.map((reaction) => reaction.$2), [
      EventChatReaction.like,
      EventChatReaction.love,
    ]);
  });

  test(
    'failed authority refresh removes messages and disables new writes',
    () async {
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      repository.readError = StateError('access denied');
      await controller.refresh();
      expect(container.read(provider).asData, isNull);
      expect(
        await controller.send('Cannot leak', reviewedUid: 'person'),
        false,
      );
      expect(repository.sends, isEmpty);
      repository.readError = null;
      repository.available = roomAccess(admitted: false);
      await controller.refresh();
      final state = container.read(provider).requireValue;
      expect(state.messages, isEmpty);
      expect(state.canSend, false);
    },
  );

  test('a refusal reads the chat again, a lost connection does not', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    Future<void> fail(Object error) async {
      final sent = controller.send('Hello', reviewedUid: 'person');
      repository.sends.last.$4.completeError(error);
      expect(await sent, false);
      await flushTestEventQueue();
    }

    final reads = repository.cursors.length;
    await fail(const NetworkException('offline', 'No connection.'));
    expect(repository.cursors, hasLength(reads));
    expect(container.read(provider).requireValue.messages, isNotEmpty);

    repository.available = roomAccess(admitted: false);
    await fail(const PermissionException('No access.'));
    final closed = container.read(provider).requireValue;
    expect(closed.messages, isEmpty);
    expect(closed.failure, isA<PermissionException>());
  });

  test('a send that fails in the background shows no messages', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    final sent = controller.send('Hello', reviewedUid: 'person');
    controller.setForeground(false);
    repository.sends.last.$4.completeError(StateError('connection lost'));
    expect(await sent, false);
    expect(container.read(provider).asData, isNull);
    // Coming back says so, over the messages read again.
    controller.setForeground(true);
    await flushTestEventQueue();
    final back = container.read(provider).requireValue;
    expect(back.failure, isA<StateError>());
    expect(back.messages, isNotEmpty);
  });

  test('what changes while a message is on its way is read', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    final sent = controller.send('Hello', reviewedUid: 'person');
    // Taken out of the chat meanwhile, and then the connection is lost.
    repository.available = roomAccess(admitted: false);
    await controller.refresh();
    expect(container.read(provider).requireValue.messages, isEmpty);
    expect(container.read(provider).requireValue.sending, true);
    repository.sends.last.$4.completeError(
      const NetworkException('offline', 'No connection.'),
    );
    expect(await sent, false);
    final left = container.read(provider).requireValue;
    expect(left.messages, isEmpty);
    expect(left.busy, false);
  });

  test('a look at another page keeps the message on its way', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    final sent = controller.send('Hello', reviewedUid: 'person');
    controller
      ..setForeground(false)
      ..setForeground(true);
    await flushTestEventQueue();
    expect(container.read(provider).requireValue.sending, true);
    repository.sends.last.$4.complete();
    expect(await sent, true);
    final done = container.read(provider).requireValue;
    expect((done.busy, done.failure), (false, null));
  });

  test('late read cannot restore content after backgrounding', () async {
    await container.read(provider.future);
    final controller = container.read(provider.notifier);
    final deferred = Completer<EventChatPage>();
    repository.deferredRead = deferred;
    final refresh = controller.refresh();
    await flushTestEventQueue();
    controller.setForeground(false);
    deferred.complete(page('Late private content'));
    await refresh;
    expect(container.read(provider).asData, isNull);
    expect(await controller.send('No', reviewedUid: 'person'), false);
    controller.setForeground(true);
    await flushTestEventQueue();
    expect(
      container.read(provider).requireValue.messages.single.text,
      'Initial',
    );
  });

  test(
    'new message snapshot and reaction revision replace stale copies',
    () async {
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      final old = container.read(provider).requireValue.messages.single;
      repository.currentPage = EventChatPage(
        messages: [message('Redacted/replaced', revision: 2)],
        nextBeforeSequence: null,
        typing: const [],
        ownTypingRevision: 0,
        serverTimeMillis: 1000,
        typingHasMore: false,
      );
      await controller.refresh();
      expect(
        await controller.react(
          old,
          EventChatReaction.love,
          reviewedUid: 'person',
        ),
        false,
      );
      expect(repository.reactions, isEmpty);
      final current = container.read(provider).requireValue.messages.single;
      expect(
        await controller.react(
          current,
          EventChatReaction.love,
          reviewedUid: 'person',
        ),
        true,
      );
      expect(repository.reactions.single.$1.myReactionRevision, 2);
    },
  );

  test(
    'older history is re-read rather than retaining stale reply copies',
    () async {
      repository.currentPage = page('Newest', cursor: 3, sequence: 3);
      repository.history[3] = page('Older', sequence: 2);
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      final earlier = controller.loadEarlier();
      await controller.loadEarlier();
      await earlier;
      expect(repository.cursors, [null, null, 3]);
      expect(
        container.read(provider).requireValue.messages.map((m) => m.text),
        ['Newest', 'Older'],
      );
      repository.history[3] = page('Now unavailable', sequence: 2);
      await controller.refresh();
      expect(
        container.read(provider).requireValue.messages.map((m) => m.text),
        ['Newest', 'Now unavailable'],
      );
      expect(repository.cursors, [null, null, 3, null, 3]);
    },
  );

  test(
    'earlier messages asked for while a reaction is on its way come after it',
    () async {
      repository.currentPage = page('Newest', cursor: 3, sequence: 3);
      repository.history[3] = page('Older', sequence: 2);
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      final reacted = controller.react(
        container.read(provider).requireValue.messages.single,
        EventChatReaction.love,
        reviewedUid: 'person',
      );
      expect(container.read(provider).requireValue.busy, isTrue);
      await controller.loadEarlier();
      await controller.loadEarlier();
      expect(await reacted, isTrue);
      expect(
        container.read(provider).requireValue.messages.map((m) => m.text),
        ['Newest', 'Older'],
      );
      expect(repository.cursors, [null, null, 3], reason: 'one page more');
    },
  );

  test(
    'earlier messages asked for while a message is refused still come',
    () async {
      repository.currentPage = page('Newest', cursor: 3, sequence: 3);
      repository.history[3] = page('Older', cursor: 2, sequence: 2);
      repository.history[2] = page('Oldest');
      List<String?> shown() => [
        for (final message in container.read(provider).requireValue.messages)
          message.text,
      ];
      Future<bool> send(String text) =>
          container.read(provider.notifier).send(text, reviewedUid: 'person');
      await container.read(provider.future);
      final controller = container.read(provider.notifier);

      // A refusal reads the chat again, with the page asked for.
      var sent = send('Hello');
      await controller.loadEarlier();
      repository.sends.last.$4.completeError(StateError('refused'));
      expect(await sent, isFalse);
      await flushTestEventQueue();
      expect(shown(), ['Newest', 'Older']);

      // A signal meanwhile brings the page; being offline does not take it.
      sent = send('Hello again');
      await controller.loadEarlier();
      signals
        ..emit(message: 4)
        ..emit(message: 5);
      await flushTestEventQueue();
      expect(shown(), ['Newest', 'Older', 'Oldest']);
      repository.sends.last.$4.completeError(
        const NetworkException('offline', 'No connection'),
      );
      expect(await sent, isFalse);
      await controller.refresh();
      expect(shown(), ['Newest', 'Older', 'Oldest']);
    },
  );

  test(
    'in-flight typing start is followed by stop with acknowledged revision',
    () async {
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      controller.draftChanged(true);
      controller.draftChanged(false);
      expect(repository.typings, hasLength(1));
      repository.typings[0].$3.complete(1);
      await flushTestEventQueue();
      expect(repository.typings, hasLength(2));
      expect(repository.typings[1].$1, false);
      expect(repository.typings[1].$2, 1);
      repository.typings[1].$3.complete(2);
      await flushTestEventQueue();
      await controller.refresh();
      expect(repository.typings, hasLength(2));
    },
  );

  test(
    'an idle unsent draft stops typing instead of sending heartbeats',
    () async {
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      controller.draftChanged(true);
      repository.typings.last.$3.complete(1);
      await flushTestEventQueue();
      now = now.add(const Duration(seconds: 7));
      await controller.refresh();
      expect(repository.typings, hasLength(2));
      expect(repository.typings.last.$1, false);
      repository.typings.last.$3.complete(2);
      await flushTestEventQueue();
      now = now.add(const Duration(seconds: 7));
      await controller.refresh();
      expect(repository.typings, hasLength(2));
    },
  );

  test('typing expiry uses server time even when device clock differs', () {
    final received = DateTime.utc(2030);
    final state = EventChatState(
      uid: 'person',
      access: roomAccess(),
      messages: [],
      typing: [
        const EventChatTyping(
          uid: 'other',
          displayName: 'Alex',
          expiresAtMillis: 2000,
        ),
      ],
      nextBeforeSequence: null,
      receivedAt: received,
      serverTimeMillis: 1000,
    );
    expect(state.typingAt(received), hasLength(1));
    expect(state.typingAt(received.add(const Duration(seconds: 2))), isEmpty);
  });

  test(
    'a previous account cannot replace current messages or clear its state',
    () async {
      container.dispose();
      final accounts = StreamController<String?>();
      addTearDown(accounts.close);
      container = ProviderContainer(
        overrides: [
          uidProvider.overrideWith((ref) => accounts.stream),
          eventChatRepositoryProvider.overrideWithValue(repository),
          eventChatSignalSourceProvider.overrideWithValue(signals),
        ],
      );
      container.listen(provider, (_, _) {});
      accounts.add('person');
      await flushTestEventQueue();
      await container.read(provider.future);
      final controller = container.read(provider.notifier);
      final pending = controller.send(
        'Only account one',
        reviewedUid: 'person',
      );
      accounts.add('other');
      repository.currentPage = page('Account two');
      await flushTestEventQueue();
      await container.read(provider.future);
      repository.sends.last.$4.complete();
      expect(await pending, false);
      expect(container.read(provider).requireValue.uid, 'other');
      expect(
        await controller.send('Old screen draft', reviewedUid: 'person'),
        false,
      );
      expect(
        await controller.updateAccess(
          EventChatAction.leave,
          reviewedUid: 'person',
        ),
        false,
      );
      expect(
        await controller.react(
          container.read(provider).requireValue.messages.single,
          EventChatReaction.love,
          reviewedUid: 'person',
        ),
        false,
      );
      expect(repository.sends, hasLength(1));
      expect(
        container.read(provider).requireValue.messages.single.text,
        'Account two',
      );
    },
  );
}
