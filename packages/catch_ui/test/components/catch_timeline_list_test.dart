import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _copy = CatchTimelineListCopy(done: 'Done', current: 'Now', next: 'Next');

const _steps = [
  CatchSectionStep(
    title: 'Your page went live',
    subtitle: 'Hidden from search',
    meta: 'Thu 31 Oct',
    status: CatchSectionStepStatus.done,
  ),
  CatchSectionStep(
    title: 'You asked to claim it',
    meta: 'Today',
    status: CatchSectionStepStatus.current,
    tone: CatchSectionStepTone.warning,
  ),
  CatchSectionStep(title: 'Run your page', status: CatchSectionStepStatus.next),
];

Widget _app(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(body: child),
);

void main() {
  testWidgets('steps show their text and join with one line fewer', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(const CatchTimelineList(steps: _steps, copy: _copy)),
    );
    expect(find.text('Your page went live'), findsOneWidget);
    expect(find.text('Hidden from search'), findsOneWidget);
    expect(find.text('Thu 31 Oct'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('catch-index-row-timeline-line')),
      findsNWidgets(_steps.length - 1),
    );
  });

  testWidgets('a screen reader hears where each step stands', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(const CatchTimelineList(steps: _steps, copy: _copy)),
    );
    expect(find.bySemanticsLabel(RegExp('^Done: Your page')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Now: You asked')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Next: Run your')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a plan still being made says no status', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(const CatchTimelineList(steps: _steps)));
    expect(find.bySemanticsLabel(RegExp('^Your page')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Done')), findsNothing);
    handle.dispose();
  });

  testWidgets('a step with a tap opens, and says its time out loud', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final opened = <String>[];
    await tester.pumpWidget(
      _app(
        CatchTimelineList(
          copy: _copy,
          steps: [
            CatchSectionStep(
              time: '7:30',
              title: 'Doors and hellos',
              status: CatchSectionStepStatus.done,
              onTap: () => opened.add('doors'),
            ),
            const CatchSectionStep(
              time: '8:00',
              title: 'Quiz rounds',
              status: CatchSectionStepStatus.current,
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Doors and hellos'));
    await tester.tap(find.text('Quiz rounds'));
    expect(opened, ['doors']);
    expect(find.byIcon(CatchIcons.disclosure), findsOneWidget);
    expect(find.bySemanticsLabel('Now: Quiz rounds, 8:00'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Quiz rounds')).dx,
      tester.getTopLeft(find.text('Doors and hellos')).dx,
    );
    handle.dispose();
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('all its steps share one box, on Android too', (tester) async {
    for (final list in const [
      CatchTimelineList(steps: _steps, copy: _copy),
      CatchSection(
        children: [CatchTimelineList(steps: _steps, copy: _copy)],
      ),
    ]) {
      await tester.pumpWidget(_app(list));
      expect(find.byType(CatchSectionSurface), findsOneWidget);
    }
  }, variant: TargetPlatformVariant.mobile());
}
