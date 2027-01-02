import 'dart:async';

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/components/catch_top_bar_capsule_surface.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_helpers.dart';
import '../support/tooltip_finder.dart';

/// A screen of [width] holding [topBar] over a long body.
Future<void> _pumpScreen(
  WidgetTester tester,
  CatchTopBar topBar, {
  double width = 400,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(
        theme: CatchThemeMode.day,
        child: CatchScreen(
          topBar: topBar,
          body: const SizedBox(key: ValueKey('body'), height: 2000),
        ),
      ),
    ),
  );
}

/// The line under the bar's see-through ground, or null at the top of the page,
/// where the bar has no ground.
Border? _hairline(WidgetTester tester) {
  final ground = tester.widgetList<DecoratedBox>(
    find.descendant(
      of: find.descendant(
        of: find.byType(CatchTopBar),
        matching: find.byType(BackdropFilter),
      ),
      matching: find.byType(DecoratedBox),
    ),
  );
  return (ground.firstOrNull?.decoration as BoxDecoration?)?.border as Border?;
}

void main() {
  CatchTextVariant roleOf(WidgetTester tester, String text) => tester
      .widget<CatchText>(
        find.ancestor(of: find.text(text), matching: find.byType(CatchText)),
      )
      .variant;

  testWidgets('a bar title takes the top bar role, and the row role in a '
      'floating capsule', (tester) async {
    await _pumpScreen(
      tester,
      const CatchTopBar(
        variant: CatchTopBarVariant.tabHome,
        title: 'Today',
        actions: [
          SizedBox.square(
            key: ValueKey('action'),
            dimension: CatchTopBarTokens.controlExtent,
          ),
        ],
      ),
    );
    expect(roleOf(tester, 'Today'), CatchTextVariant.titleTopBar);
    // A tab's own bar has nothing at its start: the title meets the gutter.
    expect(
      tester.getRect(find.text('Today')).left,
      GeneratedCatchLayoutTokens.gutterCompact,
    );
    expect(
      tester.getRect(find.byKey(const ValueKey('action'))).right,
      400 - GeneratedCatchLayoutTokens.gutterCompact,
    );

    for (final variant in [
      CatchTopBarVariant.tool,
      CatchTopBarVariant.step,
      CatchTopBarVariant.live,
    ]) {
      await _pumpScreen(
        tester,
        CatchTopBar(
          variant: variant,
          title: 'Guests',
          back: CatchTopBarBack(onPressed: () {}),
        ),
      );
      expect(
        roleOf(tester, 'Guests'),
        variant == CatchTopBarVariant.tool
            ? CatchTextVariant.titleRow
            : CatchTextVariant.titleTopBar,
      );
    }
    await _pumpScreen(
      tester,
      CatchTopBar(
        variant: CatchTopBarVariant.tool,
        title: 'Guests',
        back: CatchTopBarBack(onPressed: () {}),
      ),
      width: 900,
    );
    expect(roleOf(tester, 'Guests'), CatchTextVariant.titleTopBar);
  });

  testWidgets('a pushed bar reads context over the title and status under '
      'it, after a back circle on the page edge', (tester) async {
    await _pumpScreen(
      tester,
      CatchTopBar(
        variant: CatchTopBarVariant.live,
        kicker: 'Sunday long run',
        title: 'Check-in',
        status: 'Started 7:02 · 38 checked in',
        live: '7:40',
        back: CatchTopBarBack(onPressed: () {}),
      ),
    );
    final context = tester.getRect(find.text('Sunday long run'));
    final title = tester.getRect(find.text('Check-in'));
    final status = tester.getRect(find.text('Started 7:02 · 38 checked in'));
    expect(context.bottom, lessThanOrEqualTo(title.top));
    expect(status.top, greaterThanOrEqualTo(title.bottom));
    expect(
      roleOf(tester, 'Sunday long run'),
      CatchTextVariant.labelTopBarContext,
    );
    expect(
      roleOf(tester, 'Started 7:02 · 38 checked in'),
      CatchTextVariant.bodyTopBarStatus,
    );
    expect(find.byType(CatchBadge), findsOneWidget);
    final back = tester.getRect(find.byType(CatchTopBarCapsuleSurface));
    expect(back.size, const Size.square(CatchTopBarTokens.controlExtent));
    expect(back.left, GeneratedCatchLayoutTokens.gutterCompact);
    expect(title.left, back.right + CatchTopBarTokens.controlGap);
  });

  testWidgets('a toolbar action is a bare glyph in a bar and bordered '
      'elsewhere', (tester) async {
    CatchIconActionVariant drawn() =>
        tester
                .widget<CatchPaintSurface>(
                  find.descendant(
                    of: find.byType(CatchIconAction),
                    matching: find.byType(CatchPaintSurface),
                  ),
                )
                .borderSpec ==
            null
        ? CatchIconActionVariant.plain
        : CatchIconActionVariant.bordered;
    await _pumpScreen(
      tester,
      CatchTopBar(
        variant: CatchTopBarVariant.tabHome,
        title: 'Events',
        actions: [
          CatchIconAction.toolbar(
            icon: CatchIcons.search,
            tooltip: 'Search',
            onPressed: () {},
          ),
        ],
      ),
    );
    expect(drawn(), CatchIconActionVariant.plain);
    await tester.pumpWidget(
      MaterialApp(
        home: CatchRoot(
          child: Center(
            child: CatchIconAction.toolbar(
              icon: CatchIcons.search,
              tooltip: 'Search',
              onPressed: () {},
            ),
          ),
        ),
      ),
    );
    expect(drawn(), CatchIconActionVariant.bordered);
  });

  for (final platform in const [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final (width, scale) in const [
      (390.0, 1.0),
      (390.0, 2.0),
      (900.0, 1.0),
    ]) {
      testWidgets('every control on every bar wears the one bordered capsule, '
          'at $width px and ${scale}x on ${platform.name}', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        for (final variant in CatchTopBarVariant.values) {
          final tab = variant == CatchTopBarVariant.tabHome;
          final moment = variant == CatchTopBarVariant.moment;
          await _pumpScreen(
            tester,
            CatchTopBar(
              variant: variant,
              title: 'Plan',
              back: tab ? null : CatchTopBarBack(onPressed: () {}),
              action: moment
                  ? null
                  : CatchTopBarAction(label: 'Test', onPressed: () {}),
              button: moment
                  ? null
                  : CatchTopBarAction(label: 'Go', onPressed: () {}),
              actions: [
                if (!moment)
                  // A size and colors of the screen's own change nothing.
                  CatchIconAction(
                    tooltip: 'Share',
                    size: GeneratedCatchSizeTokens.controlSm,
                    backgroundColor: const Color(0xFF123456),
                    onPressed: () {},
                    child: Icon(CatchIcons.share),
                  ),
              ],
            ),
            width: width,
          );
          final tokens = CatchTokens.of(
            tester.element(find.byType(CatchTopBar)),
          );
          final controls = find.byWidgetPredicate(
            (widget) => widget is CatchIconAction || widget is CatchButton,
          );
          expect(controls, findsNWidgets(tab ? 3 : (moment ? 1 : 4)));
          for (final element in controls.evaluate()) {
            final control = find.byWidget(element.widget);
            final capsule = find.ancestor(
              of: control,
              matching: find.byType(CatchTopBarCapsuleSurface),
            );
            expect(capsule, findsOneWidget, reason: '$variant');
            // Two lines of a label may make one taller; none is shorter.
            expect(
              tester.getSize(capsule).height,
              scale == 1
                  ? CatchTopBarTokens.controlExtent
                  : greaterThanOrEqualTo(CatchTopBarTokens.controlExtent),
              reason: '$variant',
            );
            final target = tester.getSize(control);
            expect(target.width, greaterThanOrEqualTo(44));
            expect(target.height, greaterThanOrEqualTo(48));
            // Nothing in the bar is filled: the capsule is its only shape.
            for (final surface in tester.widgetList<CatchPaintSurface>(
              find.descendant(
                of: control,
                matching: find.byType(CatchPaintSurface),
              ),
            )) {
              expect(surface.backgroundColor, Colors.transparent);
              expect(surface.borderSpec, isNull);
            }
          }
          for (final label in tester.widgetList<Text>(
            find.descendant(
              of: find.byType(CatchButton),
              matching: find.byType(Text),
            ),
          )) {
            expect(label.style!.color, tokens.ink);
          }
          expect(tester.takeException(), isNull);
        }
      }, variant: TargetPlatformVariant.only(platform));
    }
  }

  testWidgets('one icon is a circle, icons share a capsule with the first '
      'label, and a second label has its own', (tester) async {
    Future<List<Rect>> capsules({
      int icons = 0,
      List<String> labels = const [],
    }) async {
      await _pumpScreen(
        tester,
        CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: 'Plan',
          action: labels.length < 2
              ? null
              : CatchTopBarAction(label: labels.first, onPressed: () {}),
          button: labels.isEmpty
              ? null
              : CatchTopBarAction(label: labels.last, onPressed: () {}),
          actions: [
            for (var at = 0; at < icons; at++)
              CatchIconAction.toolbar(
                icon: CatchIcons.share,
                tooltip: 'Share $at',
                onPressed: () {},
              ),
          ],
        ),
      );
      return [
        for (final element in find.byType(CatchTopBarCapsuleSurface).evaluate())
          tester.getRect(find.byWidget(element.widget)),
      ];
    }

    const extent = CatchTopBarTokens.controlExtent;
    expect((await capsules(icons: 1)).single.size, const Size.square(extent));
    expect(
      (await capsules(icons: 2)).single.size,
      const Size(extent * 2, extent),
    );
    final shared = (await capsules(icons: 1, labels: ['Go'])).single;
    expect(shared.width, greaterThan(extent));
    expect(shared.contains(tester.getCenter(find.text('Go'))), isTrue);
    final [first, second] = await capsules(icons: 1, labels: ['Test', 'Go']);
    expect(first.contains(tester.getCenter(find.text('Test'))), isTrue);
    expect(second.contains(tester.getCenter(find.text('Go'))), isTrue);
    expect(second.left, first.right + CatchTopBarTokens.controlGap);
  });

  testWidgets('a label that is the current choice has a chevron after it, and '
      'a screen reader hears more', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await _pumpScreen(
      tester,
      CatchTopBar(
        variant: CatchTopBarVariant.tabHome,
        title: 'Explore',
        button: CatchTopBarAction(
          label: 'Indore',
          semanticsLabel: 'City, Indore',
          picks: true,
          onPressed: () => taps++,
        ),
      ),
    );
    expect(
      tester.getRect(find.byIcon(CatchIcons.expand)).left,
      greaterThan(tester.getRect(find.text('Indore')).right),
    );
    await tester.tap(find.bySemanticsLabel('City, Indore'));
    expect(taps, 1);
    semantics.dispose();
  });

  testWidgets('a wide bar is one 56 px row with a breadcrumb', (tester) async {
    await _pumpScreen(
      tester,
      CatchTopBar(
        variant: CatchTopBarVariant.tool,
        kicker: 'Sunday long run',
        title: 'Edit event',
        back: CatchTopBarBack(onPressed: () {}),
        action: const CatchTopBarAction(label: 'Save'),
      ),
      width: 900,
    );
    final bar = tester.getRect(find.byType(CatchTopBar));
    expect(bar.height, CatchLayout.topBarHeight);
    final kicker = tester.getRect(find.text('Sunday long run'));
    final title = tester.getRect(find.text('Edit event'));
    expect(kicker.right, lessThan(title.left));
    expect(find.text('/'), findsOneWidget);
    // A text button paints no box of its own.
    expect(
      find.descendant(
        of: find.byType(CatchButton),
        matching: find.byType(CatchSurface),
      ),
      findsNothing,
    );
  });

  for (final (width, scale) in const [
    (390.0, 1.0),
    (320.0, 1.0),
    (390.0, 2.0),
    (900.0, 1.0),
  ]) {
    testWidgets('actions end on the content edge at '
        '$width px and ${scale}x', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      var saves = 0;
      await _pumpScreen(
        tester,
        CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: 'Plan',
          action: const CatchTopBarAction(label: 'Test'),
          button: CatchTopBarAction(label: 'Go', onPressed: () => saves++),
          actions: [
            CatchIconAction.toolbar(
              icon: CatchIcons.share,
              tooltip: 'Share',
              onPressed: () {},
            ),
          ],
        ),
        width: width,
      );
      final gutter = width < 600
          ? GeneratedCatchLayoutTokens.gutterCompact
          : width < 840
          ? GeneratedCatchLayoutTokens.gutterMedium
          : GeneratedCatchLayoutTokens.gutterExpanded;
      final label = tester.getRect(find.text('Go'));
      final target = tester.getRect(find.widgetWithText(CatchButton, 'Go'));
      expect(target.right, moreOrLessEquals(width - gutter, epsilon: 0.5));
      // Icons first, then the quieter action, then the main one.
      final glyph = tester.getRect(find.byType(CatchIconAction));
      final quiet = tester.getRect(find.text('Test'));
      expect(glyph.right, lessThanOrEqualTo(quiet.left));
      expect(quiet.right, lessThan(label.left));

      final tokens = CatchTokens.of(tester.element(find.text('Go')));
      final style = tester.widget<Text>(find.text('Go')).style!;
      final role = CatchTextVariant.labelAction.style(CatchWindowSize.compact);
      expect(style.color, tokens.ink);
      expect(style.fontSize, role.fontSize);
      expect(style.fontWeight, role.fontWeight);
      // A null callback mutes the label.
      expect(tester.widget<Text>(find.text('Test')).style!.color, tokens.ink3);
      await tester.tap(find.text('Go'));
      expect(saves, 1);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a tab keeps its live badge beside its grouped actions', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      CatchTopBar(
        variant: CatchTopBarVariant.tabHome,
        title: 'Today',
        live: 'Live',
        button: CatchTopBarAction(label: 'Go', onPressed: () {}),
      ),
    );
    expect(
      tester.getRect(find.byType(CatchBadge)).right,
      lessThan(tester.getRect(find.byType(CatchButton)).left),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a working main action swaps its label for dots in place', (
    tester,
  ) async {
    var saves = 0;
    CatchTopBar bar(CatchButtonStatus status) => CatchTopBar(
      variant: CatchTopBarVariant.tool,
      title: 'Plan',
      button: CatchTopBarAction(
        label: 'Save changes',
        status: status,
        onPressed: () => saves++,
      ),
    );
    await _pumpScreen(tester, bar(CatchButtonStatus.idle));
    final idle = tester.getSize(find.byType(CatchButton));

    await _pumpScreen(tester, bar(CatchButtonStatus.loading));
    expect(find.text('Save changes').hitTestable(), findsNothing);
    expect(find.byType(CatchLoadingIndicator), findsOneWidget);
    expect(find.bySemanticsLabel('Save changes'), findsOneWidget);
    expect(
      tester.getSize(find.byType(CatchButton)).width,
      moreOrLessEquals(idle.width, epsilon: 1),
    );
    await tester.tapAt(tester.getCenter(find.byType(CatchButton)));
    expect(saves, 0);
  });

  testWidgets('a step bar shows its position and one segment per step', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      CatchTopBar(
        variant: CatchTopBarVariant.step,
        title: 'When is it?',
        back: CatchTopBarBack(onPressed: () {}),
        step: const CatchTopBarStep(index: 2, total: 5, label: 'Step 2 of 5'),
      ),
    );
    // The position is the context line, over the step's title.
    expect(
      tester.getRect(find.text('Step 2 of 5')).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('When is it?')).top),
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Semantics && widget.properties.label == 'Step 2 of 5',
      ),
      findsOneWidget,
    );
    final segments = find.descendant(
      of: find.byType(CatchTopBar),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is SizedBox &&
            widget.height == CatchTopBarTokens.stepSegmentHeight,
      ),
    );
    expect(segments, findsNWidgets(5));
  });

  testWidgets('a moment shows close alone, at the start', (tester) async {
    var closed = 0;
    await _pumpScreen(
      tester,
      CatchTopBar(
        variant: CatchTopBarVariant.moment,
        title: 'Hidden',
        back: CatchTopBarBack(close: true, onPressed: () => closed++),
      ),
    );
    expect(find.text('Hidden'), findsNothing);
    await tester.tap(find.byType(CatchIconAction));
    expect(closed, 1);
    expect(
      tester.getRect(find.byType(CatchIconAction)).center.dx,
      lessThan(200),
    );
  });

  testWidgets('the hairline shows once the body has scrolled', (tester) async {
    await _pumpScreen(
      tester,
      const CatchTopBar(variant: CatchTopBarVariant.tool, title: 'Guests'),
    );
    expect(_hairline(tester), isNull);
    await tester.dragFrom(const Offset(200, 600), const Offset(0, -40));
    await tester.pump();
    expect(_hairline(tester)?.bottom.style, BorderStyle.solid);
  });

  testWidgets('a subject bar hides its titles over the hero until scrolled', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      CatchTopBar(
        variant: CatchTopBarVariant.subject,
        title: 'Harbor Social',
        back: CatchTopBarBack(onPressed: () {}),
      ),
    );
    final semantics = tester.ensureSemantics();
    expect(find.bySemanticsLabel('Harbor Social'), findsNothing);
    expect(tester.getRect(find.byKey(const ValueKey('body'))).top, 0);
    await tester.dragFrom(const Offset(200, 600), const Offset(0, -40));
    await pumpUi(tester);
    expect(find.bySemanticsLabel('Harbor Social'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('back pops the navigator when it has no callback', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const CatchRoot(
                  child: CatchScreen(
                    topBar: CatchTopBar(
                      variant: CatchTopBarVariant.tool,
                      title: 'Pushed',
                      back: CatchTopBarBack(),
                    ),
                    body: SizedBox(),
                  ),
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await pumpUi(tester);
    expect(find.text('Pushed'), findsOneWidget);
    await tester.tap(findByTooltip('Back'));
    await pumpUi(tester);
    expect(find.text('Pushed'), findsNothing);
  });

  testWidgets('back goes through a workspace back scope before the navigator', (
    tester,
  ) async {
    var scopeBacks = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: CatchWorkspaceBackScope(
          onBack: () => scopeBacks += 1,
          child: const CatchRoot(
            child: CatchScreen(
              topBar: CatchTopBar(
                variant: CatchTopBarVariant.tool,
                title: 'Record',
                back: CatchTopBarBack(),
              ),
              body: SizedBox(),
            ),
          ),
        ),
      ),
    );
    await tester.tap(findByTooltip('Back'));
    await pumpUi(tester);
    expect(scopeBacks, 1);
    expect(find.text('Record'), findsOneWidget);
  });

  testWidgets('a scope above the navigator answers for a page that is alone', (
    tester,
  ) async {
    var lastBacks = 0;
    const record = CatchRoot(
      child: CatchScreen(
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: 'Record',
          back: CatchTopBarBack(),
        ),
        body: SizedBox(),
      ),
    );
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      CatchWorkspaceBackScope(
        onBack: () => lastBacks += 1,
        child: MaterialApp(navigatorKey: navigator, home: record),
      ),
    );
    unawaited(
      navigator.currentState!.push<void>(
        MaterialPageRoute(builder: (_) => record),
      ),
    );
    await pumpUi(tester);
    await tester.tap(findByTooltip('Back'));
    await pumpUi(tester);
    expect(navigator.currentState!.canPop(), isFalse);
    expect(lastBacks, 0);

    await tester.tap(findByTooltip('Back'));
    await pumpUi(tester);
    expect(lastBacks, 1);
    expect(find.text('Record'), findsOneWidget);
  });

  testWidgets('a sub-brand draws the wordmark with its product line', (
    tester,
  ) async {
    await _pumpScreen(
      tester,
      const CatchTopBar(
        variant: CatchTopBarVariant.tabHome,
        title: 'Lantern',
        subBrand: 'Host',
      ),
    );
    final finder = find.byType(CatchWordmark);
    expect(finder, findsOneWidget);
    final wordmark = tester.widget<CatchWordmark>(finder);
    expect(wordmark.label, 'Lantern');
    expect(wordmark.subBrand, 'Host');
    expect(
      wordmark.fontSize,
      CatchTextVariant.displaySm.style(CatchWindowSize.compact).fontSize,
    );
    expect(
      tester.getSemantics(finder),
      matchesSemantics(label: 'Lantern Host', isHeader: true),
    );
  });

  testWidgets('a tab home shows search on expanded windows only', (
    tester,
  ) async {
    final bar = CatchTopBar(
      variant: CatchTopBarVariant.tabHome,
      title: 'People',
      search: CatchTopBarSearch(placeholder: 'Find a guest or an event'),
    );
    await _pumpScreen(tester, bar, width: 390);
    expect(find.byType(CatchSearchField), findsNothing);
    await _pumpScreen(tester, bar, width: 700);
    expect(find.byType(CatchSearchField), findsNothing);
    await _pumpScreen(tester, bar, width: 1200);
    expect(find.byType(CatchSearchField), findsOneWidget);
    expect(
      tester.getSize(find.byType(CatchSearchField)).width,
      closeTo(336, 0.01),
    );
  });
}
