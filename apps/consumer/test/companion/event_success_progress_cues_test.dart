import 'package:catch_consumer_app/companion/event_success_progress_status.dart';
import 'package:catch_consumer_app/companion/reveal/event_success_countdown_stepper.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'progress cue state resolves complete, current, and future positions',
    () {
      expect(
        EventSuccessProgressStatus.fromPosition(index: 0, currentIndex: 1),
        EventSuccessProgressStatus.complete,
      );
      expect(
        EventSuccessProgressStatus.fromPosition(index: 1, currentIndex: 1),
        EventSuccessProgressStatus.current,
      );
      expect(
        EventSuccessProgressStatus.fromPosition(index: 2, currentIndex: 1),
        EventSuccessProgressStatus.future,
      );
    },
  );

  testWidgets('countdown rail owns rendering for ordered progress items', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: EventSuccessCountdownStepper(
            items: [
              (label: 'Hold', icon: CatchIcons.tap),
              (label: 'Watch', icon: CatchIcons.show),
              (label: 'Move', icon: CatchIcons.instant),
            ],
            currentIndex: 1,
          ),
        ),
      ),
    );

    expect(find.text('Hold'), findsOneWidget);
    expect(find.text('Watch'), findsOneWidget);
    expect(find.text('Move'), findsOneWidget);
    expect(find.byIcon(CatchIcons.success), findsOneWidget);
    expect(find.byIcon(CatchIcons.tap), findsNothing);

    final badges = tester.widgetList<CatchBadge>(find.byType(CatchBadge));
    expect(badges.map((badge) => (badge.tone, badge.emphasis)), [
      (CatchBadgeTone.success, CatchBadgeEmphasis.soft),
      (CatchBadgeTone.neutral, CatchBadgeEmphasis.solid),
      (CatchBadgeTone.neutral, CatchBadgeEmphasis.outline),
    ]);
  });
}
