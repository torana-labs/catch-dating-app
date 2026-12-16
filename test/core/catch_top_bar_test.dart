import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CatchTopBarActionRow owns peer gaps', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: CatchTopBarActionRow(
              actions: [
                CatchIconAction.toolbar(
                  key: const ValueKey('top-action-share'),
                  icon: CatchIcons.share,
                  tooltip: 'Share',
                  onPressed: () {},
                ),
                CatchIconAction.toolbar(
                  key: const ValueKey('top-action-save'),
                  icon: CatchIcons.bookmark,
                  tooltip: 'Save',
                  onPressed: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );

    final first = tester.getRect(
      find.byKey(const ValueKey('top-action-share')),
    );
    final second = tester.getRect(
      find.byKey(const ValueKey('top-action-save')),
    );
    expect(second.left - first.right, CatchSpacing.s2);
  });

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
    expect(second.left - first.right, CatchSpacing.s2);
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

  testWidgets(
    'CatchTopBarPrimaryButton compacts to the icon action on phones',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 800);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      var taps = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Center(
              child: CatchTopBarPrimaryButton(
                label: 'Create event',
                icon: CatchIcons.add,
                onPressed: () => taps += 1,
              ),
            ),
          ),
        ),
      );

      expect(find.byType(CatchIconAction), findsOneWidget);
      expect(find.byType(CatchButton), findsNothing);
      expect(
        tester.getSize(find.byType(CatchIconAction)),
        Size.square(CatchIconAction.targetExtentFor(CatchIconAction.navSize)),
      );
      expect(find.byTooltip('Create event'), findsOneWidget);
      await tester.tap(find.byType(CatchIconAction));
      await tester.pump();
      expect(taps, 1);
    },
  );

  testWidgets('CatchTopBarPrimaryButton keeps its label beyond phone width', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 800);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Center(
            child: CatchTopBarPrimaryButton(
              label: 'Create event',
              icon: CatchIcons.add,
            ),
          ),
        ),
      ),
    );

    expect(
      find.widgetWithText(CatchToolbarButton, 'Create event'),
      findsOneWidget,
    );
    expect(find.byType(CatchIconAction), findsNothing);
  });

  testWidgets('CatchTopBarActionRow rejects a direct body-style pill', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: CatchTopBarActionRow(
            actions: [CatchButton(label: 'Invalid', onPressed: () {})],
          ),
        ),
      ),
    );

    final exception = tester.takeException();
    expect(exception, isA<FlutterError>());
    expect(exception.toString(), contains('direct top-bar action'));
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
