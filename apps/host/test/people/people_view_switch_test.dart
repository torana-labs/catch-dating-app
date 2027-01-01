import 'dart:async';

import 'package:catch_audience/data/crm/host_campaign_repository.dart';
import 'package:catch_audience/data/crm/host_whatsapp_repository.dart';
import 'package:catch_audience/domain/crm/host_send_summary.dart';
import 'package:catch_audience/domain/crm/host_whatsapp_thread.dart';
import 'package:catch_host_app/people/automations_screen.dart';
import 'package:catch_host_app/people/messages_filter_sheet.dart';
import 'package:catch_host_app/people/messages_menu.dart';
import 'package:catch_host_app/people/messages_state.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/people/sends/sends_screen.dart';
import 'package:catch_host_app/routing/host_router.dart' as app_router;
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_platform/firebase/live_pages.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/people/people_captures.dart';
import '../support/people/people_fixtures.dart';

/// The older pages asked for, by where they come from.
final _asked = <String>[];

class _Sends extends HostSendPages {
  @override
  Stream<LivePages<HostSendSummary>> build(String organizerId) =>
      const Stream.empty();

  @override
  void loadMore() => _asked.add('sends');
}

class _Whatsapp extends HostWhatsappThreadPages {
  @override
  Stream<LivePages<HostWhatsappThreadSummary>> build(String organizerId) =>
      const Stream.empty();

  @override
  void loadMore() => _asked.add('whatsapp');
}

