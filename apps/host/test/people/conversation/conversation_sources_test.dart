import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/people/conversation/conversation_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_drafts.dart';
import 'package:catch_host_app/people/conversation/conversation_history_controller.dart';
import 'package:catch_host_app/people/conversation/conversation_people.dart';
import 'package:catch_host_app/people/conversation/conversation_screen.dart';
import 'package:catch_host_app/people/conversation/conversation_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_pages/chat/chat_controller.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/people/conversation/conversation_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The conversations whose older messages were asked for.
final _asked = <String>[];

class _History extends HostConversationHistory {
  @override
  HostConversationHistoryState build(String conversationId) =>
      const HostConversationHistoryState();

  @override
  Future<void> loadMore() async => _asked.add(conversationId);
}

/// Sends that finish when the test says so.
class _Chat extends ChatController {
  static late Completer<void> photo;
  static late Completer<void> text;

  @override
  Future<void> sendImage({required String matchId, required String senderId}) =>
      photo.future;

  @override
  Future<void> sendMessage({
    required String matchId,
    required String senderId,
    required String text,
    String? messageId,
  }) => _Chat.text.future;
}

const _request = HostConversationRequest(
  organizerId: 'org',
  selection: 'uid:guest',
);

HostConversationState _state({List<HostConversationOlder> older = const []}) =>
    HostConversationState(
      status: HostConversationStatus.ready,
      person: HostInboxPerson(
        organizerId: 'org',
        personId: 'uid:guest',
        scope: const HostInboxScope.general(),
        booked: null,
        catchThreads: [preview('a', 'guest'), preview('b', 'guest')],
        whatsappThreads: const [],
      ),
      scope: const HostInboxScope.general(),
      routes: const [
        HostConversationRoute(
          key: 'catch:a',
          channel: HostConversationChannel.catchApp,
          sourceId: 'a',
          available: true,
        ),
      ],
      older: older,
    );

Future<void> _pump(WidgetTester tester, HostConversationState state) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        uidProvider.overrideWithValue(const AsyncData('host')),
        hostConversationControllerProvider(_request).overrideWithValue(state),
        for (final id in ['a', 'b', 'c'])
          hostConversationHistoryProvider(id).overrideWith(_History.new),
        chatControllerProvider.overrideWith(_Chat.new),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: catchNoticeOverlayBuilder,
        home: CatchRoot(
          child: HostConversationScreen(
            request: _request,
            drafts: HostReplyDrafts(),
            onBack: () {},
          ),
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('one row reads older messages from every conversation that is '
      'not already reading', (tester) async {
    _asked.clear();
    await _pump(
      tester,
      _state(
        older: const [
          HostConversationOlder(conversationId: 'a'),
          HostConversationOlder(conversationId: 'b', failed: true),
        ],
      ),
    );
    expect(find.text('We couldn’t load older messages.'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    expect(_asked, ['a', 'b']);
  });

  testWidgets('a photo and a text go out together, and when both fail alike it '
      'is said once', (tester) async {
    _Chat.photo = Completer();
    _Chat.text = Completer();
    await _pump(tester, _state());
    await tester.tap(find.byKey(const ValueKey('host-conversation-photo')));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));
    await tester.enterText(find.byType(EditableText), 'See you there');
    await tester.pump();
    await tester.tap(findByTooltip('Send message'));
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 100));

    _Chat.photo.completeError(StateError('offline'));
    _Chat.text.completeError(StateError('offline'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 1));
    expect(find.byType(CatchLocalizedErrorBanner), findsOneWidget);
    expect(find.text('See you there'), findsOneWidget);
  });
}
