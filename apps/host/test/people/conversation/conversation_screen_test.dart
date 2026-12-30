import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_contact_message.dart';
import 'package:catch_audience/domain/crm/host_whatsapp_thread.dart';
import 'package:catch_connections/data/match_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/people/conversation/conversation_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_drafts.dart';
import 'package:catch_host_app/people/conversation/conversation_pages_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/conversation/conversation_screen.dart';
import 'package:catch_kernel/brand.dart';
import 'package:catch_messaging/data/conversation_repository.dart';
import 'package:catch_messaging/domain/chat_message.dart';
import 'package:catch_pages/inbox/chats_list_view_model.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/people/conversation/conversation_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Conversations extends Fake implements ConversationRepository {
  final sent = <({String endpoint, String body, String? operation})>[];
  final completion = Completer<void>();
  @override
  Future<void> sendTextMessage({
    required String conversationId,
    required String senderId,
    required String text,
    String? messageId,
  }) {
    sent.add((endpoint: conversationId, body: text, operation: messageId));
    return completion.future;
  }

  @override
  Future<void> markRead({
    required String conversationId,
    required String uid,
  }) async {}
}

class _Whatsapp extends Fake implements HostWhatsappRepository {
  final sent = <String>[];
  @override
  Future<void> sendWhatsappReply({
    required String organizerId,
    required HostWhatsappThreadDetail thread,
    required String body,
    required String idempotencyKey,
  }) async {
    sent.add(thread.threadId);
  }
}

/// The guest's WhatsApp thread, written to last a day after the app's.
HostWhatsappThreadDetail _whatsappThread({
  String uid = 'guest',
  bool open = true,
}) => HostWhatsappThreadDetail(
  organizerId: 'org',
  threadId: 'wa-id',
  contactId: 'contact',
  linkedUid: uid,
  displayName: 'Same name',
  lastInboundAt: DateTime(2026, 9, 11),
  serviceWindowExpiresAt: DateTime.now().add(const Duration(hours: 1)),
  serviceWindowOpen: open,
  messagesTruncated: false,
  messages: [
    HostWhatsappMessage(
      messageId: 'same',
      direction: HostWhatsappMessageDirection.inbound,
      body: 'WhatsApp history',
      occurredAt: DateTime(2026, 9, 11),
    ),
  ],
);