/// Switching the People tab's views (People, Messages, Forms) changes the
/// view, never the page: before, Messages lived on another route, so the
/// whole screen slid in and its header and filters reset.
void main() {
  Future<GoRouter> pump(
    WidgetTester tester, {
    List<Override> overrides = const [],
    HostMessagesState? messages,
  }) async {
    tester.view.physicalSize = const Size(390, 1240);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '${Routes.hostAudienceScreen.path}?view=people',
      routes: [
        GoRoute(
          path: Routes.hostAudienceScreen.path,
          name: Routes.hostAudienceScreen.name,
          builder: (context, state) =>
              app_router.hostPeopleScreenForUri(state.uri),
        ),
        // A switch that navigated here would fail the test.
        GoRoute(
          path: Routes.hostInboxScreen.path,
          name: Routes.hostInboxScreen.name,
          builder: (context, state) =>
              state.uri.queryParameters['compose'] == 'choose'
              ? HostSendsScreen(startOnChooser: true, now: peopleNow)
              : const Text('INBOX PAGE'),
        ),
        GoRoute(
          path: Routes.hostAudienceAutomationsScreen.path,
          name: Routes.hostAudienceAutomationsScreen.name,
          builder: (context, state) => HostAutomationsScreen(
            organizerId: state.uri.queryParameters['organizerId']!,
            now: peopleNow,
          ),
        ),
        // The organizer is part of the path, as in the app's own route.
        GoRoute(
          path: Routes.hostOrganizerMessagingScreen.path,
          name: Routes.hostOrganizerMessagingScreen.name,
          builder: (context, state) =>
              Text('WHATSAPP PAGE ${state.pathParameters['organizerId']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...hostPeopleCaptureOverrides(messages: messages),
          ...overrides,
          appClockProvider.overrideWithValue(AppClock.custom(() => peopleNow)),
        ],
        child: MaterialApp.router(
          theme: CatchTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await pumpFeatureUi(tester);
    return router;
  }

  Finder switcherItem(String label) => find.descendant(
    of: find.byKey(const ValueKey<String>('catch_view_screen.switcher')),
    matching: find.text(label),
  );

  testWidgets('a view switch keeps the route, the page and the header', (
    tester,
  ) async {
    final router = await pump(tester);
    final screen = tester.state(find.byType(HostPeopleScreen));
    final pages = router.routerDelegate.currentConfiguration.matches.length;
    expect(find.text('Rhea Kapoor'), findsOneWidget);

    await tester.tap(switcherItem('Messages'));
    // One frame: a page transition would show two People screens now.
    await tester.pump();
    expect(find.byType(HostPeopleScreen), findsOneWidget);
    await pumpFeatureUi(tester);

    final uri = router.routerDelegate.currentConfiguration.uri;
    expect(uri.path, Routes.hostAudienceScreen.path);
    expect(uri.queryParameters['view'], 'messages');
    expect(
      router.routerDelegate.currentConfiguration.matches,
      hasLength(pages),
    );
    expect(find.text('INBOX PAGE'), findsNothing);
    // The same screen, with one header whose title never changed.
    expect(tester.state(find.byType(HostPeopleScreen)), same(screen));
    expect(find.byType(CatchTopBar), findsOneWidget);
    expect(find.text('Zoya Merchant'), findsOneWidget);
    // The header carries the view's own action.
    expect(
      find.byKey(const ValueKey<String>('host-messages-compose')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('host-people-add')), findsNothing);

    await tester.tap(switcherItem('People'));
    await pumpFeatureUi(tester);
    expect(tester.state(find.byType(HostPeopleScreen)), same(screen));
    expect(find.text('Rhea Kapoor'), findsOneWidget);
    // Messages stays alive offstage, so it comes back as it was left.
    expect(find.text('Zoya Merchant', skipOffstage: false), findsOneWidget);
    expect(find.text('Zoya Merchant'), findsNothing);
  });

  testWidgets('the Messages menu opens Automatic messages, with how many are '
      'on, and WhatsApp settings', (tester) async {
    final router = await pump(tester);
    await tester.tap(switcherItem('Messages'));
    await pumpFeatureUi(tester);

    final menu = find.byType(HostMessagesMenu);
    await tester.tap(menu);
    await pumpFeatureUi(tester);
    expect(find.textContaining(RegExp(r'^\d+ on$')), findsOneWidget);
    await tester.tap(find.text('Automatic messages'));
    await pumpFeatureUi(tester);
    expect(find.byType(HostAutomationsScreen), findsOneWidget);

    router.pop();
    await pumpFeatureUi(tester);
    await tester.tap(menu);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('WhatsApp settings'));
    await pumpFeatureUi(tester);
    expect(find.text('WHATSAPP PAGE ${peopleOrganizer.id}'), findsOneWidget);
  });

  testWidgets(
    'the WhatsApp row on Automatic messages opens the same settings',
    (tester) async {
      final router = await pump(tester);
      unawaited(
        router.pushNamed(
          Routes.hostAudienceAutomationsScreen.name,
          queryParameters: {'organizerId': peopleOrganizer.id},
        ),
      );
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Messages on WhatsApp'));
      await pumpFeatureUi(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('WHATSAPP PAGE ${peopleOrganizer.id}'), findsOneWidget);
    },
  );

  testWidgets(
    'New message is a word on a phone, and a glyph that says it where '
    'large text leaves the title no room',
    (tester) async {
      await pump(tester);
      // The test font draws every letter a full em wide, so the word needs
      // more room here than on a phone.
      tester.view.physicalSize = const Size(430, 1240);
      await tester.tap(switcherItem('Messages'));
      await pumpFeatureUi(tester);
      final compose = find.byKey(const ValueKey('host-messages-compose'));
      expect(tester.widget(compose), isA<CatchButton>());
      expect(find.text('New message'), findsOneWidget);

      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      tester.view.physicalSize = const Size(320, 1240);
      await pumpFeatureUi(tester);
      expect(tester.widget<CatchIconAction>(compose).tooltip, 'New message');
      expect(find.text('New message'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('New message asks what to do, and back returns to Messages', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(switcherItem('Messages'));
    await pumpFeatureUi(tester);
    await tester.tap(find.byKey(const ValueKey('host-messages-compose')));
    await pumpFeatureUi(tester);
    expect(find.text('What do you want to do?'), findsOneWidget);
    for (final intent in [
      'conversation',
      'saved-audience',
      'event-announcement',
      'follower-update',
    ]) {
      expect(find.byKey(ValueKey('host-send-intent-$intent')), findsOneWidget);
    }
    // The handoffs still to send by hand came along; the history did not.
    expect(
      find.byKey(const ValueKey('host-manual-send-queue')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('host-send-announcement-broadcast-1')),
      findsNothing,
    );
    await tester.tap(find.bySemanticsLabel('Back'));
    await pumpFeatureUi(tester);
    expect(find.text('Zoya Merchant'), findsOneWidget);
    expect(find.text('INBOX PAGE'), findsNothing);
  });

  testWidgets('the filter sheet narrows the list as a choice is tapped', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(switcherItem('Messages'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Filter'));
    await pumpFeatureUi(tester);
    await tester.tap(find.byKey(const ValueKey('host-messages-filter-unread')));
    await pumpFeatureUi(tester);
    // Still open: the choice applied behind it.
    expect(find.byType(HostMessagesFilterSheet), findsOneWidget);
    await tester.tap(find.text('Done'));
    await pumpFeatureUi(tester);
    expect(find.byType(HostMessagesFilterSheet), findsNothing);
    expect(find.text('Clear'), findsOneWidget);
    await tester.tap(find.text('Clear'));
    await pumpFeatureUi(tester);
    expect(find.text('Clear'), findsNothing);
  });

  testWidgets('loading more asks every source that has more or failed, and no '
      'other', (tester) async {
    _asked.clear();
    await pump(
      tester,
      messages: HostMessagesState(
        status: HostMessagesStatus.ready,
        threads: messagesState().threads,
        moreWhatsapp: HostMessagesMore.failed,
        moreSends: HostMessagesMore.more,
      ),
      overrides: [
        hostSendPagesProvider(peopleOrganizer.id).overrideWith(_Sends.new),
        hostWhatsappThreadPagesProvider(
          peopleOrganizer.id,
        ).overrideWith(_Whatsapp.new),
      ],
    );
    await tester.tap(switcherItem('Messages'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Try again'));
    expect(_asked, ['whatsapp', 'sends']);
  });

  testWidgets('a plain inbox link opens the People route on Messages', (
    tester,
  ) async {
    expect(
      app_router.hostInboxRedirect(
        Uri.parse('${Routes.hostInboxScreen.path}?organizerId=org-1'),
      ),
      '${Routes.hostAudienceScreen.path}?organizerId=org-1&view=messages',
    );
    expect(
      app_router.hostInboxRedirect(
        Uri.parse(
          '${Routes.hostInboxScreen.path}?programId=p-1&segment=prospective',
        ),
      ),
      '${Routes.hostAudienceScreen.path}'
      '?programId=p-1&segment=prospective&view=messages',
    );
    // Conversations, Sends and compose stay on the inbox route.
    for (final query in [
      'threadId=uid:guest',
      'workspace=campaigns',
      'eventId=event-1',
    ]) {
      expect(
        app_router.hostInboxRedirect(
          Uri.parse('${Routes.hostInboxScreen.path}?$query'),
        ),
        isNull,
        reason: query,
      );
    }
  });
}
