import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Root app bars use the same action group', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: SizedBox(
            width: 390,
            child: CatchTopBar(
              variant: CatchTopBarVariant.tabHome,
              title: 'Your profile',
              actions: [
                SizedBox.square(
                  key: ValueKey('header-action-one'),
                  dimension: 40,
                ),
                SizedBox.square(
                  key: ValueKey('header-action-two'),
                  dimension: 40,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final first = tester.getRect(
      find.byKey(const ValueKey('header-action-one')),
    );
    final second = tester.getRect(
      find.byKey(const ValueKey('header-action-two')),
    );
    expect(second.left - first.right, CatchTopBarTokens.trailingItemGap);
  });

  testWidgets('CatchIconAction uses the shared app-bar nav extent by default', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: CatchIconAction.toolbar(
              icon: CatchIcons.settings,
              tooltip: 'Settings',
              onPressed: () {},
            ),
          ),
        ),
      ),
    );

    expect(
      tester.getSize(find.byType(CatchIconAction)),
      Size.square(CatchIconAction.targetExtentFor(CatchIconAction.navSize)),
    );
    expect(
      tester.widget<Icon>(find.byIcon(CatchIcons.settings)).size,
      CatchIconSize.md,
    );
    expect(find.bySemanticsLabel('Settings'), findsOneWidget);
  });

  for (final (width, size) in [
    (390.0, CatchButtonSize.md),
    (800.0, CatchButtonSize.sm),
  ]) {
    testWidgets('The top bar sizes its button $size at ${width.toInt()} px', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var taps = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CatchRoot(
            child: Scaffold(
              body: CatchTopBar(
                variant: CatchTopBarVariant.tabHome,
                title: 'Events',
                button: CatchTopBarButton(
                  label: 'Create event',
                  icon: CatchIcons.add,
                  onPressed: () => taps += 1,
                ),
                actions: [
                  CatchIconAction.toolbar(
                    icon: CatchIcons.filters,
                    tooltip: 'Filters',
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      final button = find.widgetWithText(CatchButton, 'Create event');
      expect(tester.widget<CatchButton>(button).size, size);
      expect(
        tester.getRect(button).right,
        lessThan(tester.getRect(find.byType(CatchIconAction)).left),
      );
      await tester.tap(button);
      expect(taps, 1);
    });
  }

  testWidgets('A compact row draws an icon button as an icon that announces '
      'its label', (tester) async {
    final semantics = tester.ensureSemantics();
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    tester.view.devicePixelRatio = 1;
    var taps = 0;
    Future<void> pump(double width) async {
      tester.view.physicalSize = Size(width, 800);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CatchRoot(
            child: Scaffold(
              body: CatchTopBar(
                variant: CatchTopBarVariant.tool,
                title: 'Lakeview Haveli',
                button: CatchTopBarButton(
                  key: const ValueKey<String>('departures'),
                  label: 'Departures',
                  icon: CatchIcons.directions,
                  compact: CatchTopBarButtonMode.icon,
                  onPressed: () => taps += 1,
                ),
              ),
            ),
          ),
        ),
      );
    }

    await pump(390);
    final key = find.byKey(const ValueKey<String>('departures'));
    expect(tester.widget(key), isA<CatchIconAction>());
    expect(find.text('Departures'), findsNothing);
    final announced = find.bySemanticsLabel('Departures');
    expect(announced, findsOneWidget);
    expect(
      tester.getSemantics(announced),
      matchesSemantics(
        label: 'Departures',
        isButton: true,
        isEnabled: true,
        hasEnabledState: true,
        hasTapAction: true,
        isFocusable: true,
        hasFocusAction: true,
      ),
    );
    await tester.tap(key);
    expect(taps, 1);

    await pump(800);
    expect(tester.widget(key), isA<CatchButton>());
    expect(tester.widget<CatchButton>(key).size, CatchButtonSize.sm);
    expect(find.text('Departures'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('CatchSliverHeader naturally sizes title above pinned bottom', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => CustomScrollView(
              slivers: [
                ...const CatchSliverHeader(
                  bottomHeight: 48,
                  title: Padding(
                    key: ValueKey('natural-sliver-title'),
                    padding: EdgeInsets.all(16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Sticky title'),
                        SizedBox(height: 12),
                        Text('Subtitle'),
                      ],
                    ),
                  ),
                  bottom: ColoredBox(
                    key: ValueKey('pinned-sliver-bottom'),
                    color: Colors.white,
                    child: Center(child: Text('Pinned bottom')),
                  ),
                ).buildSlivers(context),
                const SliverToBoxAdapter(child: SizedBox(height: 400)),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    final initialTitleTop = tester.getTopLeft(find.text('Sticky title')).dy;
    final initialBottomTop = tester
        .getTopLeft(find.byKey(const ValueKey('pinned-sliver-bottom')))
        .dy;
    final initialTitleBottom = tester
        .getBottomLeft(find.byKey(const ValueKey('natural-sliver-title')))
        .dy;

    expect(initialBottomTop, greaterThanOrEqualTo(initialTitleBottom));
    expect(initialBottomTop - initialTitleBottom, lessThanOrEqualTo(1));

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -48));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      tester.getTopLeft(find.text('Sticky title')).dy,
      lessThan(initialTitleTop),
    );
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('pinned-sliver-bottom'))).dy,
      lessThan(initialBottomTop),
    );

    await tester.drag(find.byType(CustomScrollView), const Offset(0, -120));
    await tester.pump();

    expect(
      tester.getBottomLeft(find.text('Sticky title')).dy,
      lessThan(tester.getTopLeft(find.text('Pinned bottom')).dy),
    );
    expect(find.text('Pinned bottom').hitTestable(), findsOneWidget);
  });
}
