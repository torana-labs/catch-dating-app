import 'package:catch_events/domain/event.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_note.dart';
import 'package:catch_organizers/domain/organizer_page.dart';
import 'package:catch_pages/organizer/organizer_action_keys.dart';
import 'package:catch_pages/organizer/organizer_detail_screen_state.dart';
import 'package:catch_pages/organizer/widgets/organizer_about_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_detail_body.dart';
import 'package:catch_pages/organizer/widgets/organizer_events_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_identity_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_notes_section.dart';
import 'package:catch_pages/organizer/widgets/organizer_rail_section.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/organizer_page_fixture.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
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
  OrganizerPage? page,
  List<Event>? events,
  bool isAuthenticated = true,
  bool isMember = false,
}) {
  final shown = organizer ?? _organizer();
  return OrganizerDetailBodyState.fromPage(
    page: page ?? buildOrganizerPage(shown, events: events ?? _events()),
    organizer: shown,
    uid: isAuthenticated ? 'runner-1' : null,
    isMember: isMember,
    isAuthenticated: isAuthenticated,
    now: _now,
  );
}

Future<void> _pump(
  WidgetTester tester,
  OrganizerDetailBodyState state, {
  Size size = const Size(390, 844),
  CatchWindowSize sizeClass = CatchWindowSize.compact,
  OrganizerFollowHandlers handlers = const OrganizerFollowHandlers(),
  VoidCallback? onClaim,
  VoidCallback? onReport,
  OrganizerLinkHandler? onLinkSelected,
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
            onClaim: onClaim,
            onReport: onReport,
            onLinkSelected: onLinkSelected,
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
      OrganizerHeroImage,
      OrganizerIdentitySection,
      OrganizerFollowSection,
      OrganizerNextUpSection,
      OrganizerLinksSection,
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
        of: find.byType(CustomScrollView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(
      _top(tester, OrganizerAboutSection),
      greaterThan(_top(tester, OrganizerEventsSection)),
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
    expect(find.byType(OrganizerLinksSection), findsNothing);
    expect(find.byType(OrganizerNotesSection), findsNothing);
    expect(find.byType(OrganizerEventsSection), findsNothing);
    expect(find.byType(OrganizerPhotosSection), findsNothing);
    expect(find.byType(OrganizerReviewsSection), findsNothing);
    // What's next always says something.
    expect(find.text('Nothing on the calendar yet'), findsOneWidget);
  });

  testWidgets('notes come after the later dates, with when they went up', (
    tester,
  ) async {
    await _pump(
      tester,
      _state(
        page: buildOrganizerPage(
          _organizer(),
          events: _events(),
          notes: [
            OrganizerNote(
              id: 'gate',
              text: 'We meet at the north gate.',
              pinned: true,
              createdAt: DateTime(2026, 6, 20),
            ),
          ],
        ),
      ),
    );

    expect(find.text('We meet at the north gate.'), findsOneWidget);
    expect(find.textContaining('Pinned · '), findsOneWidget);
    expect(
      _top(tester, OrganizerNotesSection),
      greaterThan(_top(tester, OrganizerEventsSection)),
    );
  });

  testWidgets('one line of numbers, each only with data behind it', (
    tester,
  ) async {
    await _pump(tester, _state());
    expect(
      find.text(
        '4.6 from 12 reviews · 48 followers'
            .replaceAll(' ', '\u00A0')
            .replaceAll('\u00A0·\u00A0', ' · '),
      ),
      findsOneWidget,
    );

    await _pump(tester, _state(organizer: buildOrganizer(memberCount: 3)));
    expect(find.text('3\u00A0followers'), findsOneWidget);
    expect(find.textContaining('reviews'), findsNothing);
  });

  testWidgets('a women-led label shows once, on the page or on the event', (
    tester,
  ) async {
    await _pump(tester, _state());
    expect(find.text('Women-led'), findsNothing);

    await _pump(
      tester,
      _state(
        page: buildOrganizerPage(
          _organizer(),
          events: _events(),
          womenLed: true,
        ),
      ),
    );
    expect(find.text('Women-led'), findsOneWidget);
    expect(
      tester.getSize(find.widgetWithText(CatchBadge, 'Women-led')).width,
      lessThan(150),
      reason: 'the badge fits its words',
    );

    final events = [
      for (final event in _events()) pageEventOf(event, womenLed: true),
    ];
    for (final (organizerWomenLed, labels) in [(false, 2), (true, 0)]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CatchRoot(
            child: OrganizerEventsSection(
              events: events,
              organizerWomenLed: organizerWomenLed,
            ),
          ),
        ),
      );
      expect(find.textContaining('Women-led'), findsNWidgets(labels));
    }
  });

  testWidgets('an unclaimed page says so first and ends with the ways out', (
    tester,
  ) async {
    var claims = 0;
    var reports = 0;
    final organizer = buildOrganizer(memberCount: 3);
    await _pump(
      tester,
      _state(
        page: buildOrganizerPage(
          organizer,
          claim: OrganizerPageClaim.unclaimed,
        ),
      ),
      onClaim: () => claims++,
      onReport: () => reports++,
    );

    expect(find.textContaining('Unclaimed'), findsOneWidget);
    expect(
      find.text('3 waiting for the next event'.replaceAll(' ', '\u00A0')),
      findsOneWidget,
    );
    expect(
      _top(tester, OrganizerClaimSection),
      greaterThan(_top(tester, OrganizerAboutSection)),
    );
    await tester.ensureVisible(find.text('Report or remove'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Claim this page'));
    await tester.tap(find.text('Report or remove'));
    expect((claims, reports), (1, 1));

    await _pump(tester, _state());
    expect(find.byType(OrganizerClaimSection), findsNothing);
    expect(find.text('Claim this page'), findsNothing);
    expect(find.text('Report or remove'), findsNothing);
  });

  testWidgets('the Host app says whose view it is, above the name', (
    tester,
  ) async {
    await _pump(
      tester,
      OrganizerDetailBodyState.fromPage(
        page: buildOrganizerPage(_organizer(), events: _events()),
        organizer: _organizer(),
        appRole: AppRole.host,
        isPreview: true,
        now: _now,
      ),
    );
    expect(find.text('What guests see'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('What guests see')).dy,
      lessThan(tester.getTopLeft(find.text(_organizer().name).first).dy),
    );

    await _pump(tester, _state());
    expect(find.text('What guests see'), findsNothing);
  });

  testWidgets('their links come first and Instagram is not listed twice', (
    tester,
  ) async {
    final opened = <String>[];
    await _pump(
      tester,
      _state(
        page: buildOrganizerPage(
          _organizer(),
          links: [
            OrganizerPageLink(
              id: 'gone',
              label: 'Last month’s tickets',
              url: Uri.parse('https://tickets.example/may'),
              showUntil: _now.subtract(const Duration(days: 1)),
            ),
            OrganizerPageLink(
              id: 'insta',
              label: 'Follow our Instagram',
              url: Uri.parse('https://www.instagram.com/example'),
            ),
            OrganizerPageLink(
              id: 'chat',
              label: 'Join the community',
              url: Uri.parse('https://chat.example/lantern'),
              pinned: true,
            ),
          ],
        ),
      ),
      onLinkSelected: (link) => opened.add(link.id),
    );

    final rows = tester
        .widgetList<CatchIndexRow>(
          find.descendant(
            of: find.byType(OrganizerLinksSection),
            matching: find.byType(CatchIndexRow),
          ),
        )
        .map((row) => row.title)
        .toList();
    expect(rows.take(2), ['Join the community', 'Follow our Instagram']);
    expect(rows, isNot(contains('Last month’s tickets')));
    expect(rows, isNot(contains('Instagram')));
    expect(find.text('chat.example/lantern'), findsOneWidget);

    expect(
      tester
          .widget<CatchIndexRow>(
            find.widgetWithText(CatchIndexRow, 'Follow our Instagram'),
          )
          .icon,
      CatchIcons.link,
    );

    await tester.tap(find.text('Join the community'));
    expect(opened, ['chat']);
  });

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
        onToggleNotifications: (_) => toggles++,
      ),
    );

    expect(find.byKey(OrganizerActionKeys.joinButton), findsNothing);
    await tester.tap(find.byKey(OrganizerActionKeys.leaveButton));
    expect(unfollows, 1);
    expect(find.byType(OrganizerNotificationsRow), findsOneWidget);
    await tester.tap(find.byType(CatchToggleInput));
    expect(toggles, 1);
  });

  testWidgets('the notifications switch shows what was asked from the tap on', (
    tester,
  ) async {
    final asked = <bool>[];
    Future<void> show({
      bool on = false,
      bool busy = false,
      bool failed = false,
    }) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CatchRoot(
          child: OrganizerNotificationsRow(
            enabled: on,
            busy: busy,
            failed: failed,
            onToggle: asked.add,
          ),
        ),
      ),
    );
    final toggle = find.byType(CatchToggleInput);
    bool value() => tester.widget<CatchToggleInput>(toggle).value!;

    await show();
    await tester.tap(toggle);
    await show(busy: true);
    expect(value(), isTrue);
    await show(on: true);
    expect(value(), isTrue);

    await tester.tap(toggle);
    await show(on: true, failed: true);
    expect(value(), isTrue);
    expect(asked, [true, false]);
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

  testWidgets('a desktop stands what they are like beside what a guest does', (
    tester,
  ) async {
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
    final about = tester.getRect(find.byType(OrganizerAboutSection));
    // Follow, the next date and the later ones, one under another.
    for (final part in [follow, nextUp, events]) {
      expect(part.left, identity.left);
      expect(part.width, follow.width);
    }
    // The button fills its column, never the page.
    expect(
      tester.getSize(find.byKey(OrganizerActionKeys.joinButton)).width,
      follow.width,
    );
    expect(follow.top, greaterThan(identity.bottom));
    expect(nextUp.top, greaterThan(follow.bottom));
    expect(events.top, greaterThan(nextUp.bottom));
    expect(about.left, greaterThan(follow.right));
    expect(about.top, follow.top);
    expect(about.width, GeneratedCatchLayoutTokens.paneList);
    expect(
      about.right - nextUp.left,
      lessThanOrEqualTo(GeneratedCatchWebsiteTokens.profileContentMax),
    );
  });

  testWidgets('the name on a color starts with the text of a box', (
    tester,
  ) async {
    await _pump(
      tester,
      _state(),
      size: const Size(700, 1600),
      sizeClass: CatchWindowSize.medium,
    );
    final header = find.byType(OrganizerColorHeader);
    expect(
      tester
              .getTopLeft(
                find.descendant(
                  of: header,
                  matching: find.byType(CatchScreenTitleMarker),
                ),
              )
              .dx -
          tester.getTopLeft(header).dx,
      CatchSurfacePadding.md.extent,
    );
  });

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
