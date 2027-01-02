import 'dart:async';

import 'package:catch_host_app/organizer/edit/host_organizer_defaults_saver.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_organizers/domain/organizer_host_defaults.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('coalesces rapid updates behind one in-flight write', () async {
    final firstWrite = Completer<void>();
    final writes = <OrganizerHostDefaults>[];
    final saver = HostOrganizerDefaultsSaver(
      initial: const OrganizerHostDefaults(),
      writer: (defaults) async {
        writes.add(defaults);
        if (writes.length == 1) await firstWrite.future;
      },
      errorMessageFor: (_) => 'save failed',
    );
    addTearDown(saver.dispose);

    saver.apply(
      (current) =>
          current.copyWith(primaryActivityKind: ActivityKind.pickleball),
    );
    await _drainQueue();
    expect(writes, hasLength(1));

    saver.apply(
      (current) => current.copyWith(
        eventPolicy: current.eventPolicy.copyWith(minAge: 25),
      ),
    );
    saver.apply(
      (current) => current.copyWith(
        eventPolicy: current.eventPolicy.copyWith(maxAge: 40),
      ),
    );
    expect(writes, hasLength(1));
    expect(saver.optimistic.eventPolicy.minAge, 25);
    expect(saver.optimistic.eventPolicy.maxAge, 40);

    firstWrite.complete();
    await _drainQueue();

    expect(writes, hasLength(2));
    expect(writes.last.primaryActivityKind, ActivityKind.pickleball);
    expect(writes.last.eventPolicy.minAge, 25);
    expect(writes.last.eventPolicy.maxAge, 40);
    expect(saver.errorMessage, isNull);
  });

  testWidgets('typing is saved once it rests, and when the page closes', (
    tester,
  ) async {
    final writes = <OrganizerHostDefaults>[];
    final saver = HostOrganizerDefaultsSaver(
      initial: const OrganizerHostDefaults(),
      writer: (defaults) async => writes.add(defaults),
      errorMessageFor: (_) => 'save failed',
      pause: const Duration(milliseconds: 600),
    );
    void age(int value) => saver.apply(
      (current) => current.copyWith(
        eventPolicy: current.eventPolicy.copyWith(minAge: value),
      ),
    );
    age(21);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
    age(22);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
    expect(writes, isEmpty);
    await pumpFeatureUiFor(tester, const Duration(milliseconds: 300));
    expect(writes.single.eventPolicy.minAge, 22);

    age(23);
    saver.dispose();
    await tester.pump();
    expect(writes.last.eventPolicy.minAge, 23);
  });

  test('a change made during a write is saved after the page closed', () async {
    final first = Completer<void>();
    final writes = <OrganizerHostDefaults>[];
    final saver = HostOrganizerDefaultsSaver(
      initial: const OrganizerHostDefaults(),
      writer: (defaults) async {
        writes.add(defaults);
        if (writes.length == 1) await first.future;
      },
      errorMessageFor: (_) => 'save failed',
    );
    for (final age in [21, 22]) {
      saver.apply(
        (current) => current.copyWith(
          eventPolicy: current.eventPolicy.copyWith(minAge: age),
        ),
      );
    }
    saver.dispose();
    first.complete();
    await _drainQueue();
    expect(writes.last.eventPolicy.minAge, 22);
  });

  test(
    'reverts to the last confirmed defaults after a terminal failure',
    () async {
      const initial = OrganizerHostDefaults();
      final saver = HostOrganizerDefaultsSaver(
        initial: initial,
        writer: (_) => Future<void>.error(StateError('offline')),
        errorMessageFor: (_) => 'save failed',
      );
      addTearDown(saver.dispose);

      saver.apply(
        (current) =>
            current.copyWith(primaryActivityKind: ActivityKind.pickleball),
      );
      expect(saver.optimistic.primaryActivityKind, ActivityKind.pickleball);

      await _drainQueue();

      expect(saver.optimistic, initial);
      expect(saver.errorMessage, 'save failed');
    },
  );
}

Future<void> _drainQueue() async {
  await flushTestEventQueue(times: 4);
}
