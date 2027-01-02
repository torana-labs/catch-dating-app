import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_messaging/domain/event_chat.dart';
import 'package:catch_pages/chat/event_chat_controller.dart';
import 'package:catch_pages/chat/event_chat_screen.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/form_profile_repository.dart';
import 'package:catch_profiles/domain/form_profile.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'event_chat_participants_widget_test.dart' show RoomFixtureController;
import 'event_profile_controller_test.dart' show CardsRepository, summary;

/// A chat the guest may not join until their profile is finished.
class _ClosedToMe extends RoomFixtureController {
  @override
  Future<EventChatState> build(String eventId) async {
    final base = await super.build(eventId);
    return EventChatState(
      uid: base.uid,
      access: EventChatAccess(
        eventId: eventId,
        title: 'Harbor quiz',
        organizerId: 'harbor',
        roomStatus: 'open',
        roomRevision: 1,
        membershipStatus: 'none',
        membershipRevision: 0,
        canManage: false,
        canJoin: false,
        canReadMessages: false,
        canPostMessages: false,
        profileClaimRequired: true,
        termsVersion: 'event-chat-v1',
      ),
      messages: const [],
      typing: const [],
      nextBeforeSequence: null,
      receivedAt: base.receivedAt,
      serverTimeMillis: 0,
    );
  }
}

void main() {
  final chat = Routes.eventChatScreen.path.replaceFirst(':eventId', 'event');

  Future<String> finish(
    WidgetTester tester,
    Future<FormProfilePage> Function(String?) forms,
  ) async {
    String? opened;
    final router = GoRouter(
      initialLocation: chat,
      routes: [
        GoRoute(
          path: Routes.eventChatScreen.path,
          builder: (_, _) => const EventChatScreen(eventId: 'event'),
        ),
        for (final route in [
          Routes.formProfilesScreen,
          Routes.onboardingScreen,
        ])
          GoRoute(
            path: route.path,
            builder: (_, state) {
              opened = state.uri.path;
              return const SizedBox();
            },
          ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((_) => Stream.value('maya')),
          eventChatControllerProvider('event').overrideWith(_ClosedToMe.new),
          formProfileRepositoryProvider.overrideWithValue(
            CardsRepository()..page = forms,
          ),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Finish your profile'));
    await pumpFeatureUi(tester);
    return opened!;
  }

  testWidgets('a guest who came through a form checks it', (tester) async {
    expect(
      await finish(
        tester,
        (_) async =>
            FormProfilePage(items: [summary('harbor')], nextCursor: null),
      ),
      Routes.formProfilesScreen.path,
    );
  });

  testWidgets('a guest without a form sets their profile up', (tester) async {
    expect(
      await finish(
        tester,
        (_) async => FormProfilePage(items: const [], nextCursor: null),
      ),
      Routes.onboardingScreen.path,
    );
  });

  testWidgets('so does one whose forms can’t be read', (tester) async {
    expect(
      await finish(tester, (_) async => throw StateError('offline')),
      Routes.onboardingScreen.path,
    );
  });
}
