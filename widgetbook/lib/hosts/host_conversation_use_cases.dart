import 'package:catch_audience/domain/crm/host_contact_message.dart';
import 'package:catch_connections/domain/match.dart';
import 'package:catch_host_app/people/conversation/conversation_body.dart';
import 'package:catch_host_app/people/conversation/conversation_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_drafts.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/conversation/conversation_screen.dart';
import 'package:catch_host_app/people/conversation/conversation_state.dart';
import 'package:catch_pages/inbox/chats_list_view_model.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../preview_layout_contracts.dart';

const _path = '[P1 product surfaces]/Host/People/Conversation';
const _organizerId = 'preview-organizer';

final _sent = DateTime(2026, 10, 27, 18, 40);

final _person = HostInboxPerson(
  organizerId: _organizerId,
  personId: 'uid:guest',
  scope: const HostInboxScope.event('tonight'),
  booked: true,
  catchThreads: [
    ChatThreadPreview(
      match: Match(
        id: 'catch-1',
        user1Id: 'host',
        user2Id: 'guest',
        organizerId: _organizerId,
        conversationType: MatchConversationType.organizerHostInquiry,
        createdAt: DateTime(2026, 10, 20),
        eventIds: const ['tonight'],
      ),
      matchId: 'catch-1',
      otherUid: 'guest',
      displayName: 'Zoya Merchant',
      photoUrl: null,
      previewText: 'Can I bring my sister?',
      timestamp: _sent,
      unreadCount: 1,
      hasConversation: true,
      eventIds: const ['tonight'],
    ),
  ],
  whatsappThreads: const [],
);

final _ready = _conversation();

/// Neither thread can take a reply.
final _closed = _conversation(appOpen: false);

HostConversationState _conversation({bool appOpen = true}) =>
    HostConversationState(
      status: HostConversationStatus.ready,
      person: _person,
      scope: const HostInboxScope.event('tonight'),
      eventTitle: 'Tuesday Trivia Night',
      routes: [
        HostConversationRoute(
          key: 'catch:catch-1',
          channel: HostConversationChannel.catchApp,
          sourceId: 'catch-1',
          available: appOpen,
        ),
        const HostConversationRoute(
          key: 'whatsapp:wa-1',
          channel: HostConversationChannel.whatsapp,
          sourceId: 'wa-1',
          available: false,
        ),
      ],
      partial: true,
      older: const [HostConversationOlder(conversationId: 'catch-1')],
      messages: [
        HostConversationMessage(
          id: 'catch:catch-1/1',
          text: 'Hi! Is there parking near the venue?',
          mine: false,
          channel: HostConversationChannel.catchApp,
          sentAt: _sent,
        ),
        HostConversationMessage(
          id: 'whatsapp:wa-1/1',
          text: 'Yes, the lot behind the building is free after 7.',
          mine: true,
          channel: HostConversationChannel.whatsapp,
          sentAt: _sent.add(const Duration(minutes: 3)),
        ),
        HostConversationMessage(
          id: 'catch:catch-1/2',
          text: 'Can I bring my sister? She is visiting till Sunday.',
          mine: false,
          channel: HostConversationChannel.catchApp,
          sentAt: _sent.add(const Duration(minutes: 9)),
        ),
        HostConversationMessage.received(
          HostContactMessage(
            messageId: 'eventUpdate:1',
            kind: HostContactMessageKind.eventUpdate,
            channel: HostContactMessageChannel.app,
            name: 'Tuesday Trivia Night',
            text: 'Doors open at 7:30.',
            recipientCount: 28,
            delivery: HostContactMessageDelivery.sent,
            sentAt: _sent.add(const Duration(minutes: 20)),
          ),
        ),
        HostConversationMessage.received(
          HostContactMessage(
            messageId: 'automatic:1',
            kind: HostContactMessageKind.automatic,
            channel: HostContactMessageChannel.whatsapp,
            name: 'Day before',
            text: null,
            recipientCount: null,
            delivery: HostContactMessageDelivery.failed,
            sentAt: _sent.add(const Duration(minutes: 32)),
          ),
        ),
      ],
    );

Widget _phone(Widget child) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  height: WidgetbookPreviewLayout.hostEditorViewportHeight,
  child: CatchRoot(child: child),
);

