import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _size = Size(390, 844);

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  bool fixed = false,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = _size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  const topBar = CatchTopBar(variant: CatchTopBarVariant.tool, title: 'Page');
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(
        theme: CatchThemeMode.day,
        child: fixed
            ? CatchScreen.fixed(topBar: topBar, body: body)
            : CatchScreen(topBar: topBar, body: body),
      ),
    ),
  );
  await tester.pump();
}

void _nothing() {}

const _act = CatchEmptyAction(label: 'New event', onPressed: _nothing);
const _way = CatchEmptyWay(
  icon: Icons.add,
  title: 'Share a form',
  message: 'Answers land here.',
  onTap: _nothing,
);

/// One of each; [_isListed] stops compiling when a reason is added.
const _reasons = <CatchEmptyReason>[
  CatchEmptyReason.firstUse(title: 'Title', message: 'Why.', action: _act),
  CatchEmptyReason.waysToStart(
    title: 'Title',
    message: 'Why.',
    waysTitle: 'Ways to start',
    first: _way,
    second: _way,
  ),
  CatchEmptyReason.fillsItself(title: 'Title', message: 'Why.'),
  CatchEmptyReason.needsFirst(title: 'Title', message: 'Why.', action: _act),
  CatchEmptyReason.noMatch(title: 'Title', clear: _act),
  CatchEmptyReason.allClear(title: 'Title'),
  CatchEmptyReason.locked(title: 'Title', message: 'Why.'),
  CatchEmptyReason.gone(title: 'Title', back: _act),
  CatchEmptyReason.pickOne(title: 'Title'),
];

bool _isListed(CatchEmptyReason reason) => switch (reason) {
  CatchEmptyFirstUse() ||
  CatchEmptyWaysToStart() ||
  CatchEmptyNoMatch() ||
  CatchEmptyFillsItself() ||
  CatchEmptyNeedsFirst() ||
  CatchEmptyAllClear() ||
  CatchEmptyLocked() ||
  CatchEmptyGone() ||
  CatchEmptyPickOne() => true,
};

Widget _state(CatchEmptyReason reason, {List<Widget> below = const []}) =>
    CatchEmptyState.because(reason, icon: Icons.event, below: below);

void main() {
  for (final reason in _reasons) {
    final name = reason.runtimeType;
    final hasWays = reason is CatchEmptyWaysToStart;
    for (final fixed in [true, false]) {
      testWidgets('$name alone is centered, fixed: $fixed', (tester) async {
        expect(_isListed(reason), isTrue);
        await _pump(
          tester,
          CatchPageBody.screen(child: _state(reason)),
          fixed: fixed,
        );
        final title = tester.getRect(find.text('Title'));
        expect(
          title.center.dx,
          hasWays ? lessThan(100) : moreOrLessEquals(195, epsilon: 1),
        );
        if (!hasWays) {
          expect(title.center.dy, greaterThan(_size.height * 0.35));
          expect(title.center.dy, lessThan(_size.height * 0.7));
          expect(find.byIcon(Icons.event), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('$name leads what is below it', (tester) async {
      await _pump(
        tester,
        CatchPageBody.screen(
          child: _state(
            reason,
            below: const [
              SizedBox(width: double.infinity, child: Text('Next')),
            ],
          ),
        ),
      );
      final title = tester.getRect(find.text('Title'));
      final next = tester.getRect(find.text('Next'));
      expect(title.top, lessThan(_size.height * 0.25));
      expect(title.left, next.left);
      expect(next.top, greaterThan(title.bottom));
      expect(find.byIcon(Icons.event), findsNothing);
    });

    testWidgets('$name never has a filled button', (tester) async {
      await _pump(tester, CatchPageBody.screen(child: _state(reason)));
      for (final button in tester.widgetList<CatchButton>(
        find.byType(CatchButton),
      )) {
        expect(button.variant, CatchButtonVariant.secondary);
      }
    });

    testWidgets('$name fits at twice the text size', (tester) async {
      await _pump(
        tester,
        CatchPageBody.screen(child: _state(reason)),
        fixed: !hasWays,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name is rows in a section', (tester) async {
      await _pump(
        tester,
        CatchPageBody.screen(
          child: CatchSection(
            title: 'Section',
            whenEmpty: reason,
            children: const [],
          ),
        ),
      );
      expect(find.byType(CatchIndexRow), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('under a search field it centers in the room left', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchPageBody.screen(
        rest: _state(const CatchEmptyReason.pickOne(title: 'Title')),
        children: const [SizedBox(height: 100, child: Text('Search'))],
      ),
    );
    final icon = tester.getRect(find.byIcon(Icons.event));
    final title = tester.getRect(find.text('Title'));
    final top = tester.getRect(find.text('Search')).top + 100;
    final middle = (icon.top + title.bottom) / 2;
    expect(middle, greaterThan(top + (_size.height - top) * 0.35));
    expect(middle, lessThan(top + (_size.height - top) * 0.65));
  });

  testWidgets('a section shows the second line when it is given one', (
    tester,
  ) async {
    for (final message in ['Your guest list goes here.', null]) {
      await _pump(
        tester,
        CatchPageBody.screen(
          child: CatchSection(
            whenEmpty: CatchEmptyReason.fillsItself(
              title: 'Nobody yet',
              message: message,
            ),
            children: const [],
          ),
        ),
      );
      expect(find.text('Nobody yet'), findsOneWidget);
      expect(
        tester.widget<CatchIndexRow>(find.byType(CatchIndexRow)).subtitle,
        message,
      );
    }
  });

  testWidgets('a section with rows ignores why it could have had none', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchPageBody.screen(
        child: CatchSection(
          whenEmpty: CatchEmptyReason.allClear(title: 'All done'),
          children: [Text('A row')],
        ),
      ),
    );
    expect(find.text('A row'), findsOneWidget);
    expect(find.text('All done'), findsNothing);
  });

  testWidgets('the action runs from the page and from the section', (
    tester,
  ) async {
    var taps = 0;
    final reason = CatchEmptyReason.firstUse(
      title: 'Title',
      message: 'Why.',
      action: CatchEmptyAction(label: 'New event', onPressed: () => taps++),
    );
    await _pump(tester, CatchPageBody.screen(child: _state(reason)));
    await tester.tap(find.text('New event'));
    await _pump(
      tester,
      CatchPageBody.screen(
        child: CatchSection(whenEmpty: reason, children: const []),
      ),
    );
    await tester.tap(find.text('New event'));
    expect(taps, 2);
  });

  testWidgets('an empty section offers its action once', (tester) async {
    const reason = CatchEmptyReason.firstUse(
      title: 'No plans yet',
      message: 'Why.',
      action: CatchEmptyAction(label: 'New plan', onPressed: _nothing),
    );
    Future<void> pump(CatchSectionAction action) => _pump(
      tester,
      CatchPageBody.screen(
        child: CatchSection(
          title: 'Plans',
          action: action,
          whenEmpty: reason,
          children: const [],
        ),
      ),
    );
    await pump(
      const CatchSectionAction(label: 'New plan', onPressed: _nothing),
    );
    expect(find.text('New plan'), findsOneWidget);
    await pump(
      const CatchSectionAction.opens(label: 'All plans', onPressed: _nothing),
    );
    expect(find.text('New plan'), findsOneWidget);
    expect(find.text('All plans'), findsOneWidget);
  });

  test('a filled list cannot be made from an empty one', () {
    expect(CatchFilled.of(const <int>[]), isNull);
    final filled = CatchFilled.of(const [3, 4])!;
    expect(filled.first, 3);
    expect(filled[1], 4);
    expect(filled.length, 2);
  });
}
