import 'package:catch_consumer_app/companion/event_success_companion_screen.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/design_fixtures/event_success_companion_fixtures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final step in [0, 1]) {
    testWidgets('a quiz guest finds their team at step $step, though scores '
        'are still to come', (tester) async {
      tester.view.physicalSize = const Size(390, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final event = EventSuccessCompanionFixtures.quizEvent;
      final plan = EventSuccessPlan.defaultForEvent(
        event,
        now: event.startTime,
      ).copyWith(activeStepIndex: step);
      expect(plan.hasModule(EventSuccessModuleCatalog.liveReveal.id), isTrue);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: EventSuccessCompanionScreen(
              event: event,
              plan: plan,
              userProfile: EventSuccessCompanionFixtures.viewer,
              participation:
                  EventSuccessCompanionFixtures.attendedParticipation(
                    event: event,
                  ),
              wingmanRequestCandidates: const [],
              assignment: EventSuccessCompanionFixtures.quizTeamAssignment,
              assignmentPeerProfiles: EventSuccessCompanionFixtures.peers,
              now: event.startTime.add(const Duration(minutes: 20)),
              onSaveCompatibilityAnswers: (_) async {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Table 4 · Harbour Lights'), findsOneWidget);
    });
  }
}