void main() {
  Widget screen(
    _Conversations conversations,
    _Whatsapp whatsapp, {
    String detailUid = 'guest',
    bool validCatch = true,
    // The lists hold nobody, and reading the conversation by its id fails.
    Object? missing,
    VoidCallback? onBack,
    Stream<HostWhatsappThreadDetail>? whatsappThread,
    AsyncValue<HostContactMessages> received = const AsyncData(
      HostContactMessages(messages: [], partial: false),
    ),
  }) {
    final source = preview('source-id', 'guest');
    final drafts = HostReplyDrafts();
    addTearDown(drafts.dispose);
    final container = ProviderContainer(
      overrides: [
        uidProvider.overrideWithValue(const AsyncData('host')),
        watchEventsForOrganizerProvider(
          'org',
        ).overrideWithValue(const AsyncData(<Event>[])),
        hostInboxCatchViewModelProvider.overrideWithValue(
          AsyncData(
            ChatsListViewModel(
              newMatches: const [],
              conversations: [if (missing == null) source],
              totalThreadCount: missing == null ? 1 : 0,
            ),
          ),
        ),
        hostWhatsappThreadPagesProvider('org').overrideWithBuild(
          (ref, notifier) => Stream.value(
            LivePages(
              items: [
                if (missing == null) wa('wa-id', 'contact', uid: 'guest'),
              ],
              hasMore: false,
            ),
          ),
        ),
        matchStreamProvider('source-id').overrideWithValue(
          missing != null
              ? AsyncError(missing, StackTrace.empty)
              : AsyncData(
                  validCatch
                      ? source.match
                      : source.match.copyWith(organizerId: 'other'),
                ),
        ),
        conversationRepositoryProvider.overrideWithValue(conversations),
        hostContactMessagesProvider(
          'org',
          contactId: 'contact',
        ).overrideWithValue(received),
        hostWhatsappRepositoryProvider.overrideWithValue(whatsapp),
        watchConversationMessagesProvider('source-id').overrideWithValue(
          AsyncData([
            ChatMessage(
              id: 'same',
              senderId: 'guest',
              text: 'Catch history',
              sentAt: DateTime(2026, 9, 10),
            ),
          ]),
        ),
        if (missing != null)
          hostPersonWhatsappDetailProvider(
            'org',
            'source-id',
          ).overrideWithValue(
            AsyncError(
              FirebaseException(plugin: 'firestore', code: 'permission-denied'),
              StackTrace.empty,
            ),
          ),
        hostPersonWhatsappDetailProvider('org', 'wa-id').overrideWith(
          (ref) =>
              whatsappThread ?? Stream.value(_whatsappThread(uid: detailUid)),
        ),
      ],
    );
    addTearDown(container.dispose);
    return UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: CatchRoot(
          child: HostConversationScreen(
            request: const HostConversationRequest(
              organizerId: 'org',
              selection: 'source-id',
              scope: HostInboxScope.general(),
            ),
            drafts: drafts,
            onBack: onBack ?? () {},
          ),
        ),
      ),
    );
  }

  String? replyVia(WidgetTester tester) => tester
      .widgetList<CatchText>(
        find.byKey(const ValueKey('host-conversation-route')),
      )
      .firstOrNull
      ?.data;
  CatchComposerInput composer(WidgetTester tester) =>
      tester.widget<CatchComposerInput>(find.byType(CatchComposerInput));

  testWidgets('a reply goes where the guest last wrote, and the host is told '
      'where', (tester) async {
    final conversations = _Conversations();
    final whatsapp = _Whatsapp();
    await tester.pumpWidget(screen(conversations, whatsapp));
    await pumpFeatureUi(tester);
    expect(find.byKey(const ValueKey('catch:source-id/same')), findsOneWidget);
    expect(find.byKey(const ValueKey('whatsapp:wa-id/same')), findsOneWidget);
    expect(replyVia(tester), 'WhatsApp');
    expect(find.byType(CatchChip), findsNothing);
    // Only the app takes a photo, and their app thread is open.
    expect(
      find.byKey(const ValueKey('host-conversation-photo')),
      findsOneWidget,
    );
    await tester.enterText(find.byType(EditableText), 'See you there');
    await tester.pump();
    await tester.tap(findByTooltip('Send message'));
    await pumpFeatureUi(tester);
    expect(whatsapp.sent, ['wa-id']);
    expect(conversations.sent, isEmpty);
    expect(composer(tester).controller!.text, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a draft stays when the reply has to go another way', (
    tester,
  ) async {
    final conversations = _Conversations();
    final whatsapp = _Whatsapp();
    final thread = StreamController<HostWhatsappThreadDetail>();
    addTearDown(thread.close);
    await tester.pumpWidget(
      screen(conversations, whatsapp, whatsappThread: thread.stream),
    );
    thread.add(_whatsappThread());
    await pumpFeatureUi(tester);
    expect(replyVia(tester), 'WhatsApp');
    await tester.enterText(find.byType(EditableText), 'See you there');
    thread.add(_whatsappThread(open: false));
    await pumpFeatureUi(tester);
    expect(replyVia(tester), Brand.name);
    expect(composer(tester).controller!.text, 'See you there');
    await tester.tap(findByTooltip('Send message'));
    await tester.pump();
    expect(conversations.sent.single.endpoint, 'source-id');
    expect(conversations.sent.single.body, 'See you there');
    expect(conversations.sent.single.operation, isNotEmpty);
    expect(whatsapp.sent, isEmpty);
    expect(composer(tester).onSend, isNull);
    conversations.completion.complete();
    await pumpFeatureUi(tester);
    expect(composer(tester).controller!.text, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('what they were sent with others sits in the conversation by '
      'time, and does not change who a reply goes to', (tester) async {
    await tester.pumpWidget(
      screen(
        _Conversations(),
        _Whatsapp(),
        received: AsyncData(
          HostContactMessages(
            partial: false,
            messages: [
              HostContactMessage(
                messageId: 'eventUpdate:1',
                kind: HostContactMessageKind.eventUpdate,
                channel: HostContactMessageChannel.app,
                name: 'Supper',
                text: 'Doors open at 7:30.',
                recipientCount: 28,
                delivery: HostContactMessageDelivery.sent,
                sentAt: DateTime(2026, 9, 10, 12),
              ),
            ],
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.text('Supper · Sent to all 28 guests'), findsOneWidget);
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Catch history'), lessThan(top('Doors open at 7:30.')));
    expect(top('Doors open at 7:30.'), lessThan(top('WhatsApp history')));
    expect(replyVia(tester), 'WhatsApp');
    expect(
      find.textContaining('Some conversations are still loading'),
      findsNothing,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a conversation still opens when group messages cannot be '
      'read, and says some are missing', (tester) async {
    await tester.pumpWidget(
      screen(
        _Conversations(),
        _Whatsapp(),
        received: AsyncError(StateError('offline'), StackTrace.empty),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.text('Catch history'), findsOneWidget);
    expect(
      find.textContaining('Some conversations are still loading'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a conversation that could not be read is never called gone', (
    tester,
  ) async {
    await tester.pumpWidget(
      screen(_Conversations(), _Whatsapp(), missing: StateError('offline')),
    );
    await pumpFeatureUi(tester);
    expect(find.text('We couldn’t load this conversation'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('This conversation isn’t here anymore'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a conversation nobody may read any more is gone, with a way '
      'back', (tester) async {
    var back = 0;
    await tester.pumpWidget(
      screen(
        _Conversations(),
        _Whatsapp(),
        missing: FirebaseException(
          plugin: 'firestore',
          code: 'permission-denied',
        ),
        onBack: () => back++,
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.text('This conversation isn’t here anymore'), findsOneWidget);
    await tester.tap(find.text('Back to messages'));
    expect(back, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'revoked membership and a changed identity link cannot leak source history',
    (tester) async {
      await tester.pumpWidget(
        screen(
          _Conversations(),
          _Whatsapp(),
          detailUid: 'another',
          validCatch: false,
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.text('Catch history'), findsNothing);
      expect(find.text('WhatsApp history'), findsNothing);
      expect(replyVia(tester), isNull);
      expect(composer(tester).onSend, isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
