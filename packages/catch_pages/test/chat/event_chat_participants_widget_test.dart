import 'dart:io';
import 'dart:ui' as ui;

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_messaging/domain/event_chat_participant.dart';
import 'package:catch_pages/chat/event_chat_controller.dart';
import 'package:catch_pages/chat/event_chat_participants_controller.dart';
import 'package:catch_pages/chat/event_chat_participants_screen.dart';
import 'package:catch_pages/chat/event_chat_screen.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

EventChatParticipantsState fixture({bool empty = false, bool more = false}) =>
    EventChatParticipantsState(
      uid: 'maya',
      page: EventChatParticipantPage(
        items: empty
            ? []
            : const [
                EventChatParticipant(
                  uid: 'maya',
                  displayName: 'Maya Demo',
                  isHost: true,
                ),
                EventChatParticipant(
                  uid: 'sara',
                  displayName: 'Sara RSVP Demo',
                  isHost: false,
                ),
                EventChatParticipant(
                  uid: 'arjun',
                  displayName: 'Arjun Demo',
                  isHost: false,
                ),
              ],
        nextCursor: more
            ? {'after': 'cursor', 'eventId': 'event', 'accountUid': 'maya'}
            : null,
      ),
    );

class FixtureController extends EventChatParticipantsController {
  @override
  Future<EventChatParticipantsState> build(String eventId) async => fixture();
  @override
  void setForeground(bool value) {}
}

/// A room its host manages, with one guest in it.
class _ManagedController extends FixtureController {
  static final managed = <String>[];

  @override
  Future<EventChatParticipantsState> build(String eventId) async =>
      EventChatParticipantsState(
        uid: (await ref.watch(uidProvider.future))!,
        access: (await RoomFixtureController().build(eventId)).access,
        page: fixture().page,
      );

  @override
  Future<bool> manageMember(EventChatParticipant person, String action) async {
    managed.add('${person.uid}/$action');
    return true;
  }
}

class RoomFixtureController extends EventChatController {
  @override
  Future<EventChatState> build(String eventId) async => EventChatState(
    uid: 'maya',
    access: EventChatAccess(
      eventId: eventId,
      title: 'RSVP coffee afternoon',
      organizerId: 'rsvp',
      roomStatus: 'open',
      roomRevision: 1,
      membershipStatus: 'joined',
      membershipRevision: 1,
      canManage: true,
      canJoin: true,
      canReadMessages: true,
      profileClaimRequired: false,
      termsVersion: 'event-chat-v1',
    ),
    messages: const [],
    typing: const [],
    nextBeforeSequence: null,
    receivedAt: DateTime(2026),
    serverTimeMillis: 0,
  );
  @override
  void setForeground(bool value) {}
  @override
  void draftChanged(bool hasText) {}
}

class ScheduleFixtureController extends RoomFixtureController {
  static final _actions = <EventChatAction>[];
  static final _foregroundStates = <bool>[];

  @override
  void setForeground(bool value) => _foregroundStates.add(value);

  @override
  Future<bool> updateAccess(
    EventChatAction action, {
    required String reviewedUid,
    DateTime? opensAt,
    DateTime? closesAt,
  }) async {
    if (action == EventChatAction.archive) {
      _actions.add(action);
      return true;
    }
    if (action == EventChatAction.schedule &&
        opensAt != null &&
        closesAt != null &&
        closesAt.isAfter(opensAt)) {
      _actions.add(action);
      return true;
    }
    return false;
  }
}

