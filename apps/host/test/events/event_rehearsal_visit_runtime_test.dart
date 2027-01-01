import 'dart:async';
import 'dart:convert';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_host_app/events/rehearsal_practice_tools_screen.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_roster_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_membership_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_sweep_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_visit_form.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_practice_role_controller.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_practice_role_section.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_runtime_adapter.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:catch_live/domain/event_success_runtime.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/event_rehearsal/event_rehearsal_accountability_fixtures.dart';
import 'package:catch_test_support/repo_file.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(loadCatchTestFonts);
  test(
    'projection preserves recorded visits and never promotes messages into return proof',
    () {
      final before = practiceVisitSnapshot();
      final after = EventRehearsalBootstrap.fromCallableData(
        practiceVisitResult(practiceVisitChange()),
      );
      EventRehearsalRuntimeProjection project(EventRehearsalBootstrap value) =>
          buildEventRehearsalRuntimeProjection(
            value,
            practiceGuestLabel: 'Practice guest',
            latePracticeGuestLabel: 'Late guest',
          );
      final initial = project(before);
      final saved = project(after);
      expect(initial.accountabilityAttendees, hasLength(2));
      expect(
        initial.accountabilityAttendees.every(
          (a) => a.currentAccountabilityResolution == null,
        ),
        isTrue,
      );
      expect(
        saved.accountabilityAttendees.first.currentAccountabilityResolution,
        EventSuccessAccountabilityResolution.returned,
      );
      expect(
        saved.accountabilityAttendees[1].currentAccountabilityResolution,
        isNull,
      );
      expect(
        saved.accountabilityAttendees.first.checkedInAt,
        initial.accountabilityAttendees.first.checkedInAt,
      );
      expect(saved.roster.checkedInIds, initial.roster.checkedInIds);
      expect(
        saved.assignments.map((a) => a.toJson()),
        initial.assignments.map((a) => a.toJson()),
      );
    },
  );

  Future<void> mount(WidgetTester tester, _Repository repository) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(430, 1600);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          uidProvider.overrideWith((ref) => Stream.value('host-1')),
          eventRehearsalRepositoryProvider.overrideWith((ref) => repository),
          eventRehearsalProvider(repository.snapshot.session.id).overrideWith(
            (ref) => repository.watch(repository.snapshot.session.id),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: HostRehearsalPracticeToolsScreen(
            organizerId: repository.snapshot.session.organizerId,
            sessionId: repository.snapshot.session.id,
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
  }

  testWidgets(
    'practice tools open the shared visit action and record a return',
    (tester) async {
      final wire = practiceVisitBootstrap();
      final projection = buildEventRehearsalRuntimeProjection(
        EventRehearsalBootstrap.fromCallableData(wire),
        practiceGuestLabel: 'Practice guest',
        latePracticeGuestLabel: 'Late guest',
      );
      final steps = EventSuccessRuntime(
        plan: projection.plan,
        event: projection.event,
        now: practiceVisitSnapshot().session.virtualNow,
      ).runOfShowSteps;
      (wire['session']! as Map<String, Object?>)['activeStepIndex'] =
          steps.length - 1;
      final repository = _Repository(
        EventRehearsalBootstrap.fromCallableData(wire),
      );
      await mount(tester, repository);
      expect(find.byType(EventAssistanceSweepSection), findsOneWidget);
      final review = find.byKey(const ValueKey('sweep.guest.actor-01'));
      await tester.ensureVisible(review);
      await tester.pump();
      await tester.tap(review);
      await pumpFeatureUi(tester);
      expect(find.byType(EventAssistanceVisitForm), findsOneWidget);
      await tester.tap(find.text('They’re back'));
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Save'));
      await pumpFeatureUi(tester);
      expect(repository.writes, hasLength(1));
      final decision =
          repository.writes.single.command as RehearsalResolveAccountability;
      expect(decision.actorId, 'actor-01');
      expect(
        repository
            .snapshot
            .accountabilityReviews!
            .rows
            .first
            .evidence
            .disposition
            .name,
        'returned',
      );
      await tester.tap(find.text('Done'));
      await pumpFeatureUi(tester);
      expect(find.text('1 of 2 marked'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'practice tools open one guest group review without changing attendance',
    (tester) async {
      final fixture =
          jsonDecode(
                repoFile(
                  'packages/catch_test_support/lib/event_rehearsal/fixtures/staff_reviews.json',
                ).readAsStringSync(),
              )
              as Map;
      final repository = _Repository(
        EventRehearsalBootstrap.fromCallableData(fixture['manager']),
      );
      await mount(tester, repository);
      final selector = find.byType(EventAssistanceGroupRosterSection);
      expect(selector, findsOneWidget);
      final guestField = find.descendant(
        of: selector,
        matching: find.text('Guest'),
      );
      // Center the field. Opening it closes the open drawers above it, so the
      // page shortens; a field left at the top edge would open its menu off
      // screen.
      await Scrollable.ensureVisible(
        tester.element(guestField),
        alignment: 0.5,
      );
      await tester.pump();
      await tester.tap(guestField);
      await pumpFeatureUi(tester);
      final name = repository.snapshot.actors.first.displayName;
      await tester.tap(find.widgetWithText(CatchMenuRow<Object?>, name));
      await pumpFeatureUi(tester);
      final review = find.text('Change group');
      await tester.ensureVisible(review);
      await tester.pump();
      await tester.tap(review);
      await pumpFeatureUi(tester);
      final section = tester.widget<EventAssistanceMembershipForm>(
        find.byType(EventAssistanceMembershipForm),
      );
      expect(
        section.facts.accepted?.groupId,
        repository
            .snapshot
            .membershipReviews!
            .rows
            .first
            .facts
            .accepted
            ?.groupId,
      );
      expect(section.actorUid, 'host-1');
      expect(section.handoverReview, isNotNull);
      expect(repository.writes, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('selected expired practice duty opens read-only visit controls', (
    tester,
  ) async {
    final fixture =
        jsonDecode(
              repoFile(
                'packages/catch_test_support/lib/event_rehearsal/fixtures/staff_reviews.json',
              ).readAsStringSync(),
            )
            as Map;
    final repository =
        _Repository(
            EventRehearsalBootstrap.fromCallableData(fixture['manager']),
          )
          ..roleSnapshot = EventRehearsalBootstrap.fromCallableData(
            fixture['expired'],
          );
    await mount(tester, repository);
    await tester.ensureVisible(find.byType(EventRehearsalPracticeRoleSection));
    await tester.pump();
    await tester.tap(find.text('Host').hitTestable());
    await pumpFeatureUi(tester);
    await tester.tap(find.widgetWithText(CatchMenuRow<Object?>, 'sweep'));
    await pumpFeatureUi(tester);
    final roleContext = tester.element(
      find.byType(EventRehearsalPracticeRoleSection),
    );
    expect(
      ProviderScope.containerOf(roleContext).read(
        eventRehearsalPracticeRoleControllerProvider((
          sessionId: repository.snapshot.session.id,
          clockId: repository.snapshot.staffReview!.clockId,
        )),
      ),
      'practice-staff:sweep',
    );
    final review = find.byKey(const ValueKey('sweep.guest.actor-01'));
    await tester.ensureVisible(review);
    await tester.pump();
    await tester.tap(review);
    await pumpFeatureUi(tester);
    expect(repository.roleReads, ['practice-staff:sweep']);
    expect(
      find.text('Your job here doesn’t let you change this guest.'),
      findsOneWidget,
    );
    expect(find.text('They’re back'), findsNothing);
    expect(repository.writes, isEmpty);
    expect(tester.takeException(), isNull);
  });
}

/// Mirrors the host view listener: each command's result arrives on [watch].
class _Repository extends Fake implements EventRehearsalRepository {
  _Repository(this.snapshot);
  EventRehearsalBootstrap snapshot;
  final _published = StreamController<EventRehearsalBootstrap>.broadcast();
  @override
  Stream<EventRehearsalBootstrap> watch(String sessionId) async* {
    yield snapshot;
    yield* _published.stream;
  }

  EventRehearsalBootstrap? roleSnapshot;
  final roleReads = <String>[];
  final writes = <RehearsalAssistanceChange>[];
  @override
  Future<EventRehearsalBootstrap> fetch(String sessionId) async => snapshot;
  @override
  Future<EventRehearsalBootstrap> fetchPracticeRole({
    required String sessionId,
    required String practiceOperatorId,
    required String hostUid,
  }) async {
    roleReads.add(practiceOperatorId);
    return roleSnapshot!;
  }

  @override
  Future<EventRehearsalBootstrap> applyAssistance(
    RehearsalAssistanceChange change,
  ) async {
    writes.add(change);
    snapshot = EventRehearsalBootstrap.fromCallableData(
      practiceVisitResult(change),
    );
    _published.add(snapshot);
    return snapshot;
  }
}
