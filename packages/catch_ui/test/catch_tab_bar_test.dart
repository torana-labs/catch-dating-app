import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_helpers.dart';
import 'support/tooltip_finder.dart';

List<CatchTabBarItem<String>> _items({bool pinned = false}) => [
  CatchTabBarItem<String>(
    id: 'today',
    icon: CatchIcons.home,
    label: 'Today',
    section: 'Work',
    pinned: pinned,
  ),
  CatchTabBarItem<String>(
    id: 'events',
    icon: CatchIcons.event,
    label: 'Events',
    section: 'Work',
    pinned: pinned,
  ),
  CatchTabBarItem<String>(
    id: 'people',
    icon: CatchIcons.people,
    label: 'People',
    badgeCount: 3,
    section: 'Records',
  ),
  CatchTabBarItem<String>(
    id: 'organizer',
    icon: CatchIcons.organizer,
    label: 'Organizer',
    section: 'Records',
  ),
];

Future<void> _pump(
  WidgetTester tester,
  CatchTabBar<String> bar, {
  double width = 400,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(
        theme: CatchThemeMode.day,
        child: Align(alignment: Alignment.bottomLeft, child: bar),
      ),
    ),
  );
}

void main() {
  testWidgets('auto follows the size class', (tester) async {
    CatchTabBar<String> bar() =>
        CatchTabBar<String>(items: _items(), active: 'today');
    await _pump(tester, bar());
    expect(
      find.byKey(const ValueKey('catch_tab_bar.anchored_chrome')),
      findsOneWidget,
    );
    await _pump(tester, bar(), width: 700);
    expect(find.byKey(const ValueKey('catch_tab_bar.rail')), findsOneWidget);
    expect(
      tester.getSize(find.byKey(const ValueKey('catch_tab_bar.rail'))).width,
      GeneratedCatchLayoutTokens.rail,
    );
    await _pump(tester, bar(), width: 1000);
    expect(
      tester.getSize(find.byKey(const ValueKey('catch_tab_bar.sidebar'))).width,
      GeneratedCatchLayoutTokens.sidebar,
    );
  });

  testWidgets(
    'the sidebar draws its header, action, sections, counts and footer',
    (tester) async {
      final selected = <String>[];
      var created = 0;
      await _pump(
        tester,
        CatchTabBar<String>(
          items: _items(),
          active: 'today',
          onChanged: selected.add,
          header: const CatchTabBarIdentity(
            name: 'Lantern Lane Social',
            note: 'Switch organiser',
            switcher: true,
          ),
          primaryAction: CatchTabBarAction(
            label: 'New event',
            onPressed: () => created++,
          ),
          footer: const CatchTabBarIdentity(name: 'Meher', note: 'Settings'),
        ),
        width: 1000,
      );
      expect(find.text('Lantern Lane Social'), findsOneWidget);
      expect(find.text('Work'), findsOneWidget);
      expect(find.text('Records'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('Meher'), findsOneWidget);
      await tester.tap(find.text('New event'));
      expect(created, 1);
      await tester.tap(find.text('People'));
      expect(selected, ['people']);
      final header = tester.getRect(find.text('Lantern Lane Social'));
      expect(header.top, lessThan(CatchLayout.topBarHeight));
    },
  );

  testWidgets('the rail draws the identity compact and the action as an icon', (
    tester,
  ) async {
    var created = 0;
    await _pump(
      tester,
      CatchTabBar<String>(
        items: _items(),
        active: 'events',
        onChanged: (_) {},
        layout: CatchTabBarPlacement.rail,
        header: const CatchTabBarIdentity(name: 'Lantern Lane Social'),
        primaryAction: CatchTabBarAction(
          label: 'New event',
          onPressed: () => created++,
        ),
        footer: const CatchTabBarIdentity(name: 'Meher'),
      ),
    );
    expect(find.text('Lantern Lane Social'), findsNothing);
    expect(findByTooltip('Lantern Lane Social'), findsOneWidget);
    expect(find.text('Meher'), findsNothing);
    expect(find.text('Records'), findsNothing);
    expect(find.text('Events'), findsOneWidget);
    await tester.tap(findByTooltip('New event'));
    expect(created, 1);
    final semantics = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Events')),
      isSemantics(isButton: true, isSelected: true),
    );
    semantics.dispose();
  });

  testWidgets('a pinned bottom bar shows the pinned items, then More', (
    tester,
  ) async {
    var moreOpened = 0;
    final selected = <String>[];
    CatchTabBar<String> bar(String active) => CatchTabBar<String>(
      items: _items(pinned: true),
      active: active,
      onChanged: selected.add,
      more: CatchTabBarMore(
        label: 'More',
        badge: 3,
        onPressed: () => moreOpened++,
      ),
    );
    await _pump(tester, bar('today'));
    expect(find.text('People'), findsNothing);
    expect(
      find.byKey(const ValueKey<Object>('catch_tab_bar.more')),
      findsOneWidget,
    );
    await tester.tap(find.byKey(const ValueKey<Object>('catch_tab_bar.more')));
    await pumpUiFor(tester, const Duration(seconds: 1));
    expect(moreOpened, 1);
    expect(selected, isEmpty);
    await _pump(tester, bar('people'));
    await pumpUiFor(tester, const Duration(seconds: 1));
    final more = tester.widget<CatchNavigationButton<String>>(
      find.byKey(const ValueKey<Object>('catch_tab_bar.more')),
    );
    expect(more.status, CatchNavigationButtonStatus.selected);
  });

  testWidgets('without More every item stays on the bottom bar', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchTabBar<String>(items: _items(pinned: true), active: 'today'),
    );
    expect(
      find.byKey(const ValueKey<Object>('catch_tab_bar.more')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<Object>('catch_tab_bar.destination.people')),
      findsOneWidget,
    );
  });

  testWidgets('an avatar item draws the organizer, ringed while current', (
    tester,
  ) async {
    List<CatchTabBarItem<String>> withAvatar() => [
      for (final item in _items())
        if (item.id == 'organizer')
          CatchTabBarItem<String>(
            id: item.id,
            icon: item.icon,
            label: item.label,
            section: item.section,
            avatar: const CatchTabBarAvatar(
              name: 'Lantern Lane Social',
              initials: 'LL',
            ),
          )
        else
          item,
    ];
    CatchAvatar avatar() => tester.widget<CatchAvatar>(
      find.descendant(
        of: find.byKey(
          const ValueKey<Object>('catch_tab_bar.destination.organizer'),
        ),
        matching: find.byType(CatchAvatar),
      ),
    );

    for (final layout in const [
      CatchTabBarPlacement.bottom,
      CatchTabBarPlacement.rail,
      CatchTabBarPlacement.sidebar,
    ]) {
      await _pump(
        tester,
        CatchTabBar<String>(
          layout: layout,
          items: withAvatar(),
          active: 'today',
        ),
        width: layout == CatchTabBarPlacement.bottom ? 400 : 1200,
      );
      expect(avatar().name, 'Lantern Lane Social', reason: '$layout');
      expect(avatar().initials, 'LL', reason: '$layout');
      expect(avatar().size, CatchTabBarTokens.avatarExtent, reason: '$layout');
      expect(avatar().borderWidth, 0, reason: '$layout');

      await _pump(
        tester,
        CatchTabBar<String>(
          layout: layout,
          items: withAvatar(),
          active: 'organizer',
        ),
        width: layout == CatchTabBarPlacement.bottom ? 400 : 1200,
      );
      expect(avatar().borderWidth, CatchTabBarTokens.avatarRing);
      expect(
        avatar().size,
        CatchTabBarTokens.avatarExtent + CatchTabBarTokens.avatarRing * 2,
        reason: '$layout',
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('every destination shows its label under its icon at 390', (
    tester,
  ) async {
    await _pump(
      tester,
      CatchTabBar<String>(items: _items(), active: 'events'),
      width: 390,
    );
    await pumpUi(tester);
    for (final item in _items()) {
      final label = find.byKey(ValueKey('catch_tab_bar.label.${item.label}'));
      expect(label, findsOneWidget, reason: '${item.label} has no label');
      final pill = tester.getRect(
        find.byKey(ValueKey<Object>('catch_tab_bar.pill.${item.id}')),
      );
      final text = tester.getRect(label);
      // The label sits under the icon pill, inside the destination's slot.
      expect(text.top, greaterThanOrEqualTo(pill.bottom));
      final slot = tester.getRect(
        find.byKey(ValueKey<Object>('catch_tab_bar.destination.${item.id}')),
      );
      expect(text.left, greaterThanOrEqualTo(slot.left - 0.5));
      expect(text.right, lessThanOrEqualTo(slot.right + 0.5));
    }
  });

  for (final textScale in [1.0, 1.3, 2.0]) {
    testWidgets(
      'every label fits its line at text scale $textScale',
      (tester) async {
        await _pump(
          tester,
          CatchTabBar<String>(items: _items(), active: 'events'),
          width: 390,
          textScale: textScale,
        );
        await pumpUi(tester);
        for (final item in _items()) {
          final label = find.byKey(
            ValueKey('catch_tab_bar.label.${item.label}'),
          );
          final paragraph = tester.renderObject<RenderParagraph>(
            find.descendant(of: label, matching: find.byType(RichText)),
          );
          // The whole line of text, descenders included, fits the box the
          // label is given: nothing is clipped at the bottom.
          expect(
            paragraph.getMaxIntrinsicHeight(paragraph.size.width),
            lessThanOrEqualTo(paragraph.size.height + 0.5),
            reason: '${item.label} is clipped at $textScale',
          );
          final slot = tester.getRect(
            find.byKey(
              ValueKey<Object>('catch_tab_bar.destination.${item.id}'),
            ),
          );
          expect(
            tester.getRect(label).bottom,
            lessThanOrEqualTo(slot.bottom + 0.5),
            reason: '${item.label} leaves its slot at $textScale',
          );
        }
      },
      // The floating (iOS) and anchored (Android) bars.
      variant: const TargetPlatformVariant({
        TargetPlatform.iOS,
        TargetPlatform.android,
      }),
    );
  }

  for (final textScale in [1.0, 1.3]) {
    testWidgets(
      'in a workspace the sidebar identity shares the pane titles\' center '
      'line at ${textScale}x text',
      (tester) async {
        await _pumpWorkspace(tester, 1180, textScale: textScale);

        expect(
          _centerOf(tester, 'Harbour Host'),
          closeTo(_centerOf(tester, 'Program'), 1.5),
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}

/// The vertical center of [text], from the top of the window.
double _centerOf(WidgetTester tester, String text) =>
    tester.getCenter(find.text(text)).dy;

/// A workspace as the Host shell builds it: the sidebar beside a list pane
/// and a route pane, all under one header layout.
Future<void> _pumpWorkspace(
  WidgetTester tester,
  double width, {
  double textScale = 1,
}) async {
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 800);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: CatchTheme.light,
      home: CatchWorkspaceHeaderLayout(
        child: Row(
          children: [
            CatchTabBar<String>(
              layout: CatchTabBarPlacement.sidebar,
              active: 'today',
              items: _items(),
              onChanged: (_) {},
              header: const CatchTabBarIdentity(name: 'Harbour Host'),
            ),
            Expanded(
              child: CatchNavigationViewport(
                onBack: () {},
                panes: [
                  CatchWorkspacePane(
                    id: 'events',
                    child: CatchWorkspacePaneScaffold(
                      title: CatchTopBar(
                        variant: CatchTopBarVariant.tabHome,
                        title: 'Events',
                        button: CatchTopBarButton(
                          label: 'Create event',
                          icon: CatchIcons.add,
                          onPressed: () {},
                        ),
                      ),
                      body: const SizedBox.shrink(),
                    ),
                  ),
                  const CatchWorkspacePane(
                    id: 'program',
                    child: CatchWorkspacePaneScaffold(
                      title: CatchTopBar(
                        variant: CatchTopBarVariant.tool,
                        title: 'Program',
                        back: CatchTopBarBack(),
                      ),
                      body: SizedBox.shrink(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
  await tester.pump();
}
