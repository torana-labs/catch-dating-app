import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_section_surface.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';

void main() {
  testWidgets('a link beside the title moves nothing in the sheet', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var resets = 0;
    Future<(double, double)> heights({
      CatchSectionAction? action,
      String? subtitle,
    }) async {
      await _pump(
        tester,
        CatchSheet.sections(
          const [CatchText('Everyone')],
          title: 'Filter',
          subtitle: subtitle,
          action: action,
        ),
      );
      return (
        tester.getTopLeft(find.text('Filter')).dy,
        tester.getTopLeft(find.text('Everyone')).dy,
      );
    }

    final reset = CatchSectionAction(
      label: 'Reset all',
      onPressed: () => resets++,
    );
    for (final subtitle in [null, '1,284 people']) {
      final alone = await heights(subtitle: subtitle);
      expect(await heights(subtitle: subtitle, action: reset), alone);
    }
    expect(
      tester.getSemantics(find.text('Filter')),
      isSemantics(label: 'Filter', isHeader: true),
    );

    // The link keeps its whole tap area, above and below the title's line, and
    // its words end on the edge of what is under it.
    final target = tester.getRect(find.byType(CatchButton));
    expect(target.height, greaterThanOrEqualTo(44));
    await tester.tapAt(target.topCenter + const Offset(0, 2));
    await tester.tapAt(target.bottomCenter - const Offset(0, 2));
    expect(resets, 2);
    expect(
      tester.getTopRight(find.text('Reset all')).dx,
      closeTo(_sheet(tester).right - CatchLayout.sheetHorizontalPadding, 0.5),
    );
    semantics.dispose();
  });

  testWidgets('sections sit 28 apart and an empty one leaves no gap', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchSheet.sections([
        SizedBox(key: Key('first'), height: 40),
        SizedBox.shrink(),
        SizedBox(key: Key('second'), height: 40),
      ], title: 'Edit event'),
    );
    final first = tester.getRect(find.byKey(const Key('first')));
    final second = tester.getRect(find.byKey(const Key('second')));
    expect(second.top - first.bottom, CatchSpacing.s7);
    expect(
      first.left,
      _sheet(tester).left + CatchLayout.sheetHorizontalPadding,
    );
    expect(
      first.right,
      _sheet(tester).right - CatchLayout.sheetHorizontalPadding,
    );
  });

  final ownScrim = find.byWidgetPredicate(
    (widget) => widget is ColoredBox && widget.color == CatchTokens.light.scrim,
  );
  const step = CatchSheet.sections([
    SizedBox(key: Key('only'), height: 40),
  ], title: 'Edit the step');

  testWidgets('as a page’s overlay it dims the page and stands on its edge', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchRoot(
        child: CatchScreen(body: SizedBox.shrink(), overlay: step),
      ),
    );
    final page = tester.getRect(find.byType(CatchScreen));
    expect(_sheet(tester).bottom, page.bottom);
    expect(_sheet(tester).top, greaterThan(page.center.dy));
    expect(tester.getRect(ownScrim), page);
  });

  testWidgets('on a route the route dims the page, not the sheet', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchRoot(
        child: CatchScreen(
          body: const SizedBox.shrink(),
          // Opened from inside an overlay, it is still on a route.
          overlay: Builder(
            builder: (context) => CatchButton(
              label: 'Edit',
              onPressed: () => showCatchBottomSheet<void>(
                context: context,
                builder: (_) => step,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Edit'));
    await pumpUi(tester);
    expect(ownScrim, findsNothing);
    expect(tester.getRect(find.byType(CatchSheet)), _sheet(tester));
    expect(
      _sheet(tester).bottom,
      tester.getRect(find.byType(CatchScreen)).bottom,
    );
  });

  testWidgets('a heading inside is never larger than the title', (
    tester,
  ) async {
    const section = CatchSection(
      title: 'Your card',
      children: [CatchFactRow(label: 'Total', value: '₹1,200')],
    );
    double size(String text) =>
        tester.widget<Text>(find.text(text)).style!.fontSize!;
    await _pump(
      tester,
      const CatchRoot(
        register: CatchRegister.app,
        child: CatchSheet.sections([section], title: 'Pay for your place'),
      ),
    );
    expect(size('Your card'), lessThanOrEqualTo(size('Pay for your place')));
    final inSheet = size('Your card');

    // On the page of the same app it is a large display heading.
    await _pump(
      tester,
      const CatchRoot(register: CatchRegister.app, child: section),
    );
    expect(size('Your card'), greaterThan(inSheet));
  });

  // Keyboard, screen and text size; whether the buttons still stand under what
  // scrolls.
  for (final (size, scale, keyboard, stands) in [
    (const Size(390, 844), 1.0, 0.0, true),
    (const Size(390, 844), 2.0, 0.0, true),
    (const Size(390, 844), 1.0, 336.0, true),
    (const Size(320, 568), 1.0, 216.0, true),
    (const Size(320, 568), 2.0, 216.0, false),
    (const Size(844, 390), 1.0, 200.0, false),
  ]) {
    testWidgets('the button stays in reach at $size, text $scale, '
        'keyboard $keyboard', (tester) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1
        ..viewPadding = const FakeViewPadding(top: 20, bottom: 34)
        ..padding = FakeViewPadding(top: 20, bottom: keyboard > 0 ? 0 : 34)
        ..viewInsets = FakeViewPadding(bottom: keyboard);
      addTearDown(tester.view.reset);
      var saved = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: CatchTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showCatchBottomSheet<void>(
                  context: context,
                  builder: (_) => CatchSheet.sections(
                    [
                      for (var i = 0; i < 16; i++)
                        Text('Field $i with supporting information'),
                    ],
                    title: 'Edit a long descriptive event name',
                    subtitle:
                        'Details remain readable when the keyboard is open.',
                    primary: CatchDockAction(
                      label: 'Save',
                      onPressed: () => saved = true,
                    ),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await pumpUi(tester);
      final scroll = find.byKey(const ValueKey('catch-sheet-scroll'));
      final save = find.widgetWithText(CatchButton, 'Save');
      final bounds = _sheet(tester);
      expect(
        bounds.height,
        lessThanOrEqualTo(
          (size.height - keyboard) *
                  CatchLayout.sheetViewportMaxHeightFraction +
              1,
        ),
      );
      expect(bounds.bottom, closeTo(size.height - keyboard, 0.5));
      if (stands) {
        final before = tester.getRect(save);
        expect(save.hitTestable(), findsOneWidget);
        // Over the home indicator, or 20 over the keyboard.
        expect(
          bounds.bottom - before.bottom,
          closeTo(
            keyboard > 0
                ? CatchLayout.sheetBottomPadding
                : 34 + CatchLayout.sheetBottomSafeAreaGap,
            0.5,
          ),
        );
        await tester.drag(scroll, const Offset(0, -200));
        await pumpUi(tester);
        expect(tester.getRect(save), before);
      } else {
        await tester.drag(scroll, const Offset(0, -4000));
        await pumpUi(tester);
      }
      await tester.tap(save);
      expect(saved, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a field keeps its cursor when the keyboard takes the room', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(844, 390)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      CatchSheet.sections(
        const [TextField()],
        title: 'Arrival note',
        primary: CatchDockAction(label: 'Save', onPressed: () {}),
      ),
    );
    final save = find.widgetWithText(CatchButton, 'Save');
    final scroll = find.byKey(const ValueKey('catch-sheet-scroll'));
    Finder saveThatScrolls() => find.descendant(of: scroll, matching: save);
    expect(saveThatScrolls(), findsNothing);
    await tester.tap(find.byType(TextField));
    await tester.pump();
    expect(tester.testTextInput.isVisible, isTrue);
    tester.view.viewInsets = const FakeViewPadding(bottom: 200);
    await pumpUi(tester);
    expect(saveThatScrolls(), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
    await tester.enterText(find.byType(TextField), 'By the gate');
    expect(find.text('By the gate'), findsOneWidget);
  });

  testWidgets('the buttons sit where a page’s do', (tester) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    CatchDockAction action(String label) =>
        CatchDockAction(label: label, onPressed: () {});
    Rect button(String label) =>
        tester.getRect(find.widgetWithText(CatchButton, label));

    // One fills the row.
    await _pump(
      tester,
      CatchSheet.sections(
        const [Text('Body')],
        title: 'Edit note',
        primary: action('Save'),
      ),
    );
    expect(button('Save').width, 390 - CatchLayout.sheetHorizontalPadding * 2);

    // Beside a second one the first keeps to its width at the end edge, and
    // the second is text that starts on the content's edge.
    await _pump(
      tester,
      CatchSheet.sections(
        const [Text('Body')],
        title: 'Edit note',
        primary: action('Save'),
        secondary: action('Cancel'),
      ),
    );
    expect(button('Save').right, 390 - CatchLayout.sheetHorizontalPadding);
    expect(button('Save').width, lessThan(200));
    expect(
      tester.getTopLeft(find.text('Cancel')).dx,
      closeTo(CatchLayout.sheetHorizontalPadding, 0.5),
    );
    expect(button('Save').center.dy, closeTo(button('Cancel').center.dy, 0.5));

    // A sheet with nothing to save ends in one outlined button.
    await _pump(
      tester,
      CatchSheet.sections(
        const [Text('Body')],
        title: 'Filter',
        secondary: action('Done'),
      ),
    );
    expect(button('Done').width, 390 - CatchLayout.sheetHorizontalPadding * 2);
    expect(
      tester
          .widget<CatchButton>(find.widgetWithText(CatchButton, 'Done'))
          .variant,
      CatchButtonVariant.secondary,
    );
  });

  testWidgets('what went wrong stands above the buttons and stays there', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(390, 600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await _pump(
      tester,
      CatchSheet.sections(
        [for (var i = 0; i < 20; i++) Text('Line $i')],
        title: 'Edit note',
        primary: CatchDockAction(label: 'Save', onPressed: () {}),
        error: 'Your note didn’t save. Try again.',
      ),
    );
    final notice = find.byType(CatchNotice);
    expect(
      tester.widget<CatchNotice>(notice).notice.tone,
      CatchNoticeTone.danger,
    );
    final save = tester.getRect(find.widgetWithText(CatchButton, 'Save'));
    expect(save.top - tester.getRect(notice).bottom, CatchSpacing.s3);
    final before = tester.getRect(notice);
    await tester.drag(
      find.byKey(const ValueKey('catch-sheet-scroll')),
      const Offset(0, -200),
    );
    await pumpUi(tester);
    expect(tester.getRect(notice), before);
  });

  testWidgets('while a button works the rest waits and keeps its look', (
    tester,
  ) async {
    var resets = 0;
    var switched = 0;
    var canceled = 0;
    Future<void> show({required bool saving}) => _pump(
      tester,
      CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchSettingRow(
                title: 'Ask for a note',
                value: true,
                onChanged: (_) => switched++,
              ),
            ],
          ),
        ],
        title: 'Edit note',
        action: CatchSectionAction(
          label: 'Reset all',
          onPressed: () => resets++,
        ),
        primary: CatchDockAction(
          label: 'Save',
          onPressed: () {},
          loading: saving,
        ),
        secondary: CatchDockAction(
          label: 'Cancel',
          onPressed: () => canceled++,
        ),
      ),
    );
    Future<void> tapAll() async {
      for (final target in [
        find.text('Reset all'),
        find.byType(CatchToggleInput),
        find.text('Cancel'),
      ]) {
        await tester.tapAt(tester.getCenter(target));
        await tester.pump();
      }
    }

    await show(saving: false);
    await tapAll();
    expect((resets, switched, canceled), (1, 1, 1));
    final colors = [
      for (final label in ['Reset all', 'Ask for a note', 'Cancel'])
        tester.widget<Text>(find.text(label)).style!.color,
    ];

    await show(saving: true);
    await tapAll();
    expect((resets, switched, canceled), (1, 1, 1));
    expect([
      for (final label in ['Reset all', 'Ask for a note', 'Cancel'])
        tester.widget<Text>(find.text(label)).style!.color,
    ], colors);
    final t = CatchTokens.of(tester.element(find.text('Cancel')));
    expect(colors.last, t.ink);
  });

  testWidgets('a sheet that saves waits for a swipe, a tap outside and Back', (
    tester,
  ) async {
    final saving = ValueNotifier(true);
    addTearDown(saving.dispose);
    await _pump(
      tester,
      Builder(
        builder: (context) => CatchButton(
          label: 'Edit',
          onPressed: () => showCatchBottomSheet<void>(
            context: context,
            builder: (_) => ValueListenableBuilder(
              valueListenable: saving,
              builder: (_, loading, _) => CatchSheet.sections(
                const [Text('Body')],
                title: 'Edit note',
                primary: CatchDockAction(
                  label: 'Save',
                  loading: loading,
                  onPressed: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final ways = <(String, Future<void> Function())>[
      (
        'swipe',
        () => tester.fling(find.text('Body'), const Offset(0, 400), 2000),
      ),
      ('tap outside', () => tester.tapAt(const Offset(20, 20))),
      ('Back', () => tester.binding.handlePopRoute()),
    ];
    for (final (name, close) in ways) {
      saving.value = false;
      await tester.tap(find.text('Edit'));
      await pumpUi(tester);
      saving.value = true;
      await tester.pump();
      final stood = _sheet(tester);
      await close();
      await pumpUi(tester);
      expect(_sheet(tester), stood, reason: name);
      saving.value = false;
      await tester.pump();
      await close();
      await pumpUi(tester);
      expect(find.byType(CatchSheet), findsNothing, reason: name);
    }
  });

  testWidgets('a panel that floats has the same room on all four sides', (
    tester,
  ) async {
    await _pump(
      tester,
      const CatchSheet.contained(
        scrim: false,
        child: SizedBox(key: Key('body'), height: 40, width: double.infinity),
      ),
    );
    final panel = tester.getRect(
      find
          .ancestor(
            of: find.byKey(const Key('body')),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    final body = tester.getRect(find.byKey(const Key('body')));
    expect([
      body.left - panel.left,
      body.top - panel.top,
      panel.right - body.right,
      panel.bottom - body.bottom,
    ], everyElement(CatchLayout.sheetHorizontalPadding));
  });

  testWidgets('standard short sheet shrink wraps and boxes its choice rows', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: Align(
            alignment: Alignment.bottomCenter,
            child: CatchSelectionSheet<int>(
              title: 'Sort',
              value: 1,
              items: const [
                CatchSelectionMenuItem(value: 1, label: 'Name'),
                CatchSelectionMenuItem(value: 2, label: 'Recently checked'),
              ],
            ),
          ),
        ),
      ),
    );
    final bounds = tester.getRect(
      find.byKey(const ValueKey('catch-sheet-scroll')),
    );
    expect(bounds.height, lessThan(300));
    // The choices sit in one box on the title's edge.
    final box = find.byType(CatchSectionSurface);
    expect(box, findsOneWidget);
    expect(tester.getTopLeft(find.text('Sort')).dx, tester.getTopLeft(box).dx);
    expect(
      tester.getTopLeft(find.text('Name')).dx,
      tester.getTopLeft(box).dx + CatchSectionSurface.inset,
    );
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('an action sits under the choices and is never chosen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: const Scaffold(
          body: CatchSelectionSheet<int>(
            title: 'Switch',
            value: 1,
            items: [
              CatchSelectionMenuItem(value: 1, label: 'First'),
              CatchSelectionMenuItem(value: 2, label: 'Second'),
            ],
            actions: [CatchSelectionMenuItem(value: 3, label: 'Start another')],
          ),
        ),
      ),
    );
    final boxes = find.byType(CatchSectionSurface);
    expect(boxes, findsNWidgets(2));
    expect(
      find.descendant(of: boxes.last, matching: find.text('Start another')),
      findsOneWidget,
    );
    expect(
      tester.getSemantics(find.text('Start another')),
      isSemantics(isButton: true, isInMutuallyExclusiveGroup: false),
    );
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('page sheet fills most of the screen and pins its footer', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(440, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Scaffold(
          body: SizedBox.expand(
            child: Align(
              alignment: Alignment.bottomCenter,
              child: CatchSheet.page(
                title: 'Profile',
                trailing: const SizedBox(key: Key('trailing')),
                footer: CatchButton(label: 'Say hello', onPressed: () {}),
                child: ListView.builder(
                  controller: controller,
                  itemCount: 40,
                  itemExtent: 48,
                  itemBuilder: (_, index) => Text('Line $index'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final sheet = tester.getRect(find.byType(CatchSheet));
    expect(sheet.height, closeTo(800 * 0.94, 0.5));
    expect(find.byKey(const Key('trailing')), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Profile')),
      matchesSemantics(label: 'Profile', isHeader: true),
    );
    final footer = find.widgetWithText(CatchButton, 'Say hello');
    final footerBefore = tester.getRect(footer);
    expect(footerBefore.bottom, lessThanOrEqualTo(sheet.bottom));
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await pumpUi(tester);
    expect(controller.offset, greaterThan(0));
    expect(tester.getRect(footer), footerBefore);
    expect(tester.takeException(), isNull);
  });
}

Rect _sheet(WidgetTester tester) => tester.getRect(
  find
      .descendant(
        of: find.byType(CatchSheet),
        matching: find.byType(CatchPaintSurface),
      )
      .first,
);

Future<void> _pump(WidgetTester tester, Widget sheet) => tester.pumpWidget(
  MaterialApp(
    theme: CatchTheme.light,
    home: Scaffold(
      resizeToAvoidBottomInset: false,
      body: Align(alignment: Alignment.bottomCenter, child: sheet),
    ),
  ),
);
