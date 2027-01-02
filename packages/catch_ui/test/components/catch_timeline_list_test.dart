import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
  testWidgets('on an event’s color its lines keep the color’s own ink', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const CatchSurface(
          block: CatchSurfaceBlock.spotlight,
          color: CatchSurfaceColor.run,
          child: CatchTimelineList(steps: _steps),
        ),
      ),
    );
    Color? ink(String text) =>
        tester.renderObject<RenderParagraph>(find.text(text)).text.style?.color;
    expect(ink('Hidden from search'), isNotNull);
    expect(ink('Hidden from search'), ink('You asked to claim it'));
    expect(ink('Your page went live'), ink('You asked to claim it'));
  });

  testWidgets('steps show their text and join with one line fewer', (
    tester,
  ) async {
    await tester.pumpWidget(_app(const CatchTimelineList(steps: _steps)));
    expect(find.text('Your page went live'), findsOneWidget);
    expect(find.text('Hidden from search'), findsOneWidget);
    expect(find.text('Thu 31 Oct'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('catch-index-row-timeline-line')),
      findsNWidgets(_steps.length - 1),
    );
  });

  testWidgets('the line runs 3 px clear of both markers, past the times', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CatchTimelineList(
          steps: [
            for (final time in const ['7:30', '8:15', '10:00'])
              CatchSectionStep(
                time: time,
                title: 'Round at $time',
                subtitle: 'Everyone moves one table on',
                status: CatchSectionStepStatus.next,
              ),
          ],
        ),
      ),
    );
    final markers = [
      for (final marker in find.byType(CatchMarker).evaluate())
        tester.getRect(find.byElementPredicate((other) => other == marker)),
    ];
    final lines = [
      for (final line
          in find
              .byKey(const ValueKey('catch-index-row-timeline-line'))
              .evaluate())
        tester.getRect(find.byElementPredicate((other) => other == line)),
    ];
    expect(lines, hasLength(2));
    for (final (index, line) in lines.indexed) {
      expect(line.center.dx, closeTo(markers[index].center.dx, 0.5));
      expect(line.top, closeTo(markers[index].bottom + 3, 0.5));
      expect(line.bottom, closeTo(markers[index + 1].top - 3, 0.5));
    }
  });

  testWidgets('a screen reader hears where each step stands', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_app(const CatchTimelineList(steps: _steps)));
    expect(find.bySemanticsLabel(RegExp('^Done: Your page')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Now: You asked')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Next: Run your')), findsOneWidget);
    handle.dispose();
  });

  testWidgets('at large text a time stands over its title and grows with it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(2)),
          child: CatchTimelineList(
            steps: [
              CatchSectionStep(
                time: '10:00 AM',
                title: 'Haldi',
                status: CatchSectionStepStatus.next,
              ),
            ],
          ),
        ),
      ),
    );
    expect(
      find.ancestor(
        of: find.text('10:00 AM'),
        matching: find.byType(FittedBox),
      ),
      findsNothing,
    );
    expect(
      tester.getBottomLeft(find.text('10:00 AM')).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('Haldi')).dy),
    );
  });

  testWidgets('a plan where nothing has started says its titles alone', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const CatchTimelineList(
          steps: [
            CatchSectionStep(
              time: '7:30',
              title: 'Doors and hellos',
              status: CatchSectionStepStatus.next,
            ),
            CatchSectionStep(
              time: '8:00',
              title: 'Quiz rounds',
              status: CatchSectionStepStatus.next,
            ),
          ],
        ),
      ),
    );
    expect(find.bySemanticsLabel('Doors and hellos, 7:30'), findsOneWidget);
    expect(find.bySemanticsLabel('Quiz rounds, 8:00'), findsOneWidget);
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
      CatchTimelineList(steps: _steps),
      CatchSection(children: [CatchTimelineList(steps: _steps)]),
    ]) {
      await tester.pumpWidget(_app(list));
      expect(find.byType(CatchSectionSurface), findsOneWidget);
    }
  }, variant: TargetPlatformVariant.mobile());
}
