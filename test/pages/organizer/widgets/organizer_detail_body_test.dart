import 'package:catch_events/domain/event.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/organizer/organizer_action_keys.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/widgets/organizer_about_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_detail_body.dart';
import 'package:catch_pages/organizer/widgets/organizer_events_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_identity_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_rail_section.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _now = DateTime(2026, 6, 22, 9);

Organizer _organizer() => buildOrganizer(
  instagramHandle: '@stridesocial',
  email: 'hello@example.com',
  memberCount: 48,
  rating: 4.6,
  // Eighteen of these are not from guests who attended, so they do not count.
  reviewCount: 30,
  verifiedReviewCount: 12,
);

List<Event> _events() => [
  buildEvent(startTime: _now.add(const Duration(days: 3))),
  buildEvent(id: 'event-2', startTime: _now.add(const Duration(days: 10))),
];

OrganizerDetailBodyState _state({
  Organizer? organizer,
  List<Event>? events,
  bool isAuthenticated = true,
  bool isMember = false,
}) {
  final shown = organizer ?? _organizer();
  final state = OrganizerDetailBodyState.fromPage(
    page: buildOrganizerPage(shown, events: events ?? _events()),
    organizer: shown,
    uid: isAuthenticated ? 'runner-1' : null,
    isMember: isMember,
    isAuthenticated: isAuthenticated,
    now: _now,
  );
  // Memberships read providers; these tests cover the page model only.
  return OrganizerDetailBodyState(
    page: state.page,
    hosts: state.hosts,
    upcomingEvents: state.upcomingEvents,
    isHost: true,
    isAuthenticated: state.isAuthenticated,
    isMessageHostPending: state.isMessageHostPending,
    contactActions: state.contactActions,
    messageableHostUids: state.messageableHostUids,
    eventRouteTarget: state.eventRouteTarget,
    followState: state.followState,
  );
}