Widget _body(
  HostConversationState state, {
  HostConversationPresentation presentation =
      HostConversationPresentation.screen,
}) => _phone(
  CatchScreen.fixed(
    body: HostConversationBody(
      state: state,
      composer: TextEditingController(),
      scroll: CatchMessageListController(),
      presentation: presentation,
      replyRoute: state.replyRoute,
      onBack: () {},
      onSend: (_) {},
      onSendPhoto: () {},
      onLoadOlder: (_) {},
      onRetry: () {},
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Catch and WhatsApp in one history',
  type: HostConversationBody,
  path: _path,
)
Widget conversationReady(BuildContext context) => _body(_ready);

@widgetbook.UseCase(
  name: 'Beside Messages, route closed',
  type: HostConversationBody,
  path: _path,
)
Widget conversationPane(BuildContext context) =>
    _body(_closed, presentation: HostConversationPresentation.pane);

@widgetbook.UseCase(
  name: 'Programme conversations unavailable',
  type: HostConversationBody,
  path: _path,
)
Widget conversationProgram(BuildContext context) => _body(
  const HostConversationState(
    status: HostConversationStatus.program,
    scope: HostInboxScope.program('programme'),
    programTitle: 'Aditi and Kabir',
  ),
  presentation: HostConversationPresentation.pane,
);

@widgetbook.UseCase(
  name: 'No longer available',
  type: HostConversationBody,
  path: _path,
)
Widget conversationUnavailable(BuildContext context) => _body(
  const HostConversationState(status: HostConversationStatus.unavailable),
);

@widgetbook.UseCase(
  name: 'Transcript, routes and composer',
  type: HostConversationThreadSection,
  path: _path,
)
Widget conversationThread(BuildContext context) => _phone(
  CatchScreen.fixed(
    body: HostConversationThreadSection(
      state: _ready,
      composer: TextEditingController(),
      scroll: CatchMessageListController(),
      replyRoute: _ready.replyRoute,
      sending: HostConversationSending.idle,
      onSend: (_) {},
      onSendPhoto: () {},
      onLoadOlder: (_) {},
      onRetry: () {},
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Guest and host, sending',
  type: HostConversationMessageBubble,
  path: _path,
)
Widget conversationBubbles(BuildContext context) => SizedBox(
  width: WidgetbookPreviewLayout.phoneChromeWidth,
  child: CatchRoot(
    child: CatchStack(
      children: [
        HostConversationMessageBubble(
          message: _ready.messages.first,
          name: 'Zoya Merchant',
        ),
        const HostConversationMessageBubble(
          message: HostConversationMessage(
            id: 'pending',
            text: 'See you at 7:30.',
            mine: true,
            channel: HostConversationChannel.catchApp,
          ),
          name: 'Zoya Merchant',
        ),
      ],
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Programme scope',
  type: HostConversationScreen,
  path: _path,
)
Widget conversationScreen(BuildContext context) {
  const request = HostConversationRequest(
    organizerId: _organizerId,
    selection: 'uid:guest',
    scope: HostInboxScope.program('programme'),
  );
  return ProviderScope(
    overrides: [
      hostConversationControllerProvider(request).overrideWithValue(
        const HostConversationState(
          status: HostConversationStatus.program,
          scope: HostInboxScope.program('programme'),
          programTitle: 'Aditi and Kabir',
        ),
      ),
    ],
    child: _phone(
      HostConversationScreen(
        request: request,
        drafts: HostReplyDrafts(),
        onBack: () {},
      ),
    ),
  );
}

@widgetbook.UseCase(
  name: 'An update to everyone at the event',
  type: HostReceivedMessageBubble,
  path: _path,
)
Widget receivedMessage(BuildContext context) => HostReceivedMessageBubble(
  message: HostContactMessage(
    messageId: 'eventUpdate:1',
    kind: HostContactMessageKind.eventUpdate,
    channel: HostContactMessageChannel.app,
    name: 'Tuesday Trivia Night',
    text: 'Doors open at 7:30.',
    recipientCount: 28,
    delivery: HostContactMessageDelivery.sent,
    sentAt: _sent,
  ),
);