void main() {
  setUpAll(loadCatchTestFonts);
  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'participant route is readable and opens protected profiles $dark $scale',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(390, 844);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final opened = <String>[];
          final router = GoRouter(
            initialLocation: '/people',
            routes: [
              GoRoute(
                path: '/people',
                builder: (_, _) =>
                    const EventChatParticipantsScreen(eventId: 'event'),
              ),
              GoRoute(
                path: Routes.eventParticipantProfileScreen.path,
                name: Routes.eventParticipantProfileScreen.name,
                builder: (_, state) {
                  opened.add(
                    '${state.pathParameters['eventId']}/${state.pathParameters['participantUid']}',
                  );
                  return const Scaffold(body: Text('Protected profile'));
                },
              ),
            ],
          );
          addTearDown(router.dispose);
          const capture = ValueKey('capture');
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                eventChatParticipantsControllerProvider(
                  'event',
                ).overrideWith(FixtureController.new),
              ],
              child: RepaintBoundary(
                key: capture,
                child: MaterialApp.router(
                  routerConfig: router,
                  debugShowCheckedModeBanner: false,
                  theme: dark ? AppTheme.dark : AppTheme.light,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                ),
              ),
            ),
          );
          await pumpFeatureUi(tester);
          expect(find.text('People here'), findsOneWidget);
          expect(find.text('You · Host'), findsOneWidget);
          expect(tester.takeException(), isNull);
          for (final paragraph in tester.renderObjectList<RenderParagraph>(
            find.byType(RichText),
          )) {
            expect(
              paragraph.didExceedMaxLines,
              false,
              reason: paragraph.text.toPlainText(),
            );
          }
          final directory =
              Platform.environment['CATCH_EVENT_PARTICIPANTS_CAPTURE_DIR'];
          if (directory != null) {
            await tester.runAsync(() async {
              final image = await tester
                  .renderObject<RenderRepaintBoundary>(find.byKey(capture))
                  .toImage();
              try {
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                await Directory(directory).create(recursive: true);
                await File(
                  '$directory/participants-${dark ? 'dark' : 'light'}-$scale.png',
                ).writeAsBytes(bytes!.buffer.asUint8List());
              } finally {
                image.dispose();
              }
            });
          }
          final sara = find.byKey(const ValueKey('event-participant-sara'));
          await tester.ensureVisible(sara);
          await pumpFeatureUi(tester);
          expect(tester.getSize(sara).height, greaterThanOrEqualTo(44));
          await tester.tap(sara);
          await pumpFeatureUi(tester);
          expect(opened, contains('event/sara'));
        },
      );
    }
  }
  testWidgets('room toolbar opens participants without requiring a message', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/room',
      routes: [
        GoRoute(
          path: '/room',
          builder: (_, _) => const EventChatScreen(eventId: 'event'),
        ),
        GoRoute(
          path: Routes.eventChatParticipantsScreen.path,
          name: Routes.eventChatParticipantsScreen.name,
          builder: (_, _) =>
              const EventChatParticipantsScreen(eventId: 'event'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((_) => Stream.value('maya')),
          eventChatControllerProvider(
            'event',
          ).overrideWith(RoomFixtureController.new),
          eventChatParticipantsControllerProvider(
            'event',
          ).overrideWith(FixtureController.new),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(findByTooltip('People here'));
    await pumpFeatureUi(tester);
    expect(find.text('Sara RSVP Demo'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('times that cannot be used say so and stay over the composer', (
    tester,
  ) async {
    ScheduleFixtureController._actions.clear();
    final router = GoRouter(
      initialLocation: '/room',
      routes: [
        GoRoute(
          path: '/room',
          builder: (_, _) => EventChatScreen(
            eventId: 'event',
            pickSchedule: (_) async =>
                (opensAt: DateTime(2020), closesAt: DateTime(2020)),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((_) => Stream.value('maya')),
          eventChatControllerProvider(
            'event',
          ).overrideWith(ScheduleFixtureController.new),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(findByTooltip('Chat actions'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Set opening hours'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 30));
    expect(ScheduleFixtureController._actions, isEmpty);
    expect(
      tester.getBottomLeft(find.byType(CatchNotice)).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.byType(CatchTextInput)).dy),
    );

    // The next thing done takes it down.
    await tester.tap(findByTooltip('Chat actions'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Mute this chat'));
    await pumpFeatureUi(tester);
    expect(find.byType(CatchNotice), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('schedule picker keeps room authority through modal and saves', (
    tester,
  ) async {
    ScheduleFixtureController._actions.clear();
    ScheduleFixtureController._foregroundStates.clear();
    final router = GoRouter(
      initialLocation: '/room',
      routes: [
        GoRoute(
          path: '/room',
          builder: (_, _) => EventChatScreen(
            eventId: 'event',
            pickSchedule: (context) async {
              await showDialog<void>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Fixture schedule picker'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      child: const Text('Use schedule'),
                    ),
                  ],
                ),
              );
              final opensAt = DateTime.now().add(const Duration(days: 1));
              return (
                opensAt: opensAt,
                closesAt: opensAt.add(const Duration(hours: 2)),
              );
            },
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((_) => Stream.value('maya')),
          eventChatControllerProvider(
            'event',
          ).overrideWith(ScheduleFixtureController.new),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(findByTooltip('Chat actions'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Set opening hours'));
    await pumpFeatureUi(tester);
    expect(find.text('Fixture schedule picker'), findsOneWidget);
    expect(ScheduleFixtureController._foregroundStates, isNot(contains(false)));
    await tester.tap(find.text('Use schedule'));
    await pumpFeatureUi(tester);
    expect(ScheduleFixtureController._actions, [EventChatAction.schedule]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('archive needs explicit confirmation and preserves authority', (
    tester,
  ) async {
    ScheduleFixtureController._actions.clear();
    ScheduleFixtureController._foregroundStates.clear();
    final router = GoRouter(
      initialLocation: '/room',
      routes: [
        GoRoute(
          path: '/room',
          builder: (_, _) => const EventChatScreen(eventId: 'event'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((_) => Stream.value('maya')),
          eventChatControllerProvider(
            'event',
          ).overrideWith(ScheduleFixtureController.new),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(findByTooltip('Chat actions'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Close chat for good'));
    await pumpFeatureUi(tester);
    expect(ScheduleFixtureController._actions, isEmpty);
    expect(find.textContaining('can’t open it again'), findsOneWidget);
    expect(ScheduleFixtureController._foregroundStates, isNot(contains(false)));
    await tester.tap(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.widgetWithText(CatchButton, 'Close chat for good'),
      ),
    );
    await pumpFeatureUi(tester);
    expect(ScheduleFixtureController._actions, [EventChatAction.archive]);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('manager sees removed member action without profile navigation', (
    tester,
  ) async {
    final managed = <String>[];
    final opened = <String>[];
    final state = EventChatParticipantsState(
      uid: 'maya',
      access: const EventChatAccess(
        eventId: 'event',
        title: 'RSVP coffee afternoon',
        organizerId: 'rsvp',
        roomStatus: 'open',
        roomRevision: 1,
        membershipStatus: 'joined',
        membershipRevision: 1,
        canManage: true,
        canJoin: true,
        canReadMessages: true,
        profileClaimRequired: false,
        termsVersion: 'event-chat-v1',
      ),
      page: EventChatParticipantPage(
        items: const [
          EventChatParticipant(
            uid: 'sara',
            displayName: 'Sara RSVP Demo',
            isHost: false,
            membershipStatus: 'removed',
            membershipRevision: 2,
          ),
        ],
        nextCursor: null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: EventChatParticipantsRowList(
            state: state,
            onOpen: opened.add,
            onLoadMore: () {},
            onManage: (person) => managed.add(person.uid),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(find.textContaining('Removed from chat'), findsOneWidget);
    await tester.tap(find.text('Sara RSVP Demo'));
    expect(opened, isEmpty);
    expect(managed, ['sara']);
    expect(tester.takeException(), isNull);
  });
  testWidgets('a host removes someone from the sheet their row opens', (
    tester,
  ) async {
    _ManagedController.managed.clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((_) => Stream.value('maya')),
          eventChatParticipantsControllerProvider(
            'event',
          ).overrideWith(_ManagedController.new),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const EventChatParticipantsScreen(eventId: 'event'),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Sara RSVP Demo'));
    await pumpFeatureUi(tester);
    expect(find.text('View event profile'), findsOneWidget);
    expect(find.text('Ban from chat'), findsOneWidget);
    expect(find.text('Let them rejoin'), findsNothing);

    await tester.tap(find.text('Remove from chat'));
    await pumpFeatureUi(tester);
    expect(_ManagedController.managed, isEmpty);
    await tester.tap(find.widgetWithText(CatchButton, 'Remove from chat'));
    await pumpFeatureUi(tester);
    expect(_ManagedController.managed, ['sara/remove']);
  });
  testWidgets('the sheet about someone closes when the app is left', (
    tester,
  ) async {
    _ManagedController.managed.clear();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((_) => Stream.value('maya')),
          eventChatParticipantsControllerProvider(
            'event',
          ).overrideWith(_ManagedController.new),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const EventChatParticipantsScreen(eventId: 'event'),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Sara RSVP Demo'));
    await pumpFeatureUi(tester);
    expect(find.byType(EventChatMemberSheet), findsOneWidget);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.pump();
    expect(find.text('Sara RSVP Demo'), findsNothing);
    await pumpFeatureUi(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpFeatureUi(tester);
    expect(find.byType(EventChatMemberSheet), findsNothing);
    expect(find.text('Sara RSVP Demo'), findsOneWidget);
    expect(_ManagedController.managed, isEmpty);
  });
  testWidgets(
    'empty filtered page preserves continuation instead of declaring the room empty',
    (tester) async {
      var continued = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CatchRoot(
            child: CatchScreen(
              topBar: const CatchTopBar(
                variant: CatchTopBarVariant.tool,
                title: 'People here',
              ),
              body: CatchPageBody.screen(
                lane: CatchPageBodySize.reading,
                child: EventChatParticipantsRowList(
                  state: fixture(empty: true, more: true),
                  onOpen: (_) {},
                  onLoadMore: () => continued++,
                ),
              ),
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      expect(find.textContaining('Keep going to see the rest'), findsOneWidget);
      expect(find.text('Nobody to show here yet.'), findsNothing);
      await tester.tap(find.text('Show more people'));
      expect(continued, 1);
    },
  );
}
