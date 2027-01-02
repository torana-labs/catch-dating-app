import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/events/event_guests_body.dart';
import 'package:catch_host_app/events/event_guests_controller.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_route_screen.dart';
import 'package:catch_host_app/events/event_workspace_body.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/guest_safety_commands_controller.dart';
import 'package:catch_host_app/events/host_event_booking_controller.dart';
import 'package:catch_host_app/events/host_event_manage_controller.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/events_fixtures.dart';

/// The event screen's Overview and Guests switch in place on the event
/// route, a `section=guests` link lands on Guests, and Live and Report are
/// drill-downs from the header.
void main() {
  setUpAll(loadCatchTestFonts);
  final organizer = HostOperationsFixtures.primaryOrganizer;
  final uid = organizer.hostUserId!;
  final request = HostEventRequest(
    organizerId: organizer.id,
    eventId: tonightEvent.id,
  );
  final manage =
      '/host/organizers/${organizer.id}/events/${tonightEvent.id}'
      '/manage';
  final screen = find.byKey(
    const ValueKey<String>('host-event-workspace-screen'),
  );

  HostEventManageSection sectionOf(GoRouterState state) =>
      HostEventManageSection.values
          .where(
            (section) => section.name == state.uri.queryParameters['section'],
          )
          .firstOrNull ??
      HostEventManageSection.setup;

  Future<GoRouter> mount(
    WidgetTester tester, {
    required String location,
    double width = 393,
    DateTime? now,
    HostEventGuestsState? guests,
    List<OrganizerGuestBlock> blocked = const [],
    List<Object> overrides = const [],
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: Routes.hostAppEventManageScreen.path,
          name: Routes.hostAppEventManageScreen.name,
          builder: (_, state) => switch (sectionOf(state)) {
            // Live and Report open their own screens; a stand-in names them.
            HostEventManageSection.live || HostEventManageSection.report =>
              Text('opened ${sectionOf(state).name}'),
            final section => HostEventManageRouteScreen(
              organizerId: state.pathParameters['organizerId']!,
              eventId: state.pathParameters['eventId']!,
              initialSection: section,
              referenceNow: now ?? eventsNow,
            ),
          },
        ),
        // The Events split view keeps the event in its own query, beside
        // the list's.
        GoRoute(
          path: '/host/events',
          builder: (_, state) => HostEventManageRouteScreen(
            organizerId: state.uri.queryParameters['organizerId']!,
            eventId: state.uri.queryParameters['eventId']!,
            initialSection: sectionOf(state),
            referenceNow: now ?? eventsNow,
          ),
        ),
        GoRoute(
          path: Routes.hostInboxScreen.path,
          name: Routes.hostInboxScreen.name,
          builder: (_, state) =>
              Text('messages ${state.uri.queryParameters['eventId']}'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value(uid)),
          watchOrganizerProvider(
            organizer.id,
          ).overrideWith((ref) => Stream.value(organizer)),
          hostEventWorkspaceControllerProvider(
            request,
          ).overrideWithValue(workspaceReady()),
          hostEventGuestsControllerProvider(
            request,
          ).overrideWithValue(guests ?? guestsReady()),
          organizerGuestBlocksProvider(
            organizer.id,
          ).overrideWith((ref) async => blocked),
          ...overrides.cast(),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await pumpUntilFound(tester, screen);
    return router;
  }

  Uri location(GoRouter router) =>
      router.routerDelegate.currentConfiguration.uri;

  testWidgets(
    'a guest who was not let in says so over their row until the next '
    'try',
    (tester) async {
      final calls = _Calls();
      await mount(
        tester,
        location: '$manage?section=guests',
        guests: const HostEventGuestsState(
          status: HostEventGuestsStatus.ready,
          lists: {
            HostEventGuestList.asked: [
              HostEventGuest(id: 'a', name: 'Aanya Sharma', uid: 'u-a'),
              HostEventGuest(id: 'b', name: 'Dev Patel', uid: 'u-b'),
            ],
          },
        ),
        overrides: [
          hostEventBookingControllerProvider.overrideWith(
            () => _Booking(calls),
          ),
        ],
      );
      await tester.tap(find.text('Asked'));
      await pumpFeatureUi(tester);
      Finder row(String id) => find.byKey(ValueKey('host-event-guest-$id'));
      final letIn = find.descendant(
        of: row('b'),
        matching: find.text('Let in'),
      );
      await tester.tap(letIn);
      await pumpFeatureUi(tester);
      final why = find.byKey(const ValueKey('host-event-guest-error-b'));
      await pumpFeatureUiFor(tester, const Duration(seconds: 20));
      expect(
        tester.getTopLeft(why).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(row('a')).dy),
      );
      expect(
        tester.getBottomLeft(why).dy,
        lessThanOrEqualTo(tester.getTopLeft(row('b')).dy),
      );

      // Away from their row it still says so, and who it is about.
      await tester.tap(find.text('Booked'));
      await pumpFeatureUi(tester);
      expect(row('b'), findsNothing);
      expect(
        find.descendant(of: why, matching: find.text('Dev Patel')),
        findsOneWidget,
      );
      await tester.tap(find.text('Asked'));
      await pumpFeatureUi(tester);

      calls.fail = false;
      await tester.tap(letIn);
      await pumpFeatureUi(tester);
      expect(why, findsNothing);
      expect(calls.letIn, ['u-b', 'u-b']);
    },
  );

  testWidgets('an event that was not canceled says so over the button', (
    tester,
  ) async {
    await mount(
      tester,
      location: manage,
      overrides: [
        hostEventManageActionsProvider.overrideWithValue(_Uncancelled()),
      ],
    );
    final button = find.text('Cancel this event');
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Cancel event'));
    await pumpFeatureUi(tester);
    final why = find.byKey(const ValueKey('host-event-cancel-error'));
    await pumpFeatureUiFor(tester, const Duration(seconds: 20));
    expect(
      tester.getBottomLeft(why).dy,
      lessThanOrEqualTo(tester.getTopLeft(button).dy),
    );
  });

  testWidgets('a guests link opens the Guests view', (tester) async {
    await mount(tester, location: '$manage?section=guests');
    expect(find.byType(HostEventGuestsBody), findsOneWidget);
    expect(find.byType(HostEventWorkspaceBody), findsNothing);
  });

  testWidgets('a switch rewrites the section and keeps the one page', (
    tester,
  ) async {
    final router = await mount(tester, location: manage);
    final element = tester.element(screen);
    await tester.tap(find.text('Guests'));
    await pumpUntilFound(tester, find.byType(HostEventGuestsBody));
    expect(location(router).path, manage);
    expect(location(router).queryParameters, {'section': 'guests'});
    // The same screen, not a new page over it.
    expect(tester.element(screen), same(element));
    expect(router.routerDelegate.currentConfiguration.matches, hasLength(1));
    await tester.tap(find.text('Overview'));
    await pumpFeatureUi(tester);
    expect(location(router).queryParameters, isEmpty);
    expect(find.byType(HostEventWorkspaceBody), findsOneWidget);
  });

  testWidgets('in the split view a switch keeps the list beside it', (
    tester,
  ) async {
    final router = await mount(
      tester,
      location:
          '/host/events?organizerId=${organizer.id}'
          '&eventId=${tonightEvent.id}&view=past',
      width: 1180,
    );
    final element = tester.element(screen);
    await tester.tap(find.text('Guests'));
    await pumpUntilFound(tester, find.byType(HostEventGuestsBody));
    expect(location(router).path, '/host/events');
    expect(location(router).queryParameters, {
      'organizerId': organizer.id,
      'eventId': tonightEvent.id,
      'view': 'past',
      'section': 'guests',
    });
    expect(tester.element(screen), same(element));
  });

  testWidgets('Live opens the live screen over the event', (tester) async {
    final router = await mount(tester, location: manage);
    await tester.tap(
      find.byKey(const ValueKey<String>('host-event-open-live')),
    );
    await pumpUntilFound(tester, find.text('opened live'));
    expect(router.routerDelegate.currentConfiguration.matches, hasLength(2));
  });

  testWidgets('after the night the header opens the report instead', (
    tester,
  ) async {
    await mount(
      tester,
      location: manage,
      now: tonightEvent.endTime.add(const Duration(hours: 1)),
    );
    expect(
      find.byKey(const ValueKey<String>('host-event-open-live')),
      findsNothing,
    );
    await tester.tap(
      find.byKey(const ValueKey<String>('host-event-open-report')),
    );
    await pumpUntilFound(tester, find.text('opened report'));
  });

  testWidgets(
    'on Guests the header messages everyone booked, and Live moves to '
    'the menu',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final router = await mount(tester, location: '$manage?section=guests');
      expect(
        find.byKey(const ValueKey<String>('host-event-open-live')),
        findsNothing,
      );
      await tester.tap(findByTooltip('Event actions'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Live'));
      await pumpUntilFound(tester, find.text('opened live'));
      router.pop();
      await pumpFeatureUi(tester);

      // The bar has room for one word; a screen reader hears how many.
      expect(find.text('Message'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Message all 2'));
      await pumpUntilFound(tester, find.text('messages ${tonightEvent.id}'));
      semantics.dispose();
    },
  );

  testWidgets('with nobody booked there is nobody to message', (tester) async {
    await mount(
      tester,
      location: '$manage?section=guests',
      guests: const HostEventGuestsState(status: HostEventGuestsStatus.ready),
    );
    expect(find.text('Message'), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('host-event-open-live')),
      findsOneWidget,
    );
    await tester.tap(findByTooltip('Event actions'));
    await pumpFeatureUi(tester);
    // Once, in the header.
    expect(find.text('Live'), findsOneWidget);
  });

  testWidgets('the menu lists who is blocked', (tester) async {
    await mount(
      tester,
      location: manage,
      blocked: const [
        OrganizerGuestBlock(
          uid: 'u-1',
          displayName: 'Dev Rao',
          blockedByUid: 'host-1',
          createdAt: null,
        ),
      ],
    );
    await tester.tap(findByTooltip('Event actions'));
    await pumpFeatureUi(tester);
    await tester.tap(find.text('Blocked guests'));
    await pumpFeatureUi(tester);
    expect(find.text('Dev Rao'), findsOneWidget);
  });

  for (final (width, size) in [
    (393.0, CatchWindowSize.compact),
    (720.0, CatchWindowSize.medium),
    (1180.0, CatchWindowSize.expanded),
  ]) {
    testWidgets('at $width wide both views lay out for the window', (
      tester,
    ) async {
      await mount(tester, location: manage, width: width);
      expect(CatchRootScope.sizeClassOf(tester.element(screen)), size);
      expect(find.byType(HostEventWorkspaceBody), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Guests'));
      await pumpUntilFound(tester, find.byType(HostEventGuestsBody));
      expect(tester.takeException(), isNull);
    });
  }
}

class _Calls {
  bool fail = true;
  final letIn = <String>[];
}

class _Booking extends HostEventBookingController {
  _Booking(this._calls);

  final _Calls _calls;

  @override
  Future<void> approveJoinRequest({
    required String eventId,
    required String userId,
  }) async {
    _calls.letIn.add(userId);
    if (_calls.fail) throw StateError('offline');
  }
}

class _Uncancelled extends Fake implements HostEventManageActions {
  @override
  Future<void> cancelHostedEvent({required Event event}) async =>
      throw StateError('offline');
}
