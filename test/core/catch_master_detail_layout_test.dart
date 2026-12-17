import 'dart:io';
import 'dart:ui' as ui;

import 'package:catch_dating_app/pages/frame/routing/shell/shell_chrome.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  // The Host shell as it draws: the sidebar's wordmark, a root tab's pane and
  // a route's pane, each on CatchTopBar.
  Future<void> pumpHostWorkspace(
    WidgetTester tester, {
    required double width,
    String? kicker,
    VoidCallback? onBack,
    GlobalKey? captureKey,
  }) async {
    Widget screen(CatchTopBar bar) => CatchRoot(
      child: CatchScreen(topBar: bar, body: const SizedBox.shrink()),
    );
    tester.view.physicalSize = Size(width, 260);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RepaintBoundary(
          key: captureKey,
          child: CatchWorkspaceHeaderLayout(
            child: ColoredBox(
              color: CatchTokens.light.bg,
              child: Row(
                children: [
                  if (width > 600)
                    AppShellSideNavigation(
                      active: 0,
                      expanded: true,
                      title: 'Harbour Host',
                      items: const [],
                      onChanged: (_) {},
                    ),
                  Expanded(
                    child: CatchNavigationViewport(
                      compactPaneId: 'program',
                      onBack: onBack,
                      panes: [
                        CatchWorkspacePane(
                          id: 'events',
                          child: screen(
                            CatchTopBar(
                              variant: CatchTopBarVariant.tabHome,
                              title: 'Events',
                              kicker: kicker,
                            ),
                          ),
                        ),
                        CatchWorkspacePane(
                          id: 'program',
                          child: CatchWorkspaceBackScope(
                            onBack: onBack ?? () {},
                            child: screen(
                              const CatchTopBar(
                                variant: CatchTopBarVariant.tool,
                                title: 'Program',
                                back: CatchTopBarBack(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  double baseline(WidgetTester tester, String label) {
    // The sidebar draws the brand as the wordmark, not as text.
    final box = tester.renderObject<RenderBox>(
      label == 'Harbour Host'
          ? find.byType(CatchWordmark)
          : find.text(label, findRichText: true),
    );
    return box.localToGlobal(Offset.zero).dy +
        box.getDryBaseline(
          BoxConstraints.tight(box.size),
          TextBaseline.alphabetic,
        )!;
  }

  testWidgets('the Host workspace draws on CatchTopBar and goes back', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final captureKey = GlobalKey();
    var backCount = 0;

    await pumpHostWorkspace(
      tester,
      width: 1400,
      captureKey: captureKey,
      onBack: () => backCount++,
    );
    expect(find.bySemanticsLabel('Harbour Host'), findsOneWidget);
    expect(find.text('Events'), findsOneWidget);
    const capturePath = String.fromEnvironment('HOST_WORKSPACE_CAPTURE');
    if (capturePath.isNotEmpty) {
      await tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(captureKey),
        );
        final image = await boundary.toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        await File(capturePath).writeAsBytes(data!.buffer.asUint8List());
        image.dispose();
      });
    }

    await pumpHostWorkspace(tester, width: 390, onBack: () => backCount++);
    expect(find.text('Events'), findsNothing);
    expect(findByTooltip('Back'), findsOneWidget);
    await tester.tap(findByTooltip('Back'));
    expect(backCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sidebar, route and kicker titles share the root baseline', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    await pumpHostWorkspace(tester, width: 1400);
    expect(
      baseline(tester, 'Harbour Host'),
      closeTo(baseline(tester, 'Events'), 0.01),
    );
    expect(
      baseline(tester, 'Program'),
      closeTo(baseline(tester, 'Events'), 0.01),
    );
    await pumpHostWorkspace(
      tester,
      width: 1400,
      kicker: 'Wednesday, October 7, 2026',
    );
    expect(
      baseline(tester, 'Events'),
      closeTo(baseline(tester, 'Harbour Host'), 0.01),
    );
  });

  testWidgets(
    'navigation path uses local width and retains state across resize',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(1500, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final initialized = <String, int>{};
      Future<void> pumpAt(double width) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                height: 700,
                child: CatchNavigationViewport(
                  panes: [
                    for (final id in ['index', 'person', 'record'])
                      CatchWorkspacePane(
                        id: id,
                        child: _DraftPane(id, initialized),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await pumpAt(1400);
      expect(find.text('index'), findsOneWidget);
      expect(find.text('person'), findsOneWidget);
      expect(find.text('record'), findsOneWidget);
      await tester.enterText(
        find.byKey(const ValueKey('record-input')),
        'Unsent draft',
      );
      await pumpAt(850);
      // Ancestors remain mounted in the horizontally scrolling path. The
      // selected pane must be revealed when its available width changes.
      expect(find.text('index'), findsOneWidget);
      expect(
        tester.getRect(find.byKey(const ValueKey('record-pane'))).right,
        lessThanOrEqualTo(850),
      );
      expect(find.text('person'), findsOneWidget);
      expect(find.text('record'), findsOneWidget);
      expect(
        tester.getRect(find.byKey(const ValueKey('person-pane'))).width,
        CatchLayout.workspaceDirectoryWidth,
      );
      await pumpAt(390);
      expect(find.text('person'), findsNothing);
      expect(find.text('record'), findsOneWidget);
      expect(find.text('Unsent draft'), findsOneWidget);
      await pumpAt(1400);
      expect(find.text('Unsent draft'), findsOneWidget);
      expect(initialized, {'index': 1, 'person': 1, 'record': 1});
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('preview is auxiliary on narrow screens and pane chrome aligns', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1500, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    Future<void> pumpAt(double width) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: SizedBox(
            width: width,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: width,
                child: CatchNavigationViewport(
                  compactPaneId: 'index',
                  panes: [
                    for (final id in ['index', 'preview'])
                      CatchWorkspacePane(
                        id: id,
                        child: CatchWorkspacePaneScaffold(
                          title: CatchTopBar(
                            variant: CatchTopBarVariant.tabHome,
                            title: id,
                          ),
                          actions: CatchPageTabBar<int>(
                            groupKey: ValueKey('$id-tabs'),
                            selected: 0,
                            options: const [
                              CatchOption(value: 0, label: 'One'),
                            ],
                            onChanged: (_) {},
                          ),
                          body: Text('$id body'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    await pumpAt(1100);
    expect(
      tester.getTopLeft(find.byKey(const ValueKey('index-tabs'))).dy,
      tester.getTopLeft(find.byKey(const ValueKey('preview-tabs'))).dy,
    );
    await pumpAt(600);
    expect(find.text('index body'), findsOneWidget);
    expect(find.text('preview body'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('divider remains painted above opaque pane backgrounds', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 700);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: RepaintBoundary(
          key: boundaryKey,
          child: CatchNavigationViewport(
            panes: const [
              CatchWorkspacePane(
                id: 'index',
                child: ColoredBox(color: Colors.white),
              ),
              CatchWorkspacePane(
                id: 'detail',
                child: ColoredBox(color: Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    final boundary =
        boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
    final line = CatchTokens.of(boundaryKey.currentContext!).line;
    final pixels = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = (await image.toByteData())!;
      image.dispose();
      return bytes;
    });
    final offset =
        (350 * 900 + CatchLayout.workspaceDirectoryWidth.toInt()) * 4;
    final expected = ui.Color.alphaBlend(line, Colors.white);
    expect(pixels!.getUint8(offset), closeTo(expected.r * 255, 1));
    expect(pixels.getUint8(offset + 1), closeTo(expected.g * 255, 1));
    expect(pixels.getUint8(offset + 2), closeTo(expected.b * 255, 1));
    expect(pixels.getUint8(offset + 4), 255);
  });
}

class _DraftPane extends StatefulWidget {
  const _DraftPane(this.id, this.initialized);
  final String id;
  final Map<String, int> initialized;
  @override
  State<_DraftPane> createState() => _DraftPaneState();
}

class _DraftPaneState extends State<_DraftPane> {
  final controller = TextEditingController();
  @override
  void initState() {
    super.initState();
    widget.initialized.update(
      widget.id,
      (value) => value + 1,
      ifAbsent: () => 1,
    );
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Material(
    child: Column(
      key: ValueKey('${widget.id}-pane'),
      children: [
        Text(widget.id),
        TextField(key: ValueKey('${widget.id}-input'), controller: controller),
      ],
    ),
  );
}
