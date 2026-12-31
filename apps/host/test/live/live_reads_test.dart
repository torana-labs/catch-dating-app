import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_host_app/live/formats/formats_courts_controller.dart';
import 'package:catch_host_app/live/formats/formats_courts_setup_state.dart';
import 'package:catch_host_app/live/formats/formats_mix_controller.dart';
import 'package:catch_host_app/live/formats/formats_mix_state.dart';
import 'package:catch_host_app/live/live_room_map_controller.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/live/live_fixtures.dart';

final _offline = StateError('offline');

ProviderContainer _container(List<Override> overrides) {
  // No automatic retry: a failed read stays failed for the assertion.
  final container = ProviderContainer.test(
    overrides: overrides,
    retry: (_, _) => null,
  );
  addTearDown(container.dispose);
  return container;
}

Future<T> _settle<T>(
  ProviderContainer container,
  ProviderListenable<T> provider,
) async {
  container.listen(provider, (_, _) {});
  for (var i = 0; i < 10; i++) {
    await container.pump();
    await flushTestEventQueue(times: 1);
  }
  return container.read(provider);
}

void main() {
  test(
    'team mixing fails without the opt-outs rather than mixing everyone',
    () async {
      final container = _container([
        watchEventSuccessPlanProvider(
          liveEvent.id,
        ).overrideWith((ref) => Stream.value(livePlan())),
        watchEventSuccessAssignmentsProvider(
          liveEvent.id,
        ).overrideWith((ref) => Stream.value(const [])),
        watchEventSuccessGroupDraftsProvider(
          liveEvent.id,
        ).overrideWith((ref) => Stream.value(const [])),
        watchEventAttendeesProvider(
          liveEvent.id,
        ).overrideWith((ref) => Stream.value(const [])),
        watchEventSuccessPreferencesProvider(
          liveEvent.id,
        ).overrideWith((ref) => Stream.error(_offline)),
      ]);

      final state = await _settle(
        container,
        hostFormatsMixControllerProvider(liveEvent),
      );
      expect(state.status, HostFormatsMixStatus.error);
      expect(state.error, same(_offline));
    },
  );

  test(
    'court setup fails without the rotations rather than reading as fair',
    () async {
      final container = _container([
        watchEventSuccessPlanProvider(
          liveEvent.id,
        ).overrideWith((ref) => Stream.value(livePlan())),
        watchEventSuccessRotationAssignmentsProvider(
          liveEvent.id,
        ).overrideWith((ref) => Stream.error(_offline)),
        watchEventParticipationRosterProvider(
          liveEvent.id,
        ).overrideWith((ref) => const Stream.empty()),
      ]);

      final state = await _settle(
        container,
        hostFormatsCourtsSetupControllerProvider(liveEvent),
      );
      expect(state.status, HostFormatsCourtsSetupStatus.error);
      expect(state.error, same(_offline));
    },
  );

  test(
    'a seat read that failed is the room map failing, not an empty room',
    () async {
      final plan = livePlan().copyWith(layoutId: 'layout-1');
      expect(hostLiveSeatsByLayout(plan), isTrue);
      final container = _container([
        watchEventSuccessPlanProvider(
          liveEvent.id,
        ).overrideWith((ref) => Stream.value(plan)),
        watchEventSuccessSelectedLayoutProvider(
          organizerId: liveEvent.organizerId,
          layoutId: 'layout-1',
        ).overrideWith((ref) => const Stream.empty()),
        watchEventSuccessAssignmentsProvider(
          liveEvent.id,
        ).overrideWith((ref) => Stream.error(_offline)),
        watchEventSuccessRotationAssignmentsProvider(
          liveEvent.id,
        ).overrideWith((ref) => Stream.value(const [])),
      ]);

      final map = await _settle(container, hostLiveRoomMapProvider(liveEvent));
      expect(map.hasError, isTrue);
      expect(map.error, same(_offline));
    },
  );
}
