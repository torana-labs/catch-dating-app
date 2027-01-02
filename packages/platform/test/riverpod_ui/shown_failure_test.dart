import 'package:catch_platform/riverpod_ui/catch_notice_overlay.dart';
import 'package:catch_platform/riverpod_ui/failed_reads.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [piece] inside the app's frame, with a failed read that nothing has
/// put into words, and says whether the frame speaks up.
Future<bool> _frameSpeaks(
  WidgetTester tester,
  Widget? piece, {
  bool onScreen = true,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: AppTheme.light,
        home: CatchNoticeOverlay(
          child: TickerMode(
            enabled: onScreen,
            child: piece ?? const SizedBox.shrink(),
          ),
        ),
      ),
    ),
  );
  final container = ProviderScope.containerOf(
    tester.element(find.byType(CatchNoticeOverlay)),
  );
  container.read(unexplainedFailuresProvider.notifier).report([
    StateError('unavailable'),
  ]);
  await tester.pump();
  return container.read(frameSaysIncompleteProvider);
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
      actions: [CatchNoticeAction.reload(label: 'Try again', onPressed: () {})],
    ),
    'a list whose next page failed': CatchSection(
      more: CatchSectionMore(
        label: 'Try again',
        onPressed: () {},
        error: 'Couldn’t load more.',
      ),
      children: const [CatchText('Priya')],
    ),
  };
  for (final MapEntry(key: name, value: piece) in pieces.entries) {
    testWidgets('$name speaks for the frame until it goes', (tester) async {
      expect(await _frameSpeaks(tester, piece), isFalse);
      expect(await _frameSpeaks(tester, null), isTrue);
    });
  }

  testWidgets('a failure on another tab does not', (tester) async {
    final piece = pieces.values.first;
    expect(await _frameSpeaks(tester, piece), isFalse);
    expect(await _frameSpeaks(tester, piece, onScreen: false), isTrue);
    expect(await _frameSpeaks(tester, piece), isFalse);
  });

  testWidgets('a notice about something else does not', (tester) async {
    final notice = CatchNotice.inline(
      body: 'We couldn’t save this.',
      tone: CatchNoticeTone.danger,
      actions: [CatchNoticeAction(label: 'Save again', onPressed: () {})],
    );
    expect(await _frameSpeaks(tester, notice), isTrue);
  });
}
