import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _first = ValueKey<String>('first');

/// How far the first thing on a page sits below the top of its body.
Future<double> _top(
  WidgetTester tester, {
  required CatchRegister register,
  required bool tabs,
}) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  const body = CatchPageBody.screen(child: SizedBox(key: _first, height: 40));
  await tester.pumpWidget(
    MaterialApp(
      key: ValueKey<Object>((register, tabs)),
      theme: CatchTheme.light,
      home: CatchRoot(
        register: register,
        child: tabs
            ? CatchViewScreen<int>(
                topBar: const CatchTopBar(
                  variant: CatchTopBarVariant.tool,
                  title: 'People',
                ),
                label: 'Views',
                selected: 0,
                onSelected: (_) {},
                views: const [
                  CatchScreenView(value: 0, label: 'People', body: body),
                  CatchScreenView(value: 1, label: 'Forms', body: SizedBox()),
                ],
              )
            : const CatchScreen(
                topBar: CatchTopBar(
                  variant: CatchTopBarVariant.tool,
                  title: 'People',
                ),
                body: body,
              ),
      ),
    ),
  );
  await tester.pump();
  return tester.getTopLeft(find.byKey(_first)).dy -
      tester.getTopLeft(find.byType(CatchPageBody)).dy;
}

void main() {
  testWidgets('a Host page starts closer under tabs than under a bar', (
    tester,
  ) async {
    expect(
      await _top(tester, register: CatchRegister.quiet, tabs: false),
      CatchSpacing.s2,
    );
    expect(
      await _top(tester, register: CatchRegister.quiet, tabs: true),
      CatchSpacing.s1,
    );
  });

  testWidgets('a guest page keeps its own room at the top', (tester) async {
    for (final tabs in [false, true]) {
      expect(
        await _top(tester, register: CatchRegister.app, tabs: tabs),
        CatchSpacing.screenPt,
      );
    }
  });

  testWidgets('a lone message centers in the reading lane as on a full page', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final centers = <Offset>[];
    for (final lane in [CatchPageBodySize.full, CatchPageBodySize.reading]) {
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          home: CatchRoot(
            child: CatchScreen(
              body: CatchPageBody.screen(
                lane: lane,
                body: const SizedBox(key: _first, height: 40),
                children: const [SizedBox(height: 20)],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      centers.add(tester.getCenter(find.byKey(_first)));
    }
    expect(centers.last, centers.first);
    expect(centers.last.dy, greaterThan(300));
  });
}
