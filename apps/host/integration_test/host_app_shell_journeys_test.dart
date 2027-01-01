import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_host_app/create/create_basics_screen.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_tickets_screen.dart';
import 'package:catch_host_app/create/create_whats_left_screen.dart';
import 'package:catch_host_app/create/create_when_screen.dart';
import 'package:catch_host_app/door/door_screen.dart';
import 'package:catch_host_app/events/events_screen.dart';
import 'package:catch_host_app/live/formats/formats_run_screen.dart';
import 'package:catch_host_app/organizer/organizer_screen.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_host_app/people/messages_screen.dart';
import 'package:catch_host_app/people/people_screen.dart';
import 'package:catch_host_app/routing/shell/host_shell_navigation.dart';
import 'package:catch_host_app/routing/shell/host_shell_screen.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/frame/routing/shell/app_shell_keys.dart';
import 'package:catch_test_support/app_shell/app_shell_test_binding.dart';
import 'package:catch_test_support/app_shell/app_shell_test_harness.dart';
import 'package:catch_test_support/app_shell/app_shell_workflow_steps.dart';
import 'package:catch_test_support/events_test_helpers.dart' as event_helpers;
import 'package:catch_test_support/organizers_test_helpers.dart'
    as organizer_helpers;
import 'package:catch_test_support/profile_readiness_fixtures.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/host_app_shell_test_harness.dart';

const _hostUid = 'host-journey-user';

final _neemwoodRunClub = organizer_helpers.buildOrganizer(
  id: 'host-journey-saket',
  name: 'Neemwood Run Club',
  hostUserId: _hostUid,
  ownerUserId: _hostUid,
);
final _lodhiSocials = organizer_helpers.buildOrganizer(
  id: 'host-journey-lodhi',
  name: 'Lodhi Socials',
  hostUserId: _hostUid,
  ownerUserId: _hostUid,
);

