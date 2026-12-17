import 'package:catch_consumer_app/chats/chat_inbox_screen.dart';
import 'package:catch_consumer_app/chats/event_chat_directory_controller.dart';
import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/connections/data/match_repository.dart';
import 'package:catch_dating_app/contexts/connections/domain/match.dart';
import 'package:catch_dating_app/contexts/messaging/data/conversation_repository.dart';
import 'package:catch_dating_app/contexts/messaging/domain/chat_message.dart';
import 'package:catch_dating_app/contexts/messaging/domain/event_chat.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizers_repository.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/contexts/profiles/data/public_profile_repository.dart';
import 'package:catch_dating_app/contexts/profiles/domain/public_profile.dart';
import 'package:catch_dating_app/pages/chat/chat_screen.dart';
import 'package:catch_dating_app/pages/inbox/chats_list_celebration_controller.dart';
import 'package:catch_dating_app/pages/inbox/chats_list_screen_state.dart';
import 'package:catch_dating_app/pages/inbox/chats_list_view_model.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_test;
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class _FakeMatchRepository extends Fake implements MatchRepository {
  _FakeMatchRepository({required this.matches, this.match});

  final List<Match> matches;
  final Match? match;

  @override
  Future<void> resetUnread({
    required String matchId,
    required String uid,
  }) async {}

  @override
  Stream<Match?> watchMatch({required String matchId}) => Stream.value(match);

  @override
  Stream<List<Match>> watchMatchesForUser({required String uid}) =>
      Stream.value(matches);
}

class _FakeConversationRepository implements ConversationRepository {
  final List<(String matchId, String uid)> markReadCalls = [];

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
      const Stream.empty();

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
  }) async {
    markReadCalls.add((conversationId, uid));
  }
}

Match _buildMatch({
  String id = 'match-1',
  String user1Id = 'runner-1',
  String user2Id = 'runner-2',
  DateTime? createdAt,
  DateTime? lastMessageAt,
  String? lastMessagePreview,
  String? lastMessageSenderId,
  Map<String, int> unreadCounts = const {},
  MatchConversationType conversationType = MatchConversationType.match,
  String? organizerId,
}) {
  return Match(
    id: id,
    user1Id: user1Id,
    user2Id: user2Id,
    eventIds: const ['event-1'],
    createdAt: createdAt ?? DateTime(2026, 4, 23, 9),
    lastMessageAt: lastMessageAt,
    lastMessagePreview: lastMessagePreview,
    lastMessageSenderId: lastMessageSenderId,
    unreadCounts: unreadCounts,
    conversationType: conversationType,
    organizerId: organizerId,
  );
}

ChatsListViewModel _stateTestViewModel({
  List<ChatThreadPreview> newMatches = const <ChatThreadPreview>[],
  List<ChatThreadPreview> conversations = const <ChatThreadPreview>[],
}) {
  return ChatsListViewModel(
    newMatches: List.unmodifiable(newMatches),
    conversations: List.unmodifiable(conversations),
    totalThreadCount: newMatches.length + conversations.length,
  );
}

ChatThreadPreview _previewForStateTest({
  required Match match,
  int unreadCount = 0,
}) {
  return ChatThreadPreview(
    match: match,
    matchId: match.id,
    otherUid: match.user1Id,
    displayName: 'Asha Guest',
    photoUrl: null,
    previewText: match.lastMessagePreview ?? 'Ask the host',
    timestamp: match.lastMessageAt ?? match.createdAt,
    unreadCount: unreadCount,
    hasConversation: match.lastMessagePreview != null,
    eventIds: match.eventIds,
  );
}

