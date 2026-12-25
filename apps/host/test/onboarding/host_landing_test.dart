import 'package:catch_host_app/onboarding/host_landing.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_memory.dart';
import 'package:catch_host_app/organizer/selection/host_organizer_selection_controller.dart';
import 'package:catch_programmes/domain/host_work_assignment.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/onboarding/in_memory_host_organizer_memory.dart';

const _none = HostWorkAssignments(
  assignments: [],
  shellEntry: HostWorkShellEntry.none,
);
const _duties = HostWorkAssignments(
  assignments: [],
  shellEntry: HostWorkShellEntry.workShell,
);

void main() {
  group('hostLandingFor', () {
    test('an account with an organizer stays on Today', () {
      expect(
        hostLandingFor(organizers: [buildOrganizer()], work: _duties),
        HostLanding.today,
      );
    });

    test('duties without an organizer open the work list', () {
      expect(
        hostLandingFor(organizers: const [], work: _duties),
        HostLanding.work,
      );
    });

    test('nothing at all opens "How will you host?"', () {
      expect(
        hostLandingFor(organizers: const [], work: _none),
        HostLanding.start,
      );
    });

    test('a team membership still syncing stays on Today', () {
      expect(
        hostLandingFor(
          organizers: const [],
          work: const HostWorkAssignments(
            assignments: [],
            shellEntry: HostWorkShellEntry.managerShell,
          ),
        ),
        HostLanding.today,
      );
    });
  });

  test('the landing is routed once per account and session', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(hostLandingRoutedProvider('host-1')), isFalse);
    container.read(hostLandingRoutedProvider('host-1').notifier).markRouted();
    expect(container.read(hostLandingRoutedProvider('host-1')), isTrue);
    expect(container.read(hostLandingRoutedProvider('host-2')), isFalse);
  });

  group('remembered organizer', () {
    test('a new session starts from the last choice on the device', () async {
      final memory = InMemoryHostOrganizerMemory({'host-1': 'club-2'});
      final container = ProviderContainer(
        overrides: [hostOrganizerMemoryProvider.overrideWithValue(memory)],
      );
      addTearDown(container.dispose);

      expect(container.read(hostOrganizerSelectionProvider('host-1')), isNull);
      await pumpEventQueue();
      expect(
        container.read(hostOrganizerSelectionProvider('host-1')),
        'club-2',
      );
    });

    test('a choice is remembered; a resolved default is not', () async {
      final memory = InMemoryHostOrganizerMemory();
      final container = ProviderContainer(
        overrides: [hostOrganizerMemoryProvider.overrideWithValue(memory)],
      );
      addTearDown(container.dispose);
      final selection = container.read(
        hostOrganizerSelectionProvider('host-1').notifier,
      );

      selection.adopt('club-1');
      await pumpEventQueue();
      expect(memory.choices, isEmpty);

      selection.select('club-2');
      await pumpEventQueue();
      expect(memory.choices, {'host-1': 'club-2'});
    });

    test('a choice made before the memory answers wins', () async {
      final memory = InMemoryHostOrganizerMemory({'host-1': 'club-2'});
      final container = ProviderContainer(
        overrides: [hostOrganizerMemoryProvider.overrideWithValue(memory)],
      );
      addTearDown(container.dispose);

      container
          .read(hostOrganizerSelectionProvider('host-1').notifier)
          .select('club-3');
      await pumpEventQueue();
      expect(
        container.read(hostOrganizerSelectionProvider('host-1')),
        'club-3',
      );
    });

    test('the device store keeps one choice per account', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final memory = container.read(hostOrganizerMemoryProvider);

      await memory.remember('host-1', 'club-2');
      await memory.remember('host-2', 'club-9');
      expect(await memory.lastOrganizer('host-1'), 'club-2');
      expect(await memory.lastOrganizer('host-2'), 'club-9');
      expect(await memory.lastOrganizer('host-3'), isNull);
    });
  });
}
