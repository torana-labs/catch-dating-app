import 'package:catch_pages/celebration/celebration_effects_controller.dart';
import 'package:catch_pages/inbox/match_celebration_dialog.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/public_profile_repository.dart';
import 'package:catch_profiles/data/user_profile_repository.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('renders full-screen match celebration actions', (tester) async {
    final profile = buildPublicProfile(uid: 'runner-2', name: 'Taylor');
    final effects = _FakeCelebrationEffectsController();
    var sendPressed = 0;
    var keepSwipingPressed = 0;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          watchPublicProfileProvider(
            'runner-2',
          ).overrideWith((ref) => Stream.value(profile)),
          watchUserProfileProvider.overrideWith(
            (ref) => Stream.value(buildUser(name: 'Asha Rao')),
          ),
          celebrationEffectsControllerProvider.overrideWithValue(effects),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: MatchCelebrationDialog(
            otherUid: 'runner-2',
            onSendMessage: () => sendPressed++,
            onKeepSwiping: () => keepSwipingPressed++,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(effects.playedKinds, [CelebrationMomentKind.match]);
    // The news is told once, over both faces.
    expect(find.byType(CatchAvatar), findsNWidgets(2));
    expect(find.text('You picked each other'), findsOneWidget);
    expect(
      find.text('You and Taylor both want to stay in touch.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Send a message'));
    await tester.tap(find.text('Send a message'));
    await tester.pump();
    await tester.ensureVisible(find.text('Not now'));
    await tester.tap(find.text('Not now'));
    await tester.pump();

    expect(sendPressed, 1);
    expect(keepSwipingPressed, 1);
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
