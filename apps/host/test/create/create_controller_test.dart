import 'dart:convert';

import 'package:catch_events/data/manager_event_setup_defaults_view.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/data/read_models/host_event_setup_default_view_reads.dart';
import 'package:catch_events/domain/event_draft.dart';
import 'package:catch_host_app/create/create_controller.dart';
import 'package:catch_host_app/create/create_draft_values.dart';
import 'package:catch_host_app/create/create_event_draft_controller.dart';
import 'package:catch_host_app/create/create_flow_state.dart';
import 'package:catch_host_app/create/create_plan_body.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Records the draft and the create command; the command fails, so the
/// flow keeps its exact request for a retry.
class _FakeCommands extends CreateEventDraftController {
  final saved = <EventDraft>[];
  final creates = <({String requestId, PrivateEventBasics basics})>[];

  @override
  Future<EventDraft?> saveDraft(EventDraft draft) async {
    saved.add(draft);
    return draft;
  }

  @override
  Future<PrivateEventCreateReceipt> createPrivateEvent({
    required String organizerId,
    required String requestId,
    required PrivateEventBasics basics,
  }) async {
    creates.add((requestId: requestId, basics: basics));
    throw StateError('offline');
  }
}

class _NoDefaults extends HostEventSetupDefaultViewReads {
  _NoDefaults() : super(FakeFirebaseFirestore());

  @override
  Stream<ManagerEventSetupDefaultsView> watch(String organizerId) =>
      Stream.error(StateError('no defaults view'));
}