/// Signed-in Catch Host journeys through the real Host router
/// (`apps/host` installs `AppRouterRoot(routerProvider: hostGoRouterProvider)`).
void main() {
  ensureAppShellTestBinding();

  testWidgets('signed-in Host boots the Host shell on Today', (tester) async {
    final backend = _returningHostBackend();
    await _pumpHost(tester, backend, organizers: [_neemwoodRunClub]);

    expect(find.byType(HostShellScreen), findsOneWidget);
    expect(find.byType(HostTodayScreen), findsOneWidget);
    for (final label in _hostTabs.keys) {
      expect(
        find.descendant(
          of: find.byKey(AppShellKeys.navigationBar),
          matching: find.bySemanticsLabel(RegExp('^$label')),
        ),
        findsOneWidget,
        reason: 'Host navigation must expose $label.',
      );
    }
    expect(_navigation(tester).items.last.semanticValue, _neemwoodRunClub.name);
    // Today listens to its attention queue in Firestore; booting the shell
    // makes no attention callable.
    expect(
      backend.functions.calls.where(
        (call) => call.name.toLowerCase().contains('attention'),
      ),
      isEmpty,
    );
    expectHostSurfaceLoaded(tester, backend, surface: 'Host boot');
    await unmountHostAppShell(tester);
  });

  testWidgets('a Host with nothing scheduled sees the day on Today', (
    tester,
  ) async {
    final backend = HostShellBackend(uid: _hostUid);
    await _pumpHost(tester, backend, organizers: [_neemwoodRunClub]);

    expect(find.byType(HostTodayScreen, skipOffstage: false), findsOneWidget);
    expect(find.text('Needs you'), findsOneWidget);
    expect(find.text('This week'), findsOneWidget);
    expect(find.text('Nothing else on this week.'), findsOneWidget);
    expect(find.widgetWithText(CatchButton, 'New event'), findsWidgets);
    expectHostSurfaceLoaded(tester, backend, surface: 'first-launch Today');
    await unmountHostAppShell(tester);
  });

  testWidgets('every Host tab loads without an error state', (tester) async {
    final backend = _returningHostBackend();
    await _pumpHost(tester, backend, organizers: [_neemwoodRunClub]);

    for (final MapEntry(key: label, value: screen) in _hostTabs.entries) {
      await openHostTab(tester, label);
      await pumpAppShellFrames(tester, frames: 20);
      expect(
        find.byType(screen, skipOffstage: false),
        findsOneWidget,
        reason: '$label root screen',
      );
      expectHostSurfaceLoaded(tester, backend, surface: '$label tab');
    }
    await unmountHostAppShell(tester);
  });

  testWidgets('a plain inbox link opens People on its Messages view', (
    tester,
  ) async {
    final backend = _returningHostBackend();
    await _pumpHost(
      tester,
      backend,
      organizers: [_neemwoodRunClub],
      initialRoute: '/host/inbox',
    );

    expect(find.byType(HostPeopleScreen), findsOneWidget);
    expect(find.byType(HostMessagesInboxBody), findsOneWidget);
    expect(_navigation(tester).active, HostShellDestination.people);
    expectHostSurfaceLoaded(tester, backend, surface: 'People messages');
    await unmountHostAppShell(tester);
  });

  testWidgets(
    'Host without an organizer starts one from "How will you host?"',
    (tester) async {
      final backend = HostShellBackend(uid: _hostUid);
      await _pumpHost(tester, backend, organizers: const []);
      // An account that runs nothing and holds no duties lands on the chooser.
      expect(find.text('How will you host?'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey<String>('host-start-own')));
      await pumpAppShellFrames(tester);
      expect(find.text('Start your page'), findsOneWidget);
      await _enterKeyed(tester, 'host-setup-name', 'Lodhi Garden Socials');
      final city = find.descendant(
        of: find.byKey(const ValueKey<String>('host-setup-city')),
        matching: find.byIcon(CatchIcons.expand),
      );
      await tester.ensureVisible(city);
      await tester.tap(city);
      await pumpAppShellFrames(tester);
      // The list is by name, so the first one is on screen.
      await tester.tap(find.text('Agartala').hitTestable());
      await pumpAppShellFrames(tester);
      await _enterKeyed(tester, 'host-setup-area', 'Lodhi Colony');
      await tapCatchButton(tester, 'Next');

      expect(find.text('Check your details'), findsOneWidget);
      await _enterKeyed(
        tester,
        'host-setup-description',
        'Sunday walks, long lunches.',
      );
      // Next on Details creates the page.
      await tapCatchButton(tester, 'Next');
      await pumpAppShellFrames(tester, frames: 30);
      await tapCatchButton(tester, 'Skip for now');
      await pumpAppShellFrames(tester, frames: 30);
      await tester.tap(findByTooltip('Close'));
      await pumpAppShellFrames(tester, frames: 30);

      final create = backend.functions.calls.singleWhere(
        (call) => call.name == 'createOrganizer',
      );
      expect(create.input, containsPair('name', 'Lodhi Garden Socials'));
      expect(create.input, containsPair('location', 'in-tr-agartala'));
      // Closing setup returns to the chooser, which moves on to Today now
      // that the account runs an organizer.
      expect(find.byType(HostTodayScreen, skipOffstage: false), findsOneWidget);
      expect(find.text('How will you host?'), findsNothing);
      expect(find.text('Create your first organizer'), findsNothing);
      expect(
        _navigation(tester).items.last.semanticValue,
        'Lodhi Garden Socials',
      );
      expectHostSurfaceLoaded(tester, backend, surface: 'new organizer Today');
      await unmountHostAppShell(tester);
    },
  );

  testWidgets('Host switches organizers and tabs read the selected one', (
    tester,
  ) async {
    final backend = HostShellBackend(uid: _hostUid);
    for (final organizer in [_neemwoodRunClub, _lodhiSocials]) {
      await backend.seedManagedProgram(
        organizerId: organizer.id,
        programId: 'programme-${organizer.id}',
        title: '${organizer.name} weekend',
      );
    }
    await _pumpHost(
      tester,
      backend,
      organizers: [_neemwoodRunClub, _lodhiSocials],
    );
    final selected = _selectedOrganizerId(tester);
    final other = selected == _neemwoodRunClub.id
        ? _lodhiSocials
        : _neemwoodRunClub;

    await tester.longPress(
      find.descendant(
        of: find.byKey(AppShellKeys.navigationBar),
        matching: find.bySemanticsLabel(RegExp('^Organizer')),
      ),
    );
    await pumpSheet(tester);
    expect(
      find.byKey(const ValueKey<String>('host-organizer-switcher-sheet')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(ValueKey<Object?>(other.id)));
    await pumpAppShellFrames(tester, frames: 20);
    expect(_selectedOrganizerId(tester), other.id);

    final before = backend.functions.calls.length;
    await openHostTab(tester, 'Events');
    await pumpAppShellFrames(tester, frames: 20);
    // Events reads its programs from Firestore listeners scoped to the
    // selected organizer: its program shows and the other one's does not.
    final previous = selected == _neemwoodRunClub.id
        ? _neemwoodRunClub
        : _lodhiSocials;
    expect(
      find.text('${other.name} weekend', skipOffstage: false),
      findsOneWidget,
    );
    expect(
      find.text('${previous.name} weekend', skipOffstage: false),
      findsNothing,
    );
    // Any callable Events still makes reads the selected organizer.
    final eventCalls = backend.functions.calls.skip(before);
    expect(
      eventCalls
          .map((call) => (call.input as Map?)?['organizerId'])
          .whereType<String>()
          .toSet()
          .difference({other.id}),
      isEmpty,
    );
    expectHostSurfaceLoaded(tester, backend, surface: 'switched Events');
    await unmountHostAppShell(tester);
  });

  testWidgets('Host creates a private event and reopens it', (tester) async {
    final backend = HostShellBackend(uid: _hostUid);
    await _pumpHost(tester, backend, organizers: [_neemwoodRunClub]);

    await openHostTab(tester, 'Events');
    await pumpAppShellFrames(tester, frames: 20);
    await tapCatchButton(tester, 'New event');
    await pumpAppShellFrames(tester, frames: 30);
    expect(find.byType(CreateBasicsScreen), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey('create-name')),
        matching: find.byType(EditableText),
      ),
      'Rooftop supper club',
    );
    await tester.tap(find.byKey(const ValueKey('create-format')));
    await pumpAppShellFrames(tester);
    await tester.tap(find.byKey(const ValueKey<Object?>(CreateFormat.supper)));
    await pumpAppShellFrames(tester);
    await tester.tap(find.text('Next'));
    await pumpAppShellFrames(tester, frames: 20);

    expect(find.byType(CreateWhenScreen), findsOneWidget);
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    await tester.tap(find.byKey(ValueKey('create-day-${tomorrow.day}')));
    await pumpAppShellFrames(tester);
    await tester.tap(find.byKey(const ValueKey('create-starts')));
    await pumpAppShellFrames(tester);
    await tester.tap(find.text('OK'));
    await pumpAppShellFrames(tester);
    await tester.tap(find.text('Next'));
    await pumpAppShellFrames(tester, frames: 40);

    // The create command, then the details command for the format and the
    // length, both through the setup commands; the steps move on to tickets.
    final eventId = backend.privateEvents.keys.single;
    expect(
      backend.functions.calls.map((call) => call.name),
      containsAllInOrder([
        'createPrivateEventSetup',
        'updatePrivateEventDetails',
      ]),
    );
    expect(find.byType(CreateTicketsScreen), findsOneWidget);

    // Back walks the steps; Close on the first returns to the Events tab,
    // which reads its drafts again on return: the saved event is a draft.
    await tester.tap(findByTooltip('Back'));
    await pumpAppShellFrames(tester);
    await tester.tap(findByTooltip('Back'));
    await pumpAppShellFrames(tester);
    await tester.tap(findByTooltip('Close'));
    await pumpAppShellFrames(tester, frames: 30);
    expect(find.byType(CreateBasicsScreen), findsNothing);
    expect(find.text('Drafts'), findsOneWidget);
    await pumpAppShellFrames(tester, frames: 20);
    expect(find.text('Rooftop supper club'), findsWidgets);
    // Drafts come from the hostEventSummaries read model, never a callable.
    expect(
      backend.functions.calls.map((call) => call.name),
      isNot(contains('listPrivateEventSetups')),
    );
    final reopenFrom = backend.functions.calls.length;
    await tester.tap(find.byKey(ValueKey('host-events-draft-$eventId')));
    await pumpAppShellFrames(tester, frames: 30);

    // It opens on what is left: the test backend stores no format, so that
    // is asked for again, and its row opens the basics.
    expect(find.byType(CreateWhatsLeftScreen), findsOneWidget);
    expect(find.text('Rooftop supper club'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('create-need-format')));
    await pumpAppShellFrames(tester);
    expect(find.byType(CreateBasicsScreen), findsOneWidget);
    expect(find.text('Rooftop supper club'), findsWidgets);
    // The saved event comes from its setup view listener, not a callable.
    expect(
      backend.functions.calls.skip(reopenFrom).map((call) => call.input),
      isNot(
        anyElement(
          equals({'organizerId': _neemwoodRunClub.id, 'eventId': eventId}),
        ),
      ),
    );
    expectHostSurfaceLoaded(tester, backend, surface: 'reopened event');
    await unmountHostAppShell(tester);
  });

  testWidgets('Host opens the guest list and checks a guest in', (
    tester,
  ) async {
    final backend = HostShellBackend(uid: _hostUid);
    final now = DateTime.now();
    final event = event_helpers.buildEvent(
      id: 'host-journey-live-event',
      organizerId: _neemwoodRunClub.id,
      name: 'Sunset social run',
      startTime: now.subtract(const Duration(minutes: 10)),
      endTime: now.add(const Duration(hours: 2)),
    );
    await backend.seedPublishedEvent(event);
    for (final (id, name) in const [
      ('guest-asha', 'Asha Rao'),
      ('guest-dev', 'Dev Mehta'),
    ]) {
      await backend.seedAttendee(
        EventAttendee(
          id: id,
          eventId: event.id,
          organizerId: _neemwoodRunClub.id,
          displayName: name,
          searchName: name.toLowerCase(),
          source: EventAttendeeSource.hostImport,
          status: EventAttendeeStatus.registered,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    await _pumpHost(
      tester,
      backend,
      organizers: [_neemwoodRunClub],
      initialRoute: '/host/events',
    );

    await tester.tap(find.byKey(ValueKey('host-events-tonight-${event.id}')));
    await pumpAppShellFrames(tester, frames: 30);
    // The event's Live action runs a night that is on now; a run opens the
    // run console, whose Guests action is the door, where guests are
    // checked in.
    await tester.tap(find.byKey(const ValueKey('host-event-open-live')));
    await pumpAppShellFrames(tester, frames: 30);
    final guests = find.descendant(
      of: find.byType(HostFormatsRunScreen),
      matching: find.byKey(const ValueKey('formats-run-guests')),
    );
    await tester.ensureVisible(guests);
    await tester.tap(guests);
    await pumpAppShellFrames(tester, frames: 30);
    expect(find.byType(DoorScreen), findsOneWidget);
    expect(find.text('Asha Rao'), findsOneWidget);
    expect(find.text('Dev Mehta'), findsOneWidget);
    expect(find.text('0 of 2 in'), findsOneWidget);

    // The Guests tab is the door: Check in is the row action.
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('door-guest-guest-asha')),
        matching: find.text('Check in'),
      ),
    );
    await pumpAppShellFrames(tester, frames: 30);

    final checkIn = backend.functions.calls.singleWhere(
      (call) => call.name == 'setEventAttendeeAttendance',
    );
    expect(checkIn.input, containsPair('attendeeId', 'guest-asha'));
    expect(checkIn.input, containsPair('desiredCheckedIn', true));
    final stored = await backend.firestore
        .collection('eventAttendees')
        .doc('guest-asha')
        .get();
    expect(stored.data()?['status'], EventAttendeeStatus.checkedIn.name);
    expect(find.text('1 of 2 in'), findsOneWidget);
    expectHostSurfaceLoaded(tester, backend, surface: 'guest roster');
    await unmountHostAppShell(tester);
  });

  testWidgets('Host opens the door and checks a guest in', (tester) async {
    final backend = HostShellBackend(uid: _hostUid);
    final now = DateTime.now();
    final event = event_helpers.buildEvent(
      id: 'host-journey-door-event',
      organizerId: _neemwoodRunClub.id,
      name: 'Door social run',
      startTime: now.subtract(const Duration(minutes: 10)),
      endTime: now.add(const Duration(hours: 2)),
    );
    await backend.seedPublishedEvent(event);
    for (final (id, name) in const [
      ('door-asha', 'Asha Rao'),
      ('door-dev', 'Dev Mehta'),
    ]) {
      await backend.seedAttendee(
        EventAttendee(
          id: id,
          eventId: event.id,
          organizerId: _neemwoodRunClub.id,
          displayName: name,
          searchName: name.toLowerCase(),
          source: EventAttendeeSource.hostImport,
          status: EventAttendeeStatus.registered,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }
    await _pumpHost(
      tester,
      backend,
      organizers: [_neemwoodRunClub],
      initialRoute:
          '/host/organizers/${_neemwoodRunClub.id}/events/${event.id}/guests',
    );
    await pumpAppShellFrames(tester, frames: 30);

    expect(find.text('0 of 2 in'), findsOneWidget);
    expect(find.text('Asha Rao'), findsOneWidget);
    expect(find.text('Dev Mehta'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('door-guest-door-asha')),
        matching: find.text('Check in'),
      ),
    );
    await pumpAppShellFrames(tester, frames: 30);

    final checkIn = backend.functions.calls.singleWhere(
      (call) => call.name == 'setEventAttendeeAttendance',
    );
    expect(checkIn.input, containsPair('attendeeId', 'door-asha'));
    expect(checkIn.input, containsPair('desiredCheckedIn', true));
    expect(find.text('1 of 2 in'), findsOneWidget);
    // Her row keeps its place, so nothing moves under a finger, until the host
    // takes the finished rows away.
    expect(find.text('Asha Rao'), findsOneWidget);
    await tester.tap(find.text('Hide 1 done'));
    await pumpAppShellFrames(tester);
    expect(find.text('Asha Rao'), findsNothing);
    expect(find.text('Dev Mehta'), findsOneWidget);
    expectHostSurfaceLoaded(tester, backend, surface: 'door');
    await unmountHostAppShell(tester);
  });

  testWidgets('Host settings offer Delete your account', (tester) async {
    final backend = HostShellBackend(uid: _hostUid);
    await _pumpHost(tester, backend, organizers: [_neemwoodRunClub]);

    await openHostTab(tester, 'Organizer');
    await pumpAppShellFrames(tester, frames: 20);
    final settings = find.byKey(const ValueKey('organizer-row-settings'));
    await tester.ensureVisible(settings);
    await pumpAppShellFrames(tester);
    await tester.tap(settings);
    await pumpAppShellFrames(tester, frames: 20);
    final delete = find.byKey(const ValueKey('settings-row-delete'));
    await tester.ensureVisible(delete);
    await tester.tap(delete);
    await pumpSheet(tester);
    expect(find.textContaining('Shared business records'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await pumpSheet(tester);
    expect(delete, findsOneWidget);
    await unmountHostAppShell(tester);
  });
}

const _hostTabs = <String, Type>{
  'Today': HostTodayScreen,
  'Events': HostEventsTabScreen,
  'People': HostPeopleScreen,
  'Organizer': OrganizerScreen,
};

/// A Host who already dismissed the first-run Today focus prompt.
HostShellBackend _returningHostBackend() => HostShellBackend(
  uid: _hostUid,
)..todayPreferences.skip(accountId: _hostUid, organizerId: _neemwoodRunClub.id);

Future<void> _pumpHost(
  WidgetTester tester,
  HostShellBackend backend, {
  required List<Organizer> organizers,
  String initialRoute = '/host/today',
}) async {
  await pumpHostAppShell(
    tester,
    initialRoute: initialRoute,
    overrides: await hostAppShellTestOverrides(
      backend: backend,
      user: buildSocialReadyUser(uid: _hostUid),
      organizers: organizers,
    ),
  );
  await pumpAppShellFrames(tester, frames: 20);
}

CatchTabBar<HostShellDestination> _navigation(WidgetTester tester) =>
    tester.widget<CatchTabBar<HostShellDestination>>(
      find.byKey(AppShellKeys.navigationBar),
    );

String? _selectedOrganizerId(WidgetTester tester) => ProviderScope.containerOf(
  tester.element(find.byType(HostShellScreen)),
).read(hostOrganizerSelectionProvider(_hostUid));

Future<void> _enterKeyed(WidgetTester tester, String key, String text) async {
  final field = find.descendant(
    of: find.byKey(ValueKey<String>(key)),
    matching: find.byType(EditableText),
  );
  await tester.ensureVisible(field);
  await tester.enterText(field, text);
  // The native binding drives the platform's own text input, so only the
  // headless test text input has a keyboard to hide.
  if (tester.testTextInput.isRegistered) tester.testTextInput.hide();
  await tester.pump();
}
