import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The app's frame: one status that repeats a shown failure, one that does
/// not, and a screen that clears them for its body, as `CatchScreen` does.
Widget _frame(Widget? piece, {bool onScreen = true}) => MaterialApp(
  theme: CatchTheme.light,
  home: CatchBannerStatusScope(
    statuses: const [
      CatchBannerStatus(
        id: 'incomplete',
        label: 'Some of this didn’t load',
        message: 'Something may be missing.',
        icon: Icons.warning,
        color: Colors.orange,
        repeatsShownFailure: true,
      ),
      CatchBannerStatus(
        id: 'offline',
        label: 'Offline',
        message: 'Reconnect to refresh.',
        icon: Icons.wifi_off,
        color: Colors.orange,
      ),
    ],
    child: Column(
      children: [
        Builder(
          builder: (context) => Text(
            [for (final status in CatchBannerStatusScope.of(context)) status.id]
                .join(' '),
          ),
        ),
        Expanded(
          child: CatchBannerStatusScope(
            statuses: const [],
            child: TickerMode(
              enabled: onScreen,
              child: piece ?? const SizedBox.shrink(),
            ),
          ),
        ),
      ],
    ),
  ),
);

Future<void> _pump(WidgetTester tester, Widget frame) async {
  await tester.pumpWidget(frame);
  await tester.pump();
}

void main() {
  final pieces = {
    'an error state': CatchErrorState(
      title: 'Messages unavailable',
      message: 'Unable to load messages.',
      retryLabel: 'Try again',
      onRetry: () {},
    ),
    'a notice that reloads': CatchNotice.inline(
      body: 'We couldn’t load this.',
      action: CatchNoticeAction.reload(label: 'Try again', onPressed: () {}),
    ),
  };
  for (final MapEntry(key: name, value: piece) in pieces.entries) {
    testWidgets('$name holds back the status that repeats it', (tester) async {
      await _pump(tester, _frame(piece));
      expect(find.text('offline'), findsOneWidget);

      await _pump(tester, _frame(null));
      expect(find.text('incomplete offline'), findsOneWidget);
    });
  }

  testWidgets('a failure on another tab does not', (tester) async {
    final piece = pieces.values.first;
    await _pump(tester, _frame(piece, onScreen: false));
    expect(find.text('incomplete offline'), findsOneWidget);

    await _pump(tester, _frame(piece));
    expect(find.text('offline'), findsOneWidget);
  });

  testWidgets('a notice about something else does not', (tester) async {
    await _pump(
      tester,
      _frame(
        CatchNotice.inline(
          body: 'We couldn’t save this.',
          tone: CatchNoticeTone.danger,
          action: CatchNoticeAction(label: 'Save again', onPressed: () {}),
        ),
      ),
    );
    expect(find.text('incomplete offline'), findsOneWidget);
  });
}
