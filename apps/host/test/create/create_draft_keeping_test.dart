import 'package:catch_events/data/manager_event_setup_defaults_view.dart';
import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_controller.dart';
import 'package:catch_host_app/create/create_draft_keeping.dart';
import 'package:catch_host_app/create/create_event_draft_controller.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The phone's drafts, which can stop taking any.
class _Phone {
  final kept = <EventDraft>[];
  final deleted = <String>[];
  bool full = false;
}

class _Drafts extends CreateEventDraftController {
  _Drafts(this._phone);

  final _Phone _phone;

  @override
  Future<EventDraft?> saveDraft(EventDraft draft) async {
    if (_phone.full) throw StateError('no room');
    _phone.kept.add(draft);
    return draft;
  }

  @override
  Future<void> deleteDraft({
    required String organizerId,
    required String draftId,
  }) async => _phone.deleted.add(draftId);
}

class _NoDefaults extends HostEventSetupDefaultViewReads {
  _NoDefaults() : super(FakeFirebaseFirestore());

  @override
  Stream<ManagerEventSetupDefaultsView> watch(String organizerId) =>
      Stream.error(StateError('no defaults view'));
}

void main() {
  late _Phone phone;
  late CreateController flow;
  late CreateFlowState Function() state;

  void open([EventDraft? draft]) {
    phone = _Phone();
    final container = ProviderContainer(
      overrides: [
        createEventDraftControllerProvider.overrideWith(() => _Drafts(phone)),
        hostEventSetupDefaultViewReadsProvider.overrideWithValue(_NoDefaults()),
      ],
    );
    addTearDown(container.dispose);
    final args = CreateFlowArgs(
      organizer: buildOrganizer(),
      userId: 'host-1',
      now: DateTime(2026, 11, 27),
      initialDraft: draft,
    );
    final provider = createControllerProvider(args);
    container.listen(provider, (_, _) {});
    flow = container.read(provider.notifier);
    state = () => container.read(provider);
  }

  Future<void> pause() => Future<void>.delayed(
    CatchMotion.searchDebounce + const Duration(milliseconds: 60),
  );

  test('what the host types is kept once they pause, with its step', () async {
    open();
    flow
      ..edit((draft) => draft.copyWith(name: 'Tuesday'))
      ..edit((draft) => draft.copyWith(name: 'Tuesday Trivia Night'));
    expect(phone.kept, isEmpty);
    await pause();

    final kept = phone.kept.single;
    expect(kept.name, 'Tuesday Trivia Night');
    expect(kept.unsentSteps, contains('basics'));
    expect(kept.onlyOnPhone, isTrue);
  });

  test('opening and closing Create keeps nothing', () async {
    open();
    await pause();
    expect(await flow.keepForLater(), CreateLeaving.nothing);
    expect(phone.kept, isEmpty);
  });

  test('leaving keeps the last change without waiting for the pause', () async {
    open();
    flow
      ..edit((draft) => draft.copyWith(name: 'Tuesday Trivia Night'))
      ..setWaitlist(false)
      ..setApproveEach(true)
      ..setPlanVisible(false)
      ..setRepeatWeekly(true);
    expect(await flow.keepForLater(), CreateLeaving.saved);
    await pause();

    final kept = phone.kept.single;
    expect(kept.waitlistEnabled, isFalse);
    expect(kept.approveEach, isTrue);
    expect(kept.planVisible, isFalse);
    expect(kept.repeatWeekly, isTrue);

    open(kept);
    expect(state().waitlist, isFalse);
    expect(state().approveEach, isTrue);
    expect(state().planVisible, isFalse);
    expect(state().repeatWeekly, isTrue);
  });

  test('a phone that cannot keep the draft says so on leaving', () async {
    open();
    phone.full = true;
    flow.edit((draft) => draft.copyWith(name: 'Tuesday Trivia Night'));
    await pause();
    expect(state().error, isNull);
    expect(await flow.keepForLater(), CreateLeaving.failed);
    expect(state().savingDraft, isFalse);

    phone.full = false;
    expect(await flow.keepForLater(), CreateLeaving.saved);
  });

  test('a deleted draft is not kept again', () async {
    open();
    flow.edit((draft) => draft.copyWith(name: 'Tuesday Trivia Night'));
    await flow.dropDraft();
    flow.edit((draft) => draft.copyWith(name: 'Another'));
    await pause();
    expect(phone.kept, isEmpty);
    expect(phone.deleted, [state().draft.id]);
  });

  test('a reopened draft starts on what is left, and Back returns', () {
    open(
      EventDraft(
        id: 'draft-1',
        organizerId: 'club-1',
        savedAt: DateTime(2026, 11, 26),
        name: 'Tuesday Trivia Night',
        activityKind: 'pubQuiz',
      ),
    );
    expect(state().showsWhatsLeft, isTrue);
    expect(state().step, CreateStep.when);

    flow.openNeed(CreateProblem.date);
    expect(state().showsWhatsLeft, isFalse);
    expect(state().problems, {CreateProblem.date});
    expect(flow.back(), isTrue);
    expect(state().showsWhatsLeft, isTrue);
    // From there Back closes.
    expect(flow.back(), isFalse);
  });
}
