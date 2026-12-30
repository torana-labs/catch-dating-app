import 'package:catch_pages/celebration/celebration_effects_controller.dart';
import 'package:catch_pages/celebration/celebration_screen.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders celebration content and dispatches effects once', (
    tester,
  ) async {
    final effects = _FakeCelebrationEffectsController();
    var primaryPressed = 0;
    var secondaryPressed = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          celebrationEffectsControllerProvider.overrideWithValue(effects),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: CelebrationScreen(
            kind: CelebrationMomentKind.eventJoined,
            eyebrow: 'Booking confirmed',
            title: "You're in.",
            message: 'Your spot is confirmed.',
            details: [
              CelebrationDetail(
                icon: CatchIcons.location,
                label: 'Where',
                value: 'Carter Road',
              ),
            ],
            note: 'Arrive by the meeting time.',
            primaryAction: CelebrationAction(
              label: 'View event',
              onPressed: () => primaryPressed++,
            ),
            secondaryAction: CelebrationAction(
              label: 'Back to home',
              onPressed: () => secondaryPressed++,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(effects.playedKinds, [CelebrationMomentKind.eventJoined]);
    expect(find.text('Booking confirmed'), findsOneWidget);
    expect(find.text("You're in."), findsOneWidget);
    expect(find.text('Your spot is confirmed.'), findsOneWidget);
    expect(find.text('Where'), findsOneWidget);
    expect(find.text('Carter Road'), findsOneWidget);
    expect(find.text('Arrive by the meeting time.'), findsOneWidget);
    expect(find.byIcon(CatchIcons.check), findsOneWidget);
    expect(find.byIcon(CatchIcons.location), findsOneWidget);
    expect(find.byIcon(CatchIcons.instant), findsOneWidget);

    // The actions sit in the dock, so they stay on screen.
    await tester.tap(find.text('View event'));
    await tester.pump();
    await tester.tap(find.text('Back to home'));
    await tester.pump();

    expect(primaryPressed, 1);
    expect(secondaryPressed, 1);
    expect(effects.playedKinds, [CelebrationMomentKind.eventJoined]);
  });

  testWidgets('can suppress effects for deterministic surfaces', (
    tester,
  ) async {
    final effects = _FakeCelebrationEffectsController();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          celebrationEffectsControllerProvider.overrideWithValue(effects),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: CelebrationScreen(
            kind: CelebrationMomentKind.match,
            title: 'You picked each other.',
            message: 'You both want to stay in touch.',
            playEffects: false,
            primaryAction: CelebrationAction(
              label: 'Continue',
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(effects.playedKinds, isEmpty);
  });

  testWidgets('keeps long celebration content scrollable on short screens', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 520);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          celebrationEffectsControllerProvider.overrideWithValue(
            _FakeCelebrationEffectsController(),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: CelebrationScreen(
            kind: CelebrationMomentKind.eventJoined,
            eyebrow: 'Booking confirmed',
            title: "You're in.",
            message: 'Your spot is confirmed for a longer event name.',
            details: const [
              CelebrationDetail(label: 'When', value: 'Thursday evening'),
              CelebrationDetail(label: 'Where', value: 'Carter Road'),
              CelebrationDetail(label: 'Event', value: '8km · Easy'),
              CelebrationDetail(label: 'Paid', value: '₹299'),
            ],
            note: 'Arrive by the meeting time.',
            supplementalChildren: const [
              SizedBox(height: 120, child: Text('Calendar and directions')),
              SizedBox(height: 120, child: Text('Invite a friend')),
            ],
            primaryAction: CelebrationAction(
              label: 'View event',
              onPressed: () {},
            ),
            secondaryAction: CelebrationAction(
              label: 'Back to home',
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    // The dock keeps the actions on screen while the content scrolls.
    expect(find.text('Back to home').hitTestable(), findsOneWidget);
    await tester.dragUntilVisible(
      find.text('Invite a friend'),
      find.text("You're in."),
      const Offset(0, -220),
    );
    await tester.pump();
    expect(find.text('Invite a friend').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _FakeCelebrationEffectsController extends CelebrationEffectsController {
  _FakeCelebrationEffectsController();

  final List<CelebrationMomentKind> playedKinds = [];

  @override
  Future<void> play(CelebrationMomentKind kind) async {
    playedKinds.add(kind);
  }
}
