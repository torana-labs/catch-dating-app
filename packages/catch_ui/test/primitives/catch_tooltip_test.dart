import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

Widget _host(Widget child, {CatchThemeMode theme = CatchThemeMode.day}) =>
    MaterialApp(
      home: CatchRoot(
        theme: theme,
        child: Center(child: child),
      ),
    );

Future<void> _open(WidgetTester tester) async {
  await tester.longPress(find.byKey(const ValueKey('anchor')));
  await pumpUiFor(tester, const Duration(milliseconds: 300));
}

void main() {
  testWidgets('a long press shows the message in an ink bubble', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const CatchTooltip(
          message: 'Rate 4 stars',
          child: SizedBox.square(key: ValueKey('anchor'), dimension: 44),
        ),
      ),
    );
    await _open(tester);

    expect(find.text('Rate 4 stars'), findsOneWidget);
    final context = tester.element(find.byType(CatchTooltip));
    final t = CatchTokens.of(context);
    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect((tooltip.decoration! as BoxDecoration).color, t.ink);
    expect(tooltip.textStyle!.color, t.surface);
    await pumpUiFor(tester, const Duration(seconds: 2));
  });

  testWidgets('the bubble inverts at night', (tester) async {
    await tester.pumpWidget(
      _host(
        theme: CatchThemeMode.night,
        const CatchTooltip(
          message: 'Rate 2 stars',
          child: SizedBox.square(key: ValueKey('anchor'), dimension: 44),
        ),
      ),
    );
    final night = CatchTokens.of(tester.element(find.byType(CatchTooltip)));
    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect((tooltip.decoration! as BoxDecoration).color, night.ink);
    expect(tooltip.textStyle!.color, night.surface);
  });

  testWidgets('the message is read aloud unless the child owns the label', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              container: true,
              child: const CatchTooltip(
                message: 'Rate 4 stars',
                child: SizedBox.square(dimension: 44),
              ),
            ),
            Semantics(
              container: true,
              child: const CatchTooltip(
                message: 'Edit review',
                mode: CatchTooltipMode.silent,
                child: SizedBox.square(dimension: 44),
              ),
            ),
          ],
        ),
      ),
    );

    final tooltips = find.byType(CatchTooltip);
    expect(tester.getSemantics(tooltips.first).tooltip, 'Rate 4 stars');
    expect(tester.getSemantics(tooltips.last).tooltip, isEmpty);
    handle.dispose();
  });

  testWidgets('an empty message draws the child alone', (tester) async {
    await tester.pumpWidget(
      _host(
        const CatchTooltip(
          message: '',
          child: SizedBox.square(key: ValueKey('anchor'), dimension: 44),
        ),
      ),
    );

    expect(find.byType(Tooltip), findsNothing);
    expect(find.byKey(const ValueKey('anchor')), findsOneWidget);
  });
}