void main() {
  tearDown(AppConfig.resetEntrypointRoleOverrideForTesting);

  group('ChatsListScreenState', () {
    test('chats view model propagates uid auth errors', () {
      final error = StateError('auth failed');
      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWithValue(
            AsyncError<String?>(error, StackTrace.empty),
          ),
        ],
      );
      addTearDown(container.dispose);

      final viewModel = container.read(chatsListViewModelProvider);

      expect(viewModel.hasError, isTrue);
      expect(viewModel.error, same(error));
    });

    test('keeps every thread visible and offers search', () {
      final unread = _previewForStateTest(
        match: _buildMatch(id: 'unread', unreadCounts: const {'runner-1': 3}),
        unreadCount: 3,
      );
      final read = _previewForStateTest(match: _buildMatch(id: 'read'));

      final state = ChatsListScreenState.fromAsync(
        viewModel: CatchAsyncState<ChatsListViewModel>.data(
          _stateTestViewModel(conversations: [unread, read]),
        ),
        uid: const CatchAsyncState<String?>.data('runner-1'),
        query: '',
      );

      expect(state.showSearchAction, isTrue);
      final content = state.displayState as ChatsListContent;
      expect(content.viewModel.visibleThreadCount, 2);
    });

    test('maps search and no-thread empty states', () {
      final searchEmpty = ChatsListScreenState.fromAsync(
        viewModel: const CatchAsyncState<ChatsListViewModel>.data(
          ChatsListViewModel(
            newMatches: <ChatThreadPreview>[],
            conversations: <ChatThreadPreview>[],
            totalThreadCount: 2,
          ),
        ),
        uid: const CatchAsyncState<String?>.data('runner-1'),
        query: 'no matching name',
      );
      expect(
        (searchEmpty.displayState as ChatsListEmpty).kind,
        ChatsListEmptyKind.noSearchResults,
      );
      expect(searchEmpty.showSearchAction, isTrue);

      final noThreads = ChatsListScreenState.fromAsync(
        viewModel: CatchAsyncState<ChatsListViewModel>.data(
          _stateTestViewModel(),
        ),
        uid: const CatchAsyncState<String?>.data('runner-1'),
        query: '',
      );
      expect(
        (noThreads.displayState as ChatsListEmpty).kind,
        ChatsListEmptyKind.noThreads,
      );
      expect(noThreads.showSearchAction, isFalse);
    });

    test('maps async loading and error branches', () {
      final loading = ChatsListScreenState.fromAsync(
        viewModel: const CatchAsyncState<ChatsListViewModel>.loading(),
        uid: const CatchAsyncState<String?>.data('runner-1'),
        query: '',
      );
      expect(loading.displayState, isA<ChatsListLoading>());
      expect(loading.showSearchAction, isFalse);

      final error = StateError('chats failed');
      final failed = ChatsListScreenState.fromAsync(
        viewModel: CatchAsyncState<ChatsListViewModel>.error(error),
        uid: const CatchAsyncState<String?>.data('runner-1'),
        query: '',
      );
      final errorState = failed.displayState as ChatsListError;
      expect(errorState.error, same(error));
      expect(errorState.retryIntent, ChatsListRetryIntent.reloadViewModel);

      final authError = StateError('auth failed');
      final authFailed = ChatsListScreenState.fromAsync(
        viewModel: const CatchAsyncState<ChatsListViewModel>.data(
          ChatsListViewModel(
            newMatches: <ChatThreadPreview>[],
            conversations: <ChatThreadPreview>[],
            totalThreadCount: 0,
          ),
        ),
        uid: CatchAsyncState<String?>.error(authError),
        query: '',
      );
      expect((authFailed.displayState as ChatsListError).error, authError);
    });

    test('Host role view model keeps attendee queries only', () async {
      // Host Messages reads chatsListViewModelProvider; this guards the role
      // filter the retired Host branch of ChatsListScreen used to cover.
      AppConfig.configureEntrypointRole(AppRole.host);
      final hostInquiry = _buildMatch(
        id: 'host-inquiry',
        user1Id: 'guest-1',
        user2Id: 'host-1',
        lastMessageAt: DateTime(2026, 4, 23, 12),
        lastMessagePreview: 'Is there parking near the start?',
        lastMessageSenderId: 'guest-1',
        conversationType: MatchConversationType.organizerHostInquiry,
      );
      final datingMatch = _buildMatch(
        id: 'dating-match',
        user1Id: 'host-1',
        lastMessageAt: DateTime(2026, 4, 23, 11),
        lastMessagePreview: 'Consumer chat should stay out.',
        lastMessageSenderId: 'runner-2',
      );
      final matches = [hostInquiry, datingMatch];
      final container = ProviderContainer(
        overrides: [
          uidProvider.overrideWithValue(const AsyncData<String?>('host-1')),
          watchMatchesForUserProvider(
            'host-1',
          ).overrideWith((ref) => Stream.value(matches)),
          publicProfileRepositoryProvider.overrideWithValue(
            FakePublicProfileRepository()
              ..profiles = [
                buildPublicProfile(uid: 'runner-2', name: 'Taylor'),
              ],
          ),
        ],
      );
      addTearDown(container.dispose);
      final subscription = container.listen(
        chatsListViewModelProvider,
        (_, _) {},
      );
      addTearDown(subscription.close);

      await container.read(watchMatchesForUserProvider('host-1').future);
      final viewModel = container.read(chatsListViewModelProvider).requireValue;

      expect(viewModel.totalThreadCount, 1);
      expect(
        [
          ...viewModel.newMatches,
          ...viewModel.conversations,
        ].map((preview) => preview.matchId),
        ['host-inquiry'],
      );
    });
  });

  group('ChatsListCelebrationController', () {
    test('selects newly arrived consumer matches only', () {
      const controller = ChatsListCelebrationController();
      final existing = _buildMatch(id: 'existing');
      final arrived = _buildMatch(id: 'arrived');

      expect(
        controller.newMatchesToCelebrate(
          previous: AsyncData<List<Match>>([existing]),
          next: AsyncData<List<Match>>([existing, arrived]),
          isHostApp: false,
        ),
        [arrived],
      );
      expect(
        controller.newMatchesToCelebrate(
          previous: AsyncData<List<Match>>([existing]),
          next: AsyncData<List<Match>>([existing, arrived]),
          isHostApp: true,
        ),
        isEmpty,
      );
      expect(
        controller.newMatchesToCelebrate(
          previous: null,
          next: AsyncData<List<Match>>([arrived]),
          isHostApp: false,
        ),
        isEmpty,
      );
      final eventPlan = _buildMatch(
        id: 'event-plan',
        conversationType: MatchConversationType.crossPathsEventPlan,
      );
      expect(
        controller.newMatchesToCelebrate(
          previous: const AsyncData<List<Match>>([]),
          next: AsyncData<List<Match>>([eventPlan]),
          isHostApp: false,
        ),
        isEmpty,
      );
    });
  });

  testWidgets('shows the empty state when there are no matches', (
    tester,
  ) async {
    final matchRepository = _FakeMatchRepository(matches: const []);
    final conversationRepository = _FakeConversationRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          eventChatDirectoryProvider.overrideWith(
            (ref) => Stream.value(const <EventChatAccess>[]),
          ),
          matchRepositoryProvider.overrideWithValue(matchRepository),
          conversationRepositoryProvider.overrideWithValue(
            conversationRepository,
          ),
          watchMatchesForUserProvider(
            'runner-1',
          ).overrideWith((ref) => Stream.value(const [])),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ChatsListScreen(),
        ),
      ),
    );

    await pumpFeatureUi(tester);

    expect(find.byKey(const ValueKey('chats-screen')), findsOneWidget);
    expect(find.text('No messages yet'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(
      find.text(
        'When you and someone you met both pick each other after an event, your conversation opens here with that event as context.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('shows search-specific empty copy when a query has no matches', (
    tester,
  ) async {
    final match = _buildMatch();
    final matchRepository = _FakeMatchRepository(matches: [match]);
    final conversationRepository = _FakeConversationRepository();
    final publicProfileRepository = FakePublicProfileRepository()
      ..profiles = [buildPublicProfile(uid: 'runner-2')];
    final container = ProviderContainer(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('runner-1')),
        eventChatDirectoryProvider.overrideWith(
          (ref) => Stream.value(const <EventChatAccess>[]),
        ),
        matchRepositoryProvider.overrideWithValue(matchRepository),
        conversationRepositoryProvider.overrideWithValue(
          conversationRepository,
        ),
        publicProfileRepositoryProvider.overrideWithValue(
          publicProfileRepository,
        ),
        watchMatchesForUserProvider(
          'runner-1',
        ).overrideWith((ref) => Stream.value([match])),
      ],
    );
    addTearDown(container.dispose);
    container.read(chatSearchQueryProvider.notifier).setQuery('zara');

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ChatsListScreen(),
        ),
      ),
    );

    await pumpFeatureUi(tester);

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('No chats match your search'), findsOneWidget);
    expect(
      find.text('Try another name or clear the search field.'),
      findsOneWidget,
    );
    expect(find.text('No messages yet'), findsNothing);
  });

  testWidgets('collapses duplicate match docs into one chat row per person', (
    tester,
  ) async {
    final olderTaylorMatch = _buildMatch(
      id: 'old-taylor',
      createdAt: DateTime(2026, 4, 21, 9),
      lastMessageAt: DateTime(2026, 4, 21, 10),
      lastMessagePreview: 'Older message',
      lastMessageSenderId: 'runner-2',
      unreadCounts: const {'runner-1': 1},
    );
    final latestTaylorMatch = _buildMatch(
      id: 'latest-taylor',
      createdAt: DateTime(2026, 4, 22, 9),
      lastMessageAt: DateTime(2026, 4, 22, 12),
      lastMessagePreview: 'Latest message',
      lastMessageSenderId: 'runner-2',
      unreadCounts: const {'runner-1': 2},
    );
    final morganMatch = _buildMatch(
      id: 'morgan',
      user2Id: 'runner-3',
      createdAt: DateTime(2026, 4, 23, 9),
    );
    final matches = [olderTaylorMatch, latestTaylorMatch, morganMatch];
    final matchRepository = _FakeMatchRepository(matches: matches);
    final conversationRepository = _FakeConversationRepository();
    final publicProfileRepository = FakePublicProfileRepository()
      ..profiles = [
        buildPublicProfile(uid: 'runner-2', name: 'Taylor'),
        buildPublicProfile(uid: 'runner-3', name: 'Morgan'),
      ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          eventChatDirectoryProvider.overrideWith(
            (ref) => Stream.value(const <EventChatAccess>[]),
          ),
          matchRepositoryProvider.overrideWithValue(matchRepository),
          conversationRepositoryProvider.overrideWithValue(
            conversationRepository,
          ),
          publicProfileRepositoryProvider.overrideWithValue(
            publicProfileRepository,
          ),
          watchMatchesForUserProvider(
            'runner-1',
          ).overrideWith((ref) => Stream.value(matches)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ChatsListScreen(),
        ),
      ),
    );

    await pumpFeatureUi(tester);

    expect(find.text('Taylor'), findsOneWidget);
    expect(find.text('Morgan'), findsOneWidget);
    expect(find.text('CONVERSATIONS'), findsNothing);
    expect(find.text('New matches'), findsNothing);
    expect(find.text('Latest message'), findsOneWidget);
    expect(find.text('Older message'), findsNothing);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2 chats'), findsNothing);
    expect(find.text('3 active'), findsNothing);
    expect(find.text('Messages'), findsNothing);
    expect(publicProfileRepository.fetchPublicProfilesCalls, [
      ['runner-2', 'runner-3'],
    ]);
  });

  testWidgets('batches inbox club and public profile lookups per roster', (
    tester,
  ) async {
    final hostInquiry = _buildMatch(
      id: 'host-inquiry',
      user1Id: 'guest-1',
      user2Id: 'host-1',
      lastMessageAt: DateTime(2026, 4, 23, 12),
      lastMessagePreview: 'Is there parking near the start?',
      lastMessageSenderId: 'guest-1',
      conversationType: MatchConversationType.organizerHostInquiry,
      organizerId: 'club-1',
    );
    final secondHostInquiry = _buildMatch(
      id: 'second-host-inquiry',
      user1Id: 'guest-2',
      user2Id: 'host-1',
      lastMessageAt: DateTime(2026, 4, 23, 11),
      lastMessagePreview: 'Can I bring a friend?',
      lastMessageSenderId: 'guest-2',
      conversationType: MatchConversationType.organizerHostInquiry,
      organizerId: 'club-1',
    );
    final datingMatch = _buildMatch(
      id: 'dating-match',
      user1Id: 'host-1',
      lastMessageAt: DateTime(2026, 4, 23, 10),
      lastMessagePreview: 'Regular match.',
      lastMessageSenderId: 'runner-2',
    );
    final matches = [hostInquiry, secondHostInquiry, datingMatch];
    final matchRepository = _FakeMatchRepository(matches: matches);
    final conversationRepository = _FakeConversationRepository();
    final organizersRepository = organizer_test.FakeOrganizersRepository()
      ..organizersById['club-1'] = organizer_test.buildOrganizer(
        hostName: 'Stride Social',
        hostProfiles: const [
          OrganizerHostProfile(uid: 'guest-1', displayName: 'Asha Guest'),
          OrganizerHostProfile(uid: 'guest-2', displayName: 'Nikhil Guest'),
        ],
      );
    final publicProfileRepository = FakePublicProfileRepository()
      ..profiles = [buildPublicProfile(uid: 'runner-2', name: 'Taylor')];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          matchRepositoryProvider.overrideWithValue(matchRepository),
          conversationRepositoryProvider.overrideWithValue(
            conversationRepository,
          ),
          organizersRepositoryProvider.overrideWithValue(organizersRepository),
          publicProfileRepositoryProvider.overrideWithValue(
            publicProfileRepository,
          ),
          watchMatchesForUserProvider(
            'host-1',
          ).overrideWith((ref) => Stream.value(matches)),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ChatsListScreen(),
        ),
      ),
    );

    await pumpFeatureUi(tester);

    expect(find.text('Asha Guest'), findsOneWidget);
    expect(find.text('Nikhil Guest'), findsOneWidget);
    expect(find.text('Taylor'), findsOneWidget);
    expect(organizersRepository.watchOrganizersByIdsCalls, [
      ['club-1'],
    ]);
    expect(publicProfileRepository.fetchPublicProfilesCalls, [
      ['runner-2'],
    ]);
  });

  testWidgets('does not mark own latest message as unread', (tester) async {
    final selfSentMatch = _buildMatch(
      id: 'self-sent',
      lastMessageAt: DateTime(2026, 4, 23, 12),
      lastMessagePreview: 'Definitely. I liked the last 2 km push.',
      lastMessageSenderId: 'runner-1',
      unreadCounts: const {'runner-1': 3},
    );
    final matchRepository = _FakeMatchRepository(matches: [selfSentMatch]);
    final conversationRepository = _FakeConversationRepository();
    final publicProfileRepository = FakePublicProfileRepository()
      ..profiles = [buildPublicProfile(uid: 'runner-2', name: 'Yash')];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          eventChatDirectoryProvider.overrideWith(
            (ref) => Stream.value(const <EventChatAccess>[]),
          ),
          matchRepositoryProvider.overrideWithValue(matchRepository),
          conversationRepositoryProvider.overrideWithValue(
            conversationRepository,
          ),
          publicProfileRepositoryProvider.overrideWithValue(
            publicProfileRepository,
          ),
          watchMatchesForUserProvider(
            'runner-1',
          ).overrideWith((ref) => Stream.value([selfSentMatch])),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ChatsListScreen(),
        ),
      ),
    );

    await pumpFeatureUi(tester);

    expect(find.text('Yash'), findsOneWidget);
    expect(
      find.text('You: Definitely. I liked the last 2 km push.'),
      findsOneWidget,
    );
    expect(find.text('3'), findsNothing);
  });

  testWidgets('navigates from matches list to chat without route extra', (
    tester,
  ) async {
    final match = _buildMatch();
    final profile = buildPublicProfile(uid: 'runner-2', name: 'Taylor');
    final matchRepository = _FakeMatchRepository(
      matches: [match],
      match: match,
    );
    final conversationRepository = _FakeConversationRepository();
    final publicProfileRepository = FakePublicProfileRepository()
      ..profiles = [profile];
    final router = GoRouter(
      initialLocation: Routes.matchesListScreen.path,
      routes: [
        GoRoute(
          path: Routes.matchesListScreen.path,
          name: Routes.matchesListScreen.name,
          builder: (_, _) => const ChatsListScreen(),
          routes: [
            GoRoute(
              path: ':matchId',
              name: Routes.chatScreen.name,
              builder: (_, state) => ChatScreen(
                matchId: state.pathParameters['matchId']!,
                otherProfile: state.extra is PublicProfile
                    ? state.extra! as PublicProfile
                    : null,
              ),
            ),
          ],
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          eventChatDirectoryProvider.overrideWith(
            (ref) => Stream.value(const <EventChatAccess>[]),
          ),
          matchRepositoryProvider.overrideWithValue(matchRepository),
          conversationRepositoryProvider.overrideWithValue(
            conversationRepository,
          ),
          publicProfileRepositoryProvider.overrideWithValue(
            publicProfileRepository,
          ),
          watchMatchesForUserProvider(
            'runner-1',
          ).overrideWith((ref) => Stream.value([match])),
          matchStreamProvider(
            match.id,
          ).overrideWith((ref) => Stream.value(match)),
          watchPublicProfileProvider(
            'runner-2',
          ).overrideWith((ref) => Stream.value(profile)),
          watchConversationMessagesProvider(
            match.id,
          ).overrideWith((ref) => Stream.value(const [])),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );

    await pumpFeatureUi(tester);

    expect(find.text('Taylor'), findsOneWidget);

    await tester.tap(find.text('Taylor'));
    await pumpFeatureUi(tester);

    expect(find.byType(ChatScreen), findsOneWidget);
    expect(find.text('Say hi to Taylor!'), findsOneWidget);
    expect(conversationRepository.markReadCalls, [('match-1', 'runner-1')]);
  });

  testWidgets('People and Groups switch in place under one header', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final match = _buildMatch();
    final publicProfileRepository = FakePublicProfileRepository()
      ..profiles = [buildPublicProfile(uid: 'runner-2', name: 'Taylor')];
    final router = GoRouter(
      initialLocation: Routes.matchesListScreen.path,
      routes: [
        GoRoute(
          path: Routes.matchesListScreen.path,
          name: Routes.matchesListScreen.name,
          builder: (_, state) => ChatsListScreen(
            view: chatsViewFromName(state.uri.queryParameters['view']),
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          eventChatDirectoryProvider.overrideWith(
            (ref) => Stream.value([_eventGroup()]),
          ),
          matchRepositoryProvider.overrideWithValue(
            _FakeMatchRepository(matches: [match]),
          ),
          conversationRepositoryProvider.overrideWithValue(
            _FakeConversationRepository(),
          ),
          publicProfileRepositoryProvider.overrideWithValue(
            publicProfileRepository,
          ),
          watchMatchesForUserProvider(
            'runner-1',
          ).overrideWith((ref) => Stream.value([match])),
        ],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ),
    );
    await pumpFeatureUi(tester);

    // Chats opens on People; the group is in the other view.
    expect(find.text('People'), findsOneWidget);
    expect(find.text('Groups'), findsOneWidget);
    expect(find.text('Taylor'), findsOneWidget);
    expect(find.text('Sunday river run'), findsNothing);

    await tester.tap(find.text('Groups'));
    await pumpFeatureUi(tester);

    expect(router.state.uri.queryParameters['view'], 'groups');
    expect(find.text('Sunday river run'), findsOneWidget);
    expect(find.text('You joined this conversation'), findsOneWidget);
    expect(find.text('Taylor').hitTestable(), findsNothing);
  });

  testWidgets('each view centres its empty state', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    for (final view in ChatsView.values) {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey<ChatsView>(view),
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value('runner-1')),
            eventChatDirectoryProvider.overrideWith(
              (ref) => Stream.value(const <EventChatAccess>[]),
            ),
            matchRepositoryProvider.overrideWithValue(
              _FakeMatchRepository(matches: const []),
            ),
            conversationRepositoryProvider.overrideWithValue(
              _FakeConversationRepository(),
            ),
            watchMatchesForUserProvider(
              'runner-1',
            ).overrideWith((ref) => Stream.value(const [])),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: ChatsListScreen(view: view),
          ),
        ),
      );
      await pumpFeatureUi(tester);

      final title = find.text(switch (view) {
        ChatsView.people => 'No messages yet',
        ChatsView.groups => 'No event groups yet',
      });
      expect(title, findsOneWidget);
      // Centred across the window and well below the switcher, not pinned
      // under it.
      final centre = tester.getCenter(title);
      expect(centre.dx, moreOrLessEquals(195, epsilon: 1));
      expect(centre.dy, greaterThan(300));
    }
  });

  testWidgets('a wide window opens the chat beside the list', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1280, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final match = _buildMatch();
    final profile = buildPublicProfile(uid: 'runner-2', name: 'Taylor');
    final conversationRepository = _FakeConversationRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('runner-1')),
          eventChatDirectoryProvider.overrideWith(
            (ref) => Stream.value([_eventGroup()]),
          ),
          matchRepositoryProvider.overrideWithValue(
            _FakeMatchRepository(matches: [match], match: match),
          ),
          conversationRepositoryProvider.overrideWithValue(
            conversationRepository,
          ),
          publicProfileRepositoryProvider.overrideWithValue(
            FakePublicProfileRepository()..profiles = [profile],
          ),
          watchMatchesForUserProvider(
            'runner-1',
          ).overrideWith((ref) => Stream.value([match])),
          matchStreamProvider(
            match.id,
          ).overrideWith((ref) => Stream.value(match)),
          watchPublicProfileProvider(
            'runner-2',
          ).overrideWith((ref) => Stream.value(profile)),
          watchConversationMessagesProvider(
            match.id,
          ).overrideWith((ref) => Stream.value(const [])),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ChatsListScreen(),
        ),
      ),
    );
    await pumpFeatureUi(tester);

    expect(find.text('Pick a chat'), findsOneWidget);

    await tester.tap(find.byKey(ValueKey<String>(match.id)));
    await pumpFeatureUi(tester);

    expect(find.text('Pick a chat'), findsNothing);
    expect(tester.widget<ChatScreen>(find.byType(ChatScreen)).embedded, isTrue);
    expect(find.text('Taylor'), findsWidgets);
    expect(conversationRepository.markReadCalls, [('match-1', 'runner-1')]);
  });
}

EventChatAccess _eventGroup() => EventChatAccess(
  eventId: 'event-river-run',
  title: 'Sunday river run',
  organizerId: 'club-1',
  roomStatus: 'open',
  roomRevision: 1,
  membershipStatus: 'joined',
  membershipRevision: 1,
  canManage: false,
  canJoin: true,
  canReadMessages: true,
  profileClaimRequired: false,
  termsVersion: 'event-chat-v1',
  eventStartAtMillis: DateTime(2026, 12, 13, 7).millisecondsSinceEpoch,
);
