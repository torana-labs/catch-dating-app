import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/onboarding/create_organizer_draft_controller.dart';
import 'package:catch_organizers/data/organizer_draft_repository.dart';
import 'package:catch_organizers/domain/organizer_draft.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late _Drafts drafts;
  late CreateOrganizerDraftController controller;

  setUp(() async {
    drafts = _Drafts();
    final container = ProviderContainer(
      overrides: [
        uidProvider.overrideWith((ref) => Stream.value('host-1')),
        organizerDraftRepositoryProvider.overrideWithValue(drafts),
      ],
    );
    addTearDown(container.dispose);
    container.listen(uidProvider, (_, _) {});
    container.listen(createOrganizerDraftControllerProvider, (_, _) {});
    await container.read(uidProvider.future);
    controller = container.read(
      createOrganizerDraftControllerProvider.notifier,
    );
  });

  test('what was typed during a save is saved after it', () async {
    final first = controller.saveDraft(_draft('Sunday'));
    final second = controller.saveDraft(_draft('Sunday Runners'));
    await flushTestEventQueue();
    expect(drafts.done, isEmpty);

    drafts.gate.complete();
    expect((await first)?.name, 'Sunday');
    expect((await second)?.name, 'Sunday Runners');
    expect(drafts.done, ['Sunday', 'Sunday Runners']);
  });

  test('a draft deleted while it is saved stays deleted', () async {
    final saving = controller.saveDraft(_draft('Sunday Runners'));
    final deleting = controller.deleteDraft();
    await flushTestEventQueue();
    drafts.gate.complete();
    await Future.wait([saving, deleting]);
    expect(drafts.done, ['Sunday Runners', 'deleted']);
  });
}

OrganizerDraft _draft(String name) =>
    OrganizerDraft(savedAt: DateTime(2027), name: name);

class _Drafts extends Fake implements OrganizerDraftRepository {
  /// Holds every save until the test lets it go.
  final gate = Completer<void>();
  final done = <String?>[];

  @override
  Future<void> saveDraft({
    required String userId,
    required OrganizerDraft draft,
  }) async {
    await gate.future;
    done.add(draft.name);
  }

  @override
  Future<void> deleteDraft({required String userId}) async =>
      done.add('deleted');
}
