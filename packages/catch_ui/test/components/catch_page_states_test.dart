import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _size = Size(393, 852);

Future<void> _pump(WidgetTester tester, Widget body) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = _size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(size: _size, disableAnimations: true),
        child: CatchRoot(
          theme: CatchThemeMode.day,
          child: CatchScreen.fixed(
            topBar: const CatchTopBar(
              variant: CatchTopBarVariant.tool,
              title: 'Chats',
            ),
            body: body,
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('empty, failed and status pages share one shape', (tester) async {
    final empty = CatchEmptyState.because(
      CatchEmptyReason.firstUse(
        title: 'Same title',
        message: 'Same message.',
        action: CatchEmptyAction(label: 'Go', onPressed: () {}),
      ),
      icon: CatchIcons.offline,
    );
    final failed = CatchErrorState(
      title: 'Same title',
      message: 'Same message.',
      onRetry: () {},
      retryLabel: 'Go',
    );
    final status = CatchStatusState(
      icon: CatchIcons.offline,
      title: 'Same title',
      message: 'Same message.',
      action: CatchEmptyAction(label: 'Go', onPressed: () {}),
    );
    final rects = <List<Rect>>[];
    for (final state in [empty, failed, status]) {
      await _pump(tester, CatchPageBody.screen(child: state));
      rects.add([
        tester.getRect(find.byIcon(CatchIcons.offline)),
        tester.getRect(find.text('Same title')),
        tester.getRect(find.text('Same message.')),
        tester.getRect(find.byType(CatchButton)),
      ]);
      expect(
        tester.widget<CatchButton>(find.byType(CatchButton)).variant,
        CatchButtonVariant.secondary,
      );
    }
    expect(rects[1], rects[0]);
    expect(rects[2], rects[0]);
  });

  testWidgets('one part that failed is a row with the retry at its end', (
    tester,
  ) async {
    var retries = 0;
    await _pump(
      tester,
      CatchPageBody.screen(
        children: [
          CatchSection.failed(
            title: 'Helpers',
            message: 'We couldn’t load your helpers',
            retryLabel: 'Retry',
            onRetry: () => retries++,
          ),
          CatchErrorState(
            title: 'We couldn’t load photos',
            onRetry: () => retries++,
            retryLabel: 'Try again',
            mode: CatchErrorStateMode.inline,
          ),
        ],
      ),
    );
    expect(find.text('Helpers'), findsOneWidget);
    expect(find.byType(CatchIndexRow), findsNWidgets(2));
    expect(find.byIcon(CatchIcons.offline), findsNothing);
    await tester.tap(find.text('Retry'));
    await tester.tap(find.text('Try again'));
    expect(retries, 2);
  });

  testWidgets('a long retry label moves under the row', (tester) async {
    var retries = 0;
    await _pump(
      tester,
      CatchPageBody.screen(
        children: [
          CatchErrorState(
            title: 'We couldn’t load photos',
            onRetry: () => retries++,
            retryLabel: 'Load the photos again',
            mode: CatchErrorStateMode.inline,
          ),
        ],
      ),
    );
    await tester.tap(find.text('Load the photos again'));
    expect(retries, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a section keeps its heading while its rows load', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchPageBody.screen(
        children: [CatchSection.loading(title: 'Helpers', rows: 3)],
      ),
    );
    expect(find.text('Helpers'), findsOneWidget);
    expect(find.byType(CatchIndexRow), findsNWidgets(3));
    expect(find.byType(CatchLoadingIndicator), findsNothing);
    // Sample words are paint, never read out.
    expect(
      find.bySemanticsLabel(RegExp(CatchSkeleton.sampleRecordTitle)),
      findsNothing,
    );
  });

  for (final shape in CatchSkeletonBlock.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('the $shape outline fits a phone at $scale text', (
        tester,
      ) async {
        await _pump(
          tester,
          Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(scale)),
              child: CatchPageBody.screen(child: CatchSkeleton.page(shape)),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(CatchLoadingIndicator), findsNothing);
      });
    }
  }
}
