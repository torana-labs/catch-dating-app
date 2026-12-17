import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(loadCatchTestFonts);

  testWidgets('visible headers follow growing and shrinking content', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    Future<void> pump({
      String? subtitle,
      double width = 1100,
      double scale = 1,
    }) async {
      tester.view.physicalSize = Size(width, 900);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 900),
              textScaler: TextScaler.linear(scale),
            ),
            child: CatchNavigationViewport(
              compactPaneId: 'detail',
              panes: [
                CatchWorkspacePane(
                  id: 'index',
                  child: CatchWorkspacePaneScaffold(
                    // The switcher row under the title is the content that
                    // grows and shrinks.
                    title: CatchTopBar(
                      variant: CatchTopBarVariant.tabHome,
                      title: 'Audience',
                      navigation: subtitle == null ? null : CatchText(subtitle),
                    ),
                    actions: CatchPageTabBar<int>(
                      groupKey: const ValueKey('index-tabs'),
                      selected: 0,
                      options: const [CatchOption(value: 0, label: 'People')],
                      onChanged: (_) {},
                    ),
                    body: const Text('Directory'),
                  ),
                ),
                CatchWorkspacePane(
                  id: 'detail',
                  child: CatchWorkspacePaneScaffold(
                    title: const CatchTopBar(
                      variant: CatchTopBarVariant.tool,
                      title: 'Person',
                      back: CatchTopBarBack(),
                    ),
                    actions: CatchPageTabBar<int>(
                      groupKey: const ValueKey('detail-tabs'),
                      selected: 0,
                      options: const [CatchOption(value: 0, label: 'Overview')],
                      onChanged: (_) {},
                    ),
                    body: const Text('Details'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      expect(tester.takeException(), isNull);
    }

    double tabY(String id) =>
        tester.getTopLeft(find.byKey(ValueKey('$id-tabs'))).dy;
    await pump();
    final plain = tabY('detail');
    expect(plain, lessThan(96));
    expect(tabY('index'), plain);
    const longSubtitle =
        'A contextual subtitle that needs more than one line at large text sizes';
    await pump(subtitle: longSubtitle);
    final expanded = tabY('detail');
    expect(expanded, greaterThan(plain));
    expect(tabY('index'), expanded);
    await pump();
    expect(tabY('detail'), plain);
    // A compact window draws the compact bar; the hidden directory's growing
    // header must not move it.
    await pump(width: 390);
    final compact = tabY('detail');
    await pump(
      subtitle: 'A long contextual subtitle which remains mounted while hidden',
      width: 390,
    );
    expect(find.text('Directory'), findsNothing);
    expect(tabY('detail'), compact);
    await pump(subtitle: longSubtitle, width: 850, scale: 2);
    expect(tabY('detail'), greaterThan(expanded));
    expect(tabY('index'), tabY('detail'));
    await pump();
    expect(tabY('detail'), plain);
  });

  testWidgets('header measures real controls and ignores offstage headers', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1100, 900);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    Future<void> pump({required double controlHeight}) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CatchWorkspaceHeaderLayout(
            child: Row(
              children: [
                const Offstage(
                  child: SizedBox(
                    width: 100,
                    height: 900,
                    child: CatchWorkspacePaneScaffold(
                      title: SizedBox(height: 400),
                      body: SizedBox.shrink(),
                    ),
                  ),
                ),
                for (final id in ['first', 'second'])
                  Expanded(
                    child: CatchWorkspacePaneScaffold(
                      title: CatchTopBar(
                        variant: CatchTopBarVariant.tabHome,
                        title: id,
                        actions: [
                          if (id == 'first')
                            SizedBox(width: 48, height: controlHeight),
                        ],
                      ),
                      body: Text('$id body', key: ValueKey(id)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      await pumpFeatureUi(tester);
      expect(tester.takeException(), isNull);
    }

    await pump(controlHeight: 48);
    final short = tester.getTopLeft(find.byKey(const ValueKey('first'))).dy;
    expect(short, lessThan(96));
    expect(tester.getTopLeft(find.byKey(const ValueKey('second'))).dy, short);
    await pump(controlHeight: 120);
    final tall = tester.getTopLeft(find.byKey(const ValueKey('first'))).dy;
    // The wide row is one 56 px line until a control outgrows it.
    expect(tall - short, closeTo(120 - CatchLayout.topBarHeight, 0.01));
    expect(tester.getTopLeft(find.byKey(const ValueKey('second'))).dy, tall);
    await pump(controlHeight: 48);
    expect(tester.getTopLeft(find.byKey(const ValueKey('second'))).dy, short);
  });

  testWidgets('header boundaries account for different safe-area origins', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const CatchWorkspaceHeaderLayout(
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(top: 24),
                  child: CatchWorkspacePaneScaffold(
                    title: SizedBox(height: 20),
                    body: Text('Inset body'),
                  ),
                ),
              ),
              Expanded(
                child: CatchWorkspacePaneScaffold(
                  title: SizedBox(height: 44),
                  body: Text('Edge body'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(tester.getTopLeft(find.text('Inset body')).dy, 44);
    expect(tester.getTopLeft(find.text('Edge body')).dy, 44);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'brand retains compact two-tone typography on navigation surface',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const CatchWorkspacePaneScaffold(
            title: CatchTopBar(
              variant: CatchTopBarVariant.tabHome,
              title: 'Lantern',
              subBrand: 'Host',
            ),
            body: SizedBox.shrink(),
          ),
        ),
      );
      final text = tester.widget<Text>(
        find.byWidgetPredicate(
          (widget) =>
              widget is Text &&
              widget.textSpan?.toPlainText() == 'Lantern Host',
        ),
      );
      expect(text.style!.fontFamily, endsWith('/${CatchFonts.headFamily}'));
      expect(
        text.style!.fontVariations,
        contains(const FontVariation('wdth', CatchFonts.archivoWidth)),
      );
      final spans = (text.textSpan! as TextSpan).children!.cast<TextSpan>();
      expect(spans.first.text, 'Lantern');
      expect(spans.last.text, ' Host');
      expect(spans.last.style!.color, CatchTokens.light.ink2);
      expect(tester.takeException(), isNull);
    },
  );
}
