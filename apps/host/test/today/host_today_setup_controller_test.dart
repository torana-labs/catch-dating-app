import 'dart:async';

import 'package:catch_host_app/organizer/organizer_controller.dart';
import 'package:catch_host_app/today/host_today_setup_controller.dart';
import 'package:catch_insights/domain/host_attention_item.dart';
import 'package:catch_insights/domain/host_today_preference.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_platform/media/uploaded_photo.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/today/host_today_setup_fixtures.dart';

final _scope = HostTodayPreferenceScope(
  accountId: setupHostUid,
  organizerId: 'org-1',
);

const _people = HostAttentionKind.firstPerson;
const _practice = HostAttentionKind.dressRehearsal;
const _page = HostAttentionKind.organizerPage;

Future<(ProviderContainer, List<HostAttentionKind>)> _steps(
  List<Override> overrides, {
  Organizer? organizer,
}) async {
  final container = ProviderContainer.test(overrides: overrides);
  final steps = hostTodaySetupProvider(
    OrganizerTabRequest(
      organizer: organizer ?? setupOrganizer(),
      uid: setupHostUid,
    ),
  );
  container.listen(steps, (_, _) {});
  await flushTestEventQueue();
  return (container, [for (final step in container.read(steps)) step.kind]);
}

void main() {
  test('a new owner is offered every step, people first', () async {
    final (_, steps) = await _steps(setupOverrides());
    expect(steps, [_people, _practice, _page]);
  });

  test(
    'a step that is done is not offered, and all done offers none',
    () async {
      final (_, noPeople) = await _steps(
        setupOverrides(people: () async => setupPeople(1)),
      );
      expect(noPeople, [_practice, _page]);

      final (_, noPractice) = await _steps(
        setupOverrides(practiced: () => Stream.value(true)),
      );
      expect(noPractice, [_people, _page]);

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

  test('a host is asked for the page only while they can do the next '
      'step', () async {
    // The area and a few words are still missing, which a host can add.
    final (_, words) = await _steps(
      setupOverrides(),
      organizer: setupOrganizer(
        owner: 'someone-else',
      ).copyWith(area: '', description: ''),
    );
    expect(words, [_people, _practice, _page]);

    // Everything is there, and only the owner turns it on.
    final (_, show) = await _steps(
      setupOverrides(),
      organizer: setupOrganizer(owner: 'someone-else').copyWith(
        area: 'Bandra West',
        description: 'Quizzes by the sea.',
        organizerPhotos: [
          UploadedPhoto.fromUpload(
            url: 'https://example.com/photo.jpg',
            storagePath: 'organizers/org-1/0.jpg',
            position: 0,
          ),
        ],
        profileImageUrl: 'https://example.com/logo.jpg',
      ),
    );
    expect(show, [_people, _practice]);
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
