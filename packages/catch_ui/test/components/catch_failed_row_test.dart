import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a section that failed says so to the frame above it', (
    tester,
  ) async {
    var told = 0;
    var retried = 0;
    Widget page(Widget section) => MaterialApp(
      home: NotificationListener<CatchFailureShownNotification>(
        onNotification: (_) {
          told++;
          return true;
        },
        child: CatchRoot(
          child: CatchScreen(body: CatchPageBody.screen(child: section)),
        ),
      ),
    );

    await tester.pumpWidget(page(const CatchSection.loading(title: 'People')));
    await tester.pump();
    expect(told, 0);

    CatchSection failed() => CatchSection.failed(
      title: 'People',
      message: 'We couldn’t load people',
      retryLabel: 'Try again',
      onRetry: () => retried++,
    );
    await tester.pumpWidget(page(failed()));
    await tester.pump();
    expect(told, 1);
    await tester.tap(find.text('Try again'));
    expect(retried, 1);

    // Failing again is a new failure, so it says so again.
    await tester.pumpWidget(page(failed()));
    await tester.pump();
    expect(told, 2);
  });
}