void main() {
  late _FakeCommands commands;
  late ProviderContainer container;
  late CreateFlowArgs args;

  CreateController controller() =>
      container.read(createControllerProvider(args).notifier);
  CreateFlowState state() => container.read(createControllerProvider(args));

  setUp(() {
    commands = _FakeCommands();
    container = ProviderContainer(
      overrides: [
        createEventDraftControllerProvider.overrideWith(() => commands),
        hostEventSetupDefaultViewReadsProvider.overrideWithValue(_NoDefaults()),
      ],
    );
    addTearDown(container.dispose);
    args = CreateFlowArgs(
      organizer: buildOrganizer(
        locationCityId: 'in-mh-mumbai',
        locationMarketId: 'in-mh-mumbai',
      ),
      userId: 'host-1',
      now: DateTime(2026, 11),
    );
    container.listen(createControllerProvider(args), (_, _) {});
  });

  test('a new flow starts on the basics with an empty draft', () {
    expect(state().step, CreateStep.basics);
    expect(state().eventId, isNull);
    expect(state().draft.organizerId, 'club-1');
  });

  test('the basics need a name and a format before moving on', () async {
    await controller().next();
    expect(state().step, CreateStep.basics);
    expect(state().problems, {CreateProblem.name, CreateProblem.format});

    controller()
      ..edit((draft) => draft.copyWith(name: 'Tuesday Trivia Night'))
      ..setFormat(CreateFormat.quiz);
    expect(state().problems, isEmpty);
    expect(state().draft.activityKind, 'pubQuiz');
    await controller().next();
    expect(state().step, CreateStep.when);
    expect(commands.creates, isEmpty);
  });

  test('a new way of running it, or another format, clears the result', () {
    controller()
      ..setFormat(CreateFormat.other)
      ..edit(
        (draft) => draft.copyWith(
          customActivityLabel: 'Relay night',
          unitOutcome: 'rank',
        ),
      )
      ..setRunStyle(EventInteractionModel.openFormat);
    expect(state().draft.unitOutcome, 'rank');
    controller().setRunStyle(EventInteractionModel.teamRotations);
    expect(state().draft.interactionModel, 'teamRotations');
    expect(state().draft.customActivityLabel, 'Relay night');
    expect(state().draft.unitOutcome, isNull);
    controller().setFormat(CreateFormat.quiz);
    expect(state().draft.customActivityLabel, isNull);
  });

  test('the end crosses midnight as a duration', () {
    controller()
      ..setStart(22, 0)
      ..setEnd(1, 30);
    expect(state().draft.durationMinutes, 210);
  });

  test('a longer event keeps its days when its end time changes', () {
    controller().setStart(10, 0);
    int? to(int endHour, int current) => createDurationTo(
      state().draft.copyWith(durationMinutes: current),
      endHour,
      0,
    );
    const day = Duration.minutesPerDay;
    expect(to(20, 120), 10 * 60);
    expect(to(10, 120), day);
    // Saturday 10 AM to Sunday 5 PM, moved to 7 PM, then to 9 AM.
    expect(to(19, day + 7 * 60), day + 9 * 60);
    expect(to(9, day), day - 60);
    // Never past three days.
    expect(to(12, 3 * day), 2 * day + 2 * 60);
  });

  test('an event can end on another day, up to three days on', () {
    const day = Duration.minutesPerDay;
    controller()
      ..setDate(DateTime(2026, 10, 24))
      ..setStart(10, 0)
      ..setEnd(17, 0)
      // Clocks go back in between in some places; a day is still a day.
      ..setMultiDay(true);
    expect(state().draft.durationMinutes, day + 7 * 60);
    final ends = createEndDates(state().draft)!;
    // Never its own date or one before, nor one it would run too long to.
    expect(ends.first, DateTime(2026, 10, 25));
    expect(ends.now, DateTime(2026, 10, 25));
    expect(ends.last, DateTime(2026, 10, 26));
    controller()
      ..setEndDate(DateTime(2026, 10, 24))
      ..setEndDate(DateTime(2026, 10, 27));
    expect(state().draft.durationMinutes, day + 7 * 60);

    controller().setEndDate(ends.last);
    expect(state().draft.durationMinutes, 2 * day + 7 * 60);
    // Ending by the hour it starts leaves room for the third day.
    controller().setEnd(10, 0);
    expect(createEndDates(state().draft)!.last, DateTime(2026, 10, 27));
    controller().setEndDate(DateTime(2026, 10, 27));
    expect(state().draft.durationMinutes, 3 * day);
  });

  test('more than one day keeps its end date as the times change', () {
    const day = Duration.minutesPerDay;
    controller()
      ..setDate(DateTime(2026, 11, 7))
      ..setStart(19, 30)
      ..setEnd(22, 0);
    expect(state().multiDay, isFalse);
    controller().setMultiDay(true);
    expect(state().multiDay, isTrue);
    // Under a day long, and still on Sunday.
    controller().setEnd(9, 0);
    expect(state().draft.durationMinutes, 13 * 60 + 30);
    expect(state().multiDay, isTrue);
    controller().setEnd(20, 0);
    expect(state().draft.durationMinutes, day + 30);
    controller().setStart(10, 0);
    expect(createEndDates(state().draft)!.now, DateTime(2026, 11, 8));
    expect(state().draft.durationMinutes, day + 10 * 60);

    controller().setMultiDay(false);
    expect(state().multiDay, isFalse);
    expect(state().draft.durationMinutes, 10 * 60);
  });

  test('a late night is one day; a saved weekend opens as more', () {
    controller()
      ..setDate(DateTime(2026, 11, 7))
      ..setStart(21, 0)
      ..setEnd(2, 0);
    expect(state().multiDay, isFalse);
    // An end picked by mistake adds no day to the one picked after it.
    controller()
      ..setStart(20, 0)
      ..setEnd(12, 0)
      ..setEnd(23, 0);
    expect(state().draft.durationMinutes, 3 * 60);
    controller().edit((draft) => draft.copyWith(durationMinutes: 40 * 60));
    expect(state().multiDay, isTrue);
  });

  test('an event saved under a day long keeps the day it ends on', () {
    // As it opens: Friday 6 PM to Saturday 5 PM, and no answer given yet.
    controller().edit(
      (draft) => draft.copyWith(
        eventLocalDate: '2026-11-06',
        eventLocalStartTime: '18:00',
        durationMinutes: 23 * 60,
      ),
    );
    controller().setEnd(18, 30);
    expect(state().draft.durationMinutes, Duration.minutesPerDay + 30);
  });

  test('plan steps start where the one before ends', () {
    controller().useTemplate(
      createPlanTemplate(AppLocalizationsEn(), CreateFormat.quiz, 150),
    );
    final main = state().plan[1];
    controller().putStep(main.copyWith(durationMinutes: 60));
    expect([for (final step in state().plan) step.offsetMinutes], [0, 30, 90]);
    controller().removeStep('doors');
    expect([for (final step in state().plan) step.offsetMinutes], [0, 60]);
  });

  test(
    'the create command keeps its request id and body across a failure',
    () async {
      controller()
        ..edit((draft) => draft.copyWith(name: 'Tuesday Trivia Night'))
        ..setFormat(CreateFormat.quiz);
      await controller().next();
      await controller().next();
      expect(state().problems, {CreateProblem.date, CreateProblem.start});

      controller()
        ..setDate(DateTime(2026, 11, 3))
        ..setStart(19, 30);
      await controller().next();

      expect(commands.creates, hasLength(1));
      final sent = commands.creates.single;
      expect(sent.basics.name, 'Tuesday Trivia Night');
      expect(sent.basics.localDate, '2026-11-03');
      expect(sent.basics.localStartTime, '19:30');
      // The draft holding the exact request was stored before the call.
      final stored = commands.saved.single;
      expect(stored.eventCreateRequestId, sent.requestId);
      expect(
        stored.eventCreatePayloadSignature,
        jsonEncode(sent.basics.toJson()),
      );
      expect(state().error, isA<StateError>());
      expect(state().step, CreateStep.when);
      expect(state().working, isFalse);

      await controller().next();
      expect(commands.creates, hasLength(2));
      expect(commands.creates.last.requestId, sent.requestId);
    },
  );

  test('a day that has gone by is flagged on the When step', () async {
    controller()
      ..edit((draft) => draft.copyWith(name: 'Tuesday Trivia Night'))
      ..setFormat(CreateFormat.quiz)
      ..goTo(CreateStep.when)
      ..setDate(DateTime(2026, 10, 31))
      ..setStart(19, 30);
    await controller().next();
    expect(state().problems, {CreateProblem.schedule});
    expect(commands.creates, isEmpty);

    controller().setDate(DateTime(2026, 11));
    await controller().next();
    expect(commands.creates, hasLength(1));
  });

  test('back walks the steps and stops on the first', () async {
    controller().goTo(CreateStep.tickets);
    expect(controller().back(), isTrue);
    expect(state().step, CreateStep.when);
    expect(controller().back(), isTrue);
    expect(controller().back(), isFalse);
  });
}
