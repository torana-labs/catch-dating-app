import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

const _copy = CatchFrameworkErrorCopy(
  title: 'Something went wrong',
  message: 'Please go back or try again in a moment.',
  debugDetailsLabel: 'Developer details',
);

CatchFrameworkErrorState _fallback({bool showDebugDetails = false}) =>
    CatchFrameworkErrorState(
      copy: _copy,
      details: FlutterErrorDetails(exception: StateError('boom')),
      showDebugDetails: showDebugDetails,
    );

void main() {
  testWidgets('renders the canonical error content, not a card', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: CatchTheme.light, home: _fallback()),
    );

    expect(find.byType(CatchErrorState), findsOneWidget);
    expect(find.text('Something went wrong'), findsOneWidget);
    final shadowedBoxes = tester
        .widgetList<DecoratedBox>(find.byType(DecoratedBox))
        .where(
          (box) => switch (box.decoration) {
            BoxDecoration(:final boxShadow?) => boxShadow.isNotEmpty,
            _ => false,
          },
        );
    expect(shadowedBoxes, isEmpty);
    // The home route cannot pop, so there is no way back to offer.
    expect(find.byType(CatchErrorBackButton), findsNothing);
  });

  testWidgets('paints even when the failure sits above the app', (
    tester,
  ) async {
    // No MaterialApp: no theme extension, Directionality, localizations or
    // navigator. ErrorWidget.builder can be asked to fill such a slot.
    await tester.pumpWidget(_fallback(showDebugDetails: true));

    expect(tester.takeException(), isNull);
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('Developer details'), findsOneWidget);
    expect(find.byType(CatchErrorBackButton), findsNothing);
  });

  testWidgets('lays out in an unbounded slot', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: ListView(children: [_fallback()]),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Something went wrong'), findsOneWidget);
  });

  testWidgets('Back pops the route that failed to build', (tester) async {
    final navigatorKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        theme: CatchTheme.light,
        home: const Text('Previous screen'),
      ),
    );
    navigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => _fallback()),
    );
    await pumpUi(tester);

    expect(find.byType(CatchErrorBackButton), findsOneWidget);
    await tester.tap(find.text('Back'));
    await pumpUi(tester);

    expect(find.byType(CatchFrameworkErrorState), findsNothing);
    expect(find.text('Previous screen'), findsOneWidget);
  });

  testWidgets('Back falls through to the root navigator', (tester) async {
    final rootKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: rootKey,
        theme: CatchTheme.light,
        home: const Text('Root screen'),
      ),
    );
    // A nested navigator with a single page cannot pop; the root one can.
    rootKey.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Navigator(
          onGenerateRoute: (_) =>
              MaterialPageRoute<void>(builder: (_) => _fallback()),
        ),
      ),
    );
    await pumpUi(tester);

    await tester.tap(find.text('Back'));
    await pumpUi(tester);

    expect(find.text('Root screen'), findsOneWidget);
  });

  testWidgets('installed as ErrorWidget.builder, it replaces a failed build', (
    tester,
  ) async {
    final original = ErrorWidget.builder;
    ErrorWidget.builder = (details) => CatchFrameworkErrorState(
      copy: _copy,
      details: details,
      showDebugDetails: false,
    );
    try {
      await tester.pumpWidget(
        MaterialApp(theme: CatchTheme.light, home: const _Throws()),
      );

      expect(tester.takeException(), isA<StateError>());
      expect(find.byType(CatchErrorState), findsOneWidget);
    } finally {
      ErrorWidget.builder = original;
    }
  });
}

class _Throws extends StatelessWidget {
  const _Throws();

  @override
  Widget build(BuildContext context) => throw StateError('build failed');
}
