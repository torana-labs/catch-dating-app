import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_host_app/events/rehearsal_late_join_form.dart';
import 'package:catch_host_app/events/rehearsal_late_join_section.dart';
import 'package:catch_host_app/events/rehearsal_late_join_sheet.dart';
import 'package:catch_host_app/events/rehearsal_late_join_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_assistance_late_join_template.dart';
import 'package:catch_live/domain/event_assistance_runtime_configuration.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_assistance_fixtures.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_movement_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/events/rehearsal_late_join_fixtures.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  group('late joiner choices', () {
    test('a started, running rehearsal with movement takes commands', () {
      expect(hostRehearsalLateJoinOpen(lateJoinSnapshot('departed')), isTrue);
      expect(hostRehearsalLateJoinOpen(practiceSnapshot()), isFalse);
    });

    test('a guest without a recipe starts from the group rule', () {
      final snapshot = lateJoinSnapshot('departed');
      final choices = HostRehearsalLateJoinChoices.initial(
        snapshot,
        snapshot.actors.first,
      );
      expect(choices.groupId, 'event:whole');
      expect(choices.mode, HostRehearsalLateJoinMode.automatic);
      expect(choices.outcomes, isNotEmpty);
      final movement = snapshot.movementReview!;
      expect(
        choices.joiningPoint(movement)?.destination,
        isIn(movement.destinations),
      );
      final draft = choices.draft(snapshot, movement, 'actor-01')!;
      expect(
        draft.rules.unanswered,
        LateJoinUnansweredRule.keepUnknownUntilCutoff,
      );
      expect(draft.routes, platformMessageRoutes);
      expect(draft.setting, isA<AssistanceTemplateEnabled>());
    });

    test('later places and the mode reach the publication recipe', () {
      final snapshot = lateJoinSnapshot('departed');
      final movement = snapshot.movementReview!;
      final ids = [for (final d in movement.destinations) d.alternativeId];
      final choices =
          HostRehearsalLateJoinChoices.initial(
            snapshot,
            snapshot.actors.first,
          ).copyWith(
            laterPointIds: {ids[1], ids[2]},
            laterLabels: {ids[1]: '  First stop  ', ids[2]: ' '},
            mode: HostRehearsalLateJoinMode.prepare,
          );
      final draft = choices.draft(snapshot, movement, 'actor-01')!;
      expect(draft.laterChoices.map((c) => c.point.destination.alternativeId), [
        ids[1],
        ids[2],
      ]);
      // A custom label is trimmed; a blank one falls back to the place.
      expect(draft.laterChoices.map((c) => c.label), [
        'First stop',
        movement.destinations[2].label,
      ]);
      expect(
        (draft.setting! as AssistanceTemplateEnabled).authority,
        AssistanceTemplateAuthority.prepare,
      );
      // Another group has its own places.
      final moved = choices.copyWith(groupId: 'group-b');
      expect(moved.laterPointIds, isEmpty);
      expect(moved.laterLabels, isEmpty);
      expect(moved.joiningPointId, isNull);
    });

    test('a saved recipe prefills its mode, deadline and script', () {
      final wire = practiceBootstrap(
        actors: [
          {
            ...practiceActor(),
            'assistanceAutomation': practiceAutomation(status: 'paused'),
          },
        ],
      );
      final snapshot = EventRehearsalBootstrap.fromCallableData(wire);
      final actor = snapshot.actors.single;
      final choices = HostRehearsalLateJoinChoices.initial(snapshot, actor);
      expect(choices.outcomes, hasLength(2));
      expect(
        hostRehearsalLateJoinStatus(actor),
        HostRehearsalLateJoinStatus.paused,
      );
      // No settings review: only the host reads one, so no recipe builds.
      expect(
        choices.draft(snapshot, movementReview('departed'), 'actor-01'),
        isNull,
      );
    });
  });

  group('late joiner form', () {
    Future<void> pump(
      WidgetTester tester,
      HostRehearsalLateJoinForm form,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 2400);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CatchRoot(
            child: Scaffold(
              body: Builder(
                builder: (context) => CatchSheet.sections(
                  form.sections(context),
                  title: 'Asha',
                  action: form.save(context),
                  primary: form.primary(context),
                ),
              ),
            ),
          ),
        ),
      );
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 50));
    }

    HostRehearsalLateJoinView view({
      HostRehearsalLateJoinPhase phase = HostRehearsalLateJoinPhase.editing,
      HostRehearsalLateJoinPreviewKind? kind =
          HostRehearsalLateJoinPreviewKind.confirmed,
      HostRehearsalLateJoinMode mode = HostRehearsalLateJoinMode.automatic,
      HostRehearsalLateJoinStatus status = HostRehearsalLateJoinStatus.none,
      Set<String> later = const <String>{},
      HostRehearsalLateJoinCommand? running,
      Object? pointsError,
    }) {
      final movement = movementReview('departed');
      return HostRehearsalLateJoinView(
        status: status,
        remainingOutcomes: status == HostRehearsalLateJoinStatus.none
            ? null
            : 2,
        latestText: 'Join us at Stop one.',
        latestReply: 'On my way',
        groups: movement.groups,
        groupId: movement.scope.groupId,
        points: pointsError == null ? movement.destinations : null,
        pointsError: pointsError,
        running: running,
        pointId: movement.destinations.first.alternativeId,
        laterPointIds: later,
        mode: mode,
        rules: practiceRules(),
        routes: const [AssistanceMessageRoute.catchEventSms],
        outcomes: const [
          RehearsalDeliveryConfirmed(RehearsalConfirmedDelivery.delivered),
        ],
        previewKind: kind,
        previewText: 'Join us at Practice venue.',
        phase: phase,
      );
    }

    testWidgets('choices and commands run their callbacks', (tester) async {
      final calls = <String>[];
      final movement = movementReview('departed');
      await pump(
        tester,
        HostRehearsalLateJoinForm(
          view: view(
            status: HostRehearsalLateJoinStatus.automatic,
            later: {movement.destinations[1].alternativeId},
          ),
          onGroup: (_) => calls.add('group'),
          onPoint: (id) => calls.add('point:$id'),
          onLater: (id) => calls.add('later:$id'),
          onLaterLabel: (id, label) => calls.add('label:$id:$label'),
          onMode: (mode) => calls.add('mode:${mode.name}'),
          onRules: () => calls.add('rules'),
          onChannels: () => calls.add('channels'),
          serverTime: 0,
          eventEnd: const Duration(hours: 1).inMilliseconds,
          onDeadline: (_) => calls.add('deadline'),
          onOutcomes: (o) => calls.add('outcomes:${o.length}'),
          onRetry: () => calls.add('retry'),
          onReload: () => calls.add('reload'),
          onPublish: () => calls.add('publish'),
          onSave: () => calls.add('save'),
          onPause: () => calls.add('pause'),
        ),
      );
      expect(find.text('2 tries left'), findsOneWidget);
      expect(
        find.text('Join us at Stop one.\nThey answered: On my way'),
        findsOneWidget,
      );
      expect(find.text('Join us at Practice venue.'), findsOneWidget);
      final second = movement.destinations[1].alternativeId;
      Future<void> tap(String key) async {
        final target = find.byKey(ValueKey<String>(key));
        await tester.ensureVisible(target);
        await tester.tap(target);
        await tester.pump();
      }

      Future<void> pick(String key, Object option) async {
        await tap(key);
        await pumpFeatureUi(tester);
        await tester.tap(find.byKey(ValueKey<Object?>(option)));
        await pumpFeatureUi(tester);
      }

      await pick('host-rehearsal-late-join-point', second);
      await tap('host-rehearsal-late-join-later-$second');
      final label = find.byKey(
        ValueKey<String>('host-rehearsal-late-join-label-$second'),
      );
      expect(
        find.text('Words on the button for Stop one (optional)'),
        findsOneWidget,
      );
      await tester.ensureVisible(label);
      await tester.enterText(
        find.descendant(of: label, matching: find.byType(EditableText)),
        'Stop 1',
      );
      await tester.pump();
      await pick(
        'host-rehearsal-late-join-mode',
        HostRehearsalLateJoinMode.observe,
      );
      await tap('host-rehearsal-late-join-rules');
      await tap('host-rehearsal-late-join-channels');
      await tap('host-rehearsal-late-join-deadline');
      await pumpFeatureUi(tester);
      await tester.tap(find.text('OK'));
      await pumpFeatureUi(tester);
      await tap('host-rehearsal-late-join-add-outcome');
      await tap('host-rehearsal-late-join-publish');
      await tester.tap(find.text('Save'));
      await tester.pump();
      await tap('host-rehearsal-late-join-status');
      expect(calls, [
        'point:$second',
        'later:$second',
        'label:$second:Stop 1',
        'mode:observe',
        'rules',
        'channels',
        'deadline',
        'outcomes:2',
        'publish',
        'save',
        'pause',
      ]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('publishing waits for a departure and for automatic help', (
      tester,
    ) async {
      var resumed = 0;
      await pump(
        tester,
        HostRehearsalLateJoinForm(
          view: view(
            kind: HostRehearsalLateJoinPreviewKind.awaitingDeparture,
            mode: HostRehearsalLateJoinMode.prepare,
            status: HostRehearsalLateJoinStatus.paused,
          ),
          onGroup: (_) {},
          onPoint: (_) {},
          onLater: (_) {},
          onLaterLabel: (_, _) {},
          onMode: (_) {},
          onRules: () {},
          onChannels: () {},
          serverTime: 0,
          eventEnd: 0,
          onDeadline: (_) {},
          onOutcomes: (_) {},
          onRetry: () {},
          onReload: () {},
          onResume: () => resumed++,
        ),
      );
      expect(find.textContaining('The group hasn’t left yet.'), findsOneWidget);
      expect(
        find.text('To send directions, first choose Send automatically.'),
        findsOneWidget,
      );
      final publish = tester.widget<CatchButton>(
        find.byKey(const ValueKey('host-rehearsal-late-join-publish')),
      );
      expect(publish.onPressed, isNull);
      expect(find.text('Paused · 2 tries left'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey('host-rehearsal-late-join-status')),
      );
      expect(resumed, 1);
    });

    testWidgets(
      'only the command on its way spins, and the others can be pressed',
      (tester) async {
        final calls = <String>[];
        await pump(
          tester,
          HostRehearsalLateJoinForm(
            view: view(
              phase: HostRehearsalLateJoinPhase.submitting,
              running: HostRehearsalLateJoinCommand.save,
              status: HostRehearsalLateJoinStatus.automatic,
            ),
            onGroup: (_) {},
            onPoint: (_) {},
            onLater: (_) {},
            onLaterLabel: (_, _) {},
            onMode: (_) {},
            onRules: () {},
            onChannels: () {},
            serverTime: 0,
            eventEnd: 0,
            onDeadline: (_) {},
            onOutcomes: (_) {},
            onRetry: () {},
            onReload: () {},
            onPublish: () => calls.add('publish'),
            onSave: () => calls.add('save'),
            onPause: () => calls.add('pause'),
          ),
        );
        final publish = find.byKey(
          const ValueKey('host-rehearsal-late-join-publish'),
        );
        expect(
          tester.widget<CatchButton>(publish).status,
          CatchButtonStatus.idle,
        );
        await tester.tap(publish);
        await tester.tap(
          find.byKey(const ValueKey('host-rehearsal-late-join-status')),
        );
        // The sheet takes them in turn.
        expect(calls, ['publish', 'pause']);
      },
    );

    testWidgets('places that did not load say so and can be read again', (
      tester,
    ) async {
      var reloaded = 0;
      await pump(
        tester,
        HostRehearsalLateJoinForm(
          view: view(pointsError: StateError('unavailable')),
          onGroup: (_) {},
          onPoint: (_) {},
          onLater: (_) {},
          onLaterLabel: (_, _) {},
          onMode: (_) {},
          onRules: () {},
          onChannels: () {},
          serverTime: 0,
          eventEnd: 0,
          onDeadline: (_) {},
          onOutcomes: (_) {},
          onRetry: () {},
          onReload: () => reloaded++,
        ),
      );
      expect(find.text('Still loading'), findsNothing);
      await tester.tap(find.text('Try again'));
      expect(reloaded, 1);
    });

    testWidgets('an unconfirmed command offers its retry, not new choices', (
      tester,
    ) async {
      var retried = 0;
      await pump(
        tester,
        HostRehearsalLateJoinForm(
          view: view(phase: HostRehearsalLateJoinPhase.retry),
          onGroup: (_) {},
          onPoint: (_) {},
          onLater: (_) {},
          onLaterLabel: (_, _) {},
          onMode: (_) {},
          onRules: () {},
          onChannels: () {},
          serverTime: 0,
          eventEnd: 0,
          onDeadline: (_) {},
          onOutcomes: (_) {},
          onRetry: () => retried++,
          onReload: () {},
          onPublish: () {},
        ),
      );
      expect(
        find.byKey(const ValueKey('host-rehearsal-late-join-publish')),
        findsNothing,
      );
      final retry = find.text('Check again');
      await tester.ensureVisible(retry);
      await tester.tap(retry);
      expect(retried, 1);
    });
  });

  group('late joiner section', () {
    testWidgets('lists made-up guests and opens one', (tester) async {
      final opened = <String>[];
      final wire = practiceBootstrap(
        actors: [
          {...practiceActor(), 'displayName': 'Asha'},
          {
            ...practiceActor(),
            'actorId': 'actor-02',
            'displayName': 'Bela',
            'assistanceAutomation': practiceAutomation(),
          },
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CatchRoot(
            child: Scaffold(
              body: HostRehearsalLateJoinSection(
                rehearsal: EventRehearsalBootstrap.fromCallableData(wire),
                onOpen: opened.add,
              ),
            ),
          ),
        ),
      );
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 50));
      expect(find.text('Late guests'), findsOneWidget);
      // A guest with automatic updates comes first.
      expect(
        tester.getTopLeft(find.text('Bela')).dy,
        lessThan(tester.getTopLeft(find.text('Asha')).dy),
      );
      expect(find.text('Automatic messages on · 2 tries left'), findsOneWidget);
      await tester.tap(find.text('Asha'));
      expect(opened, ['actor-01']);
    });
  });

  group('late joiner sheet', () {
    testWidgets('publishes directions through the assistance editor', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(430, 2600);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final repository = _Repository('departed');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            uidProvider.overrideWith((ref) => Stream.value('host-1')),
            eventRehearsalRepositoryProvider.overrideWith((ref) => repository),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            builder: (_, child) => CatchNoticeOverlay(child: child!),
            home: CatchRoot(
              child: Consumer(
                builder: (context, ref, _) => Scaffold(
                  body: TextButton(
                    onPressed: () => ref
                        .read(hostRehearsalLateJoinActionsProvider)
                        .open(
                          context,
                          sessionId: 'session-1',
                          actorId: 'actor-01',
                        ),
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      for (var i = 0; i < 10; i++) {
        await pumpFeatureUiFor(tester, const Duration(milliseconds: 50));
      }
      final publish = find.byKey(
        const ValueKey('host-rehearsal-late-join-publish'),
      );
      expect(publish, findsOneWidget);
      await tester.ensureVisible(publish);
      await tester.tap(publish);
      await pumpFeatureUiFor(tester, const Duration(milliseconds: 50));
      final change = repository.writes.single.change;
      expect(change.command, isA<RehearsalPublishInstruction>());
      expect(change.command.actorId, 'actor-01');
      repository.confirm(0);
      for (var i = 0; i < 6; i++) {
        await pumpFeatureUiFor(tester, const Duration(milliseconds: 50));
      }
      expect(
        find.text('Saved. These are the settings for this practice run.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}

/// Answers rehearsal reads from the late joiner fixture and holds each
/// assistance command until the test confirms it.
class _Repository extends Fake implements EventRehearsalRepository {
  _Repository(this.sample);
  final String sample;
  final writes =
      <
        ({
          RehearsalAssistanceChange change,
          Completer<EventRehearsalBootstrap> result,
        })
      >[];

  @override
  Future<EventRehearsalBootstrap> fetch(String sessionId) async =>
      lateJoinSnapshot(sample);

  @override
  Future<RehearsalMovementReview> fetchMovement({
    required EventRehearsalBootstrap snapshot,
    required RehearsalMovementSelection selection,
    required String actorUid,
  }) async => RehearsalMovementReview.fromJson(
    movementSample(sample)['review'],
    session: snapshot.session,
    actors: snapshot.actors,
    selection: selection,
    expectedActorUid: actorUid,
  );

  @override
  Future<EventRehearsalBootstrap> applyAssistance(
    RehearsalAssistanceChange change,
  ) {
    final result = Completer<EventRehearsalBootstrap>();
    writes.add((change: change, result: result));
    return result.future.then((value) {
      change.requireResult(value);
      return value;
    });
  }

  void confirm(int index) {
    final change = writes[index].change;
    final raw = movementBootstrap(sample)..remove('movementReview');
    movementObjectAt(raw, ['session']).addAll({
      'runtimeRevision': change.session.runtimeRevision + 1,
      'actionCount': change.session.actionCount + 1,
    });
    raw['actions'] = [practiceReceipt(change)];
    writes[index].result.complete(
      EventRehearsalBootstrap.fromCallableData(raw),
    );
  }
}
