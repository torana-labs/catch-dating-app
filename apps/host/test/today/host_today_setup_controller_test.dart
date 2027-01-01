import 'dart:async';

import 'package:catch_host_app/today/host_today_setup_controller.dart';
import 'package:catch_insights/domain/host_today_preference.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/today/host_today_setup_fixtures.dart';

final _scope = HostTodayPreferenceScope(
  accountId: setupHostUid,
  organizerId: 'org-1',
);

Future<(ProviderContainer, List<HostTodaySetupStep>)> _steps(
  List<Override> overrides, {
  Organizer? organizer,
}) async {
  final container = ProviderContainer.test(overrides: overrides);
  final steps = hostTodaySetupProvider(
    organizer: organizer ?? setupOrganizer(),
    accountId: setupHostUid,
  );
  container.listen(steps, (_, _) {});
  await flushTestEventQueue();
  return (container, container.read(steps));
}

void main() {
  test('a new owner is offered every step, people first', () async {
    final (_, steps) = await _steps(setupOverrides());
    expect(steps, HostTodaySetupStep.values);
  });

  test(
    'a step that is done is not offered, and all done offers none',
    () async {
      final (_, noPeople) = await _steps(
        setupOverrides(people: () async => setupPeople(1)),
      );
      expect(noPeople, [HostTodaySetupStep.practice, HostTodaySetupStep.page]);

      final (_, noPractice) = await _steps(
        setupOverrides(practiced: () => Stream.value(true)),
      );
      expect(noPractice, [HostTodaySetupStep.people, HostTodaySetupStep.page]);

      final (_, done) = await _steps(
        setupOverrides(
          people: () async => setupPeople(40),
          practiced: () => Stream.value(true),
        ),
        organizer: setupOrganizer(pageLive: true),
      );
      expect(done, isEmpty);
    },
  );

  test('only the owner is asked to put the page online', () async {
    final (_, steps) = await _steps(
      setupOverrides(),
      organizer: setupOrganizer(owner: 'someone-else'),
    );
    expect(steps, [HostTodaySetupStep.people, HostTodaySetupStep.practice]);
  });

  test('a read that is on its way or failed asks for nothing', () async {
    final (_, waiting) = await _steps(
      setupOverrides(
        people: () => Completer<Never>().future,
        practiced: () => const Stream.empty(),
      ),
      organizer: setupOrganizer(pageLive: true),
    );
    expect(waiting, isEmpty);

    final (_, failed) = await _steps(
      setupOverrides(
        people: () => Future.error(StateError('no directory')),
        practiced: () => Stream.error(StateError('no answer')),
      ),
      organizer: setupOrganizer(pageLive: true),
    );
    expect(failed, isEmpty);

    final (_, unreadable) = await _steps(
      setupOverrides(preferences: SetupPreferences(failed: true)),
    );
    expect(unreadable, isEmpty);
  });

  test('hiding ends the steps and their reads for this organizer', () async {
    final preferences = SetupPreferences();
    final (container, steps) = await _steps(
      setupOverrides(preferences: preferences),
    );
    expect(steps, isNotEmpty);

    container.listen(hostTodaySetupControllerProvider, (_, _) {});
    await container
        .read(hostTodaySetupControllerProvider.notifier)
        .hide(_scope);
    await flushTestEventQueue();
    expect(preferences.saved, {_scope: const HostTodayPreference.skipped()});

    var reads = 0;
    final (_, later) = await _steps(
      setupOverrides(
        preferences: preferences,
        people: () async {
          reads++;
          return setupPeople(0);
        },
        practiced: () {
          reads++;
          return Stream.value(false);
        },
      ),
    );
    expect(later, isEmpty);
    expect(reads, 0);
  });
}