Future<void> _pump(
  WidgetTester tester,
  OrganizerDetailBodyState state, {
  Size size = const Size(390, 844),
  CatchWindowSize sizeClass = CatchWindowSize.compact,
  OrganizerFollowHandlers handlers = const OrganizerFollowHandlers(),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: CatchRoot(
        size: sizeClass,
        child: CatchScreen(
          body: OrganizerDetailBody(
            state: state,
            now: _now,
            followHandlers: handlers,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

double _top(WidgetTester tester, Type type) =>
    tester.getTopLeft(find.byType(type)).dy;

void main() {
  testWidgets('a phone stacks the sections in the website order', (
    tester,
  ) async {
    await _pump(tester, _state());

    final order = [
      OrganizerPageCover,
      OrganizerIdentitySection,
      OrganizerFollowSection,
      OrganizerNextUpSection,
      OrganizerSocialsSection,
      OrganizerEventsSection,
    ];
    for (final type in order) {
      expect(find.byType(type), findsOneWidget, reason: '$type');
    }
    for (var i = 1; i < order.length; i++) {
      expect(
        _top(tester, order[i]),
        greaterThan(_top(tester, order[i - 1])),
        reason: '${order[i]} after ${order[i - 1]}',
      );
    }

    await tester.scrollUntilVisible(
      find.byType(OrganizerAboutSection),
      300,
      scrollable: find.descendant(
        of: find.byType(SingleChildScrollView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(
      _top(tester, OrganizerAboutSection),
      greaterThan(_top(tester, OrganizerRatingSection)),
    );
  });

  testWidgets('sections with nothing to show leave no gap', (tester) async {
    await _pump(
      tester,
      _state(
        organizer: buildOrganizer(tags: const []),
        events: const [],
        isAuthenticated: false,
      ),
    );

    expect(find.byType(OrganizerNextUpSection), findsNothing);
    expect(find.byType(OrganizerSocialsSection), findsNothing);
    expect(find.byType(OrganizerMomentsSection), findsNothing);
    expect(find.byType(OrganizerStarsRow), findsNothing);
    // Coming up always shows, with its empty line.
    expect(find.text('Coming up'), findsOneWidget);
    expect(find.textContaining('Nothing on the calendar yet.'), findsOneWidget);
  });

  testWidgets(
    'the stats line shows followers and a rating only with verified reviews',
    (tester) async {
      await _pump(tester, _state());
      final stats = find.textContaining('48 followers');
      expect(stats, findsOneWidget);
      expect(tester.widget<Text>(stats).data, contains('4.6'));
      expect(tester.widget<Text>(stats).data, contains('from 12 reviews'));

      await _pump(tester, _state(organizer: buildOrganizer(memberCount: 3)));
      expect(find.text('3 followers'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(OrganizerIdentitySection),
          matching: find.textContaining('reviews'),
        ),
        findsNothing,
      );
    },
  );

  testWidgets('signed-out guests are sent to sign in to follow', (
    tester,
  ) async {
    var signIns = 0;
    await _pump(
      tester,
      _state(isAuthenticated: false),
      handlers: OrganizerFollowHandlers(onSignIn: () => signIns++),
    );

    await tester.tap(find.text('Sign in to follow'));
    expect(signIns, 1);
  });

  testWidgets('a follower sees Following and the notifications switch', (
    tester,
  ) async {
    var unfollows = 0;
    var toggles = 0;
    await _pump(
      tester,
      _state(isMember: true),
      handlers: OrganizerFollowHandlers(
        onUnfollow: () => unfollows++,
        onToggleNotifications: () => toggles++,
      ),
    );

    expect(find.byKey(OrganizerActionKeys.joinButton), findsNothing);
    await tester.tap(find.byKey(OrganizerActionKeys.leaveButton));
    expect(unfollows, 1);
    expect(find.byType(OrganizerNotificationsRow), findsOneWidget);
    await tester.tap(find.byType(CatchToggleInput));
    expect(toggles, 1);
  });

  testWidgets('a tablet keeps every section in one reading lane', (
    tester,
  ) async {
    await _pump(
      tester,
      _state(),
      size: const Size(768, 1024),
      sizeClass: CatchWindowSize.medium,
    );

    final identity = tester.getTopLeft(find.byType(OrganizerIdentitySection));
    final nextUp = tester.getTopLeft(find.byType(OrganizerNextUpSection));
    expect(nextUp.dx, identity.dx);
    expect(nextUp.dy, greaterThan(identity.dy));
  });

  testWidgets(
    'a desktop puts Follow beside who they are and a wide rail at the start',
    (tester) async {
      await _pump(
        tester,
        _state(),
        size: const Size(1440, 1000),
        sizeClass: CatchWindowSize.expanded,
      );

      final identity = tester.getRect(find.byType(OrganizerIdentitySection));
      final follow = tester.getRect(find.byType(OrganizerFollowSection));
      final nextUp = tester.getRect(find.byType(OrganizerNextUpSection));
      final events = tester.getRect(find.byType(OrganizerEventsSection));
      expect(follow.left, greaterThan(identity.right));
      expect(follow.width, GeneratedCatchLayoutTokens.stackRailWide);
      expect(nextUp.left, identity.left);
      expect(nextUp.top, greaterThan(identity.bottom));
      expect(nextUp.width, GeneratedCatchLayoutTokens.stackRailWide);
      expect(events.left, greaterThan(nextUp.right));
      expect(events.top, nextUp.top);
      expect(
        events.right - nextUp.left,
        lessThanOrEqualTo(GeneratedCatchWebsiteTokens.profileContentMax),
      );
    },
  );

  testWidgets('below expanded the rail stacks above the rest in page order', (
    tester,
  ) async {
    await _pump(
      tester,
      _state(),
      size: const Size(700, 1600),
      sizeClass: CatchWindowSize.medium,
    );

    final identity = tester.getRect(find.byType(OrganizerIdentitySection));
    final follow = tester.getRect(find.byType(OrganizerFollowSection));
    final nextUp = tester.getRect(find.byType(OrganizerNextUpSection));
    final events = tester.getRect(find.byType(OrganizerEventsSection));
    expect(follow.top, greaterThan(identity.bottom));
    expect(nextUp.left, events.left);
    expect(nextUp.top, greaterThan(follow.bottom));
    expect(events.top, greaterThan(nextUp.bottom));
  });
}
