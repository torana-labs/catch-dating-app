import 'dart:async';

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/connections/data/match_repository.dart';
import 'package:catch_dating_app/contexts/connections/domain/match.dart';
import 'package:catch_dating_app/contexts/events/data/event_repository.dart';
import 'package:catch_dating_app/contexts/messaging/data/conversation_repository.dart';
import 'package:catch_dating_app/contexts/messaging/domain/chat_message.dart';
import 'package:catch_dating_app/contexts/profiles/data/public_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/domain/public_profile.dart';
import 'package:catch_dating_app/pages/chat/chat_screen.dart';
import 'package:catch_platform/push/fcm_service.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart' as run_helpers;
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// The shared chat page behind a routed match, independent of either app's
// router.
class _FakeMatchRepository extends Fake implements MatchRepository {
  _FakeMatchRepository({this.match});

  Match? match;

  @override
  Future<void> resetUnread({
    required String matchId,
    required String uid,
  }) async {}

  @override
  Stream<Match?> watchMatch({required String matchId}) => Stream.value(match);

  @override
  Stream<List<Match>> watchMatchesForUser({required String uid}) =>
      Stream.value([]);
}

class _FakeConversationRepository implements ConversationRepository {
  _FakeConversationRepository();

  @override
  Future<ConversationMessagePage> fetchMessagesPage({
    required String conversationId,
    ConversationMessageCursor? cursor,
  }) async => const ConversationMessagePage(messages: []);

  @override
  Future<void> sendTextMessage({
    required String conversationId,
    required String senderId,
    required String text,
    String? messageId,
  }) async {}

  @override
  Stream<List<ChatMessage>> watchMessages({required String conversationId}) =>
      Stream.value([]);

  @override
  Future<String> createMessageId({required String conversationId}) async =>
      'message-1';

  @override
  Future<void> sendImageMessage({
    required String conversationId,
    required String senderId,
    required String messageId,
    required String imageUrl,
  }) async {}

  @override
  Future<void> markRead({
    required String conversationId,
    required String uid,
  }) async {}
}

Match _buildMatch({
  String id = 'match-1',
  String user1Id = 'runner-1',
  String user2Id = 'runner-2',
}) => Match(
  id: id,
  user1Id: user1Id,
  user2Id: user2Id,
  eventIds: const ['event-1'],
  createdAt: DateTime(2026, 4, 23, 9),
);

Future<(ProviderContainer, GoRouter)> _pumpRouterApp(
  WidgetTester tester, {
  required Match? match,
  PublicProfile? routedProfile,
  PublicProfile? streamedProfile,
}) async {
  final container = ProviderContainer(
    overrides: [
      uidProvider.overrideWith((ref) => Stream.value('runner-1')),
      matchRepositoryProvider.overrideWithValue(
        _FakeMatchRepository(match: match),
      ),
      conversationRepositoryProvider.overrideWithValue(
        _FakeConversationRepository(),
      ),
      watchEventProvider('event-1').overrideWith((ref) => Stream.value(null)),
      if (streamedProfile != null)
        watchPublicProfileProvider(
          streamedProfile.uid,
        ).overrideWith((ref) => Stream.value(streamedProfile)),
    ],
  );
  addTearDown(container.dispose);

  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold()),
      GoRoute(
        path: '/chats/:matchId',
        builder: (context, state) => ChatScreen(
          matchId: state.pathParameters['matchId']!,
          otherProfile: state.extra is PublicProfile
              ? state.extra! as PublicProfile
              : null,
        ),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ),
  );
  await _settleRoute(tester);

  if (routedProfile != null) {
    router.go('/chats/match-1', extra: routedProfile);
  } else {
    router.go('/chats/match-1', extra: 'unexpected-extra');
  }
  await _settleRoute(tester);

  return (container, router);
}

Future<void> _settleRoute(WidgetTester tester) async {
  await tester.pump();
  await pumpFeatureUi(tester);
}

void main() {
  testWidgets('chat route hydrates the profile when extra is invalid', (
    tester,
  ) async {
    await _pumpRouterApp(
      tester,
      match: _buildMatch(),
      streamedProfile: run_helpers.buildPublicProfile(
        uid: 'runner-2',
        name: 'Taylor',
      ),
    );

    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.text('Taylor'), findsOneWidget);
  });

  testWidgets('chat route uses a routed PublicProfile extra immediately', (
    tester,
  ) async {
    await _pumpRouterApp(
      tester,
      match: null,
      routedProfile: run_helpers.buildPublicProfile(
        uid: 'runner-2',
        name: 'Jordan',
      ),
    );

    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.text('Jordan'), findsOneWidget);
  });

  testWidgets('FCM navigation helper drives the real chat route', (
    tester,
  ) async {
    final result = await _pumpRouterApp(
      tester,
      match: _buildMatch(),
      streamedProfile: run_helpers.buildPublicProfile(
        uid: 'runner-2',
        name: 'Taylor',
      ),
    );
    final router = result.$2;

    router.go('/');
    await _settleRoute(tester);

    navigateToMessageRoute(router, {'matchId': 'match-1'});
    await _settleRoute(tester);

    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.text('Taylor'), findsOneWidget);
  });
}
