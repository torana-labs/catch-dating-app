import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The quiet register (Host; Admin on the web): what each display role
/// resolves to, and how a register reaches text through roots, surfaces and
/// islands.
void main() {
  tearDown(() => CatchRoot.defaultRegister = CatchRegister.app);

  group('display roles', () {
    const headings = <CatchTextVariant>{
      CatchTextVariant.sectionTitle,
      CatchTextVariant.displaySm,
      CatchTextVariant.displaySection,
      CatchTextVariant.displayXs,
    };
    const titles = <CatchTextVariant>{
      CatchTextVariant.displayTitle,
      CatchTextVariant.pageTitle,
    };
    const lines = <CatchTextVariant>{
      CatchTextVariant.displayLg,
      CatchTextVariant.displayXl,
      CatchTextVariant.displayHero,
      CatchTextVariant.hero,
    };

    test('every display role is pinned to one quiet step', () {
      final display = CatchTextVariant.values.where((v) => v.isDisplay).toSet();
      expect(display, {...headings, ...titles, ...lines});
    });

    for (final variant in CatchTextVariant.values.where((v) => v.isDisplay)) {
      for (final size in CatchWindowSize.values) {
        test('${variant.name} at ${size.name}: Archivo in app, platform in '
            'quiet', () {
          final role = variant.metrics(size);
          final app = variant.style(size);
          expect(app.fontFamily, contains(CatchFonts.voiceFamily));
          expect(app.fontSize, role.fontSize);
          expect(app.height, role.height);
          expect(app.fontWeight, role.fontWeight);
          expect(app.letterSpacing, role.letterSpacing);

          final quiet = variant.style(size, register: CatchRegister.quiet);
          expect(
            CatchFonts.platformFunctionFamilies,
            contains(quiet.fontFamily),
          );
          expect(quiet.fontWeight, FontWeight.w600);
          final bar = CatchTextVariant.titleTopBar.metrics(
            CatchWindowSize.compact,
          );
          final heading = headings.contains(variant);
          expect(quiet.letterSpacing, heading ? bar.letterSpacing : 0);
          final (fontSize, height, tabular) = heading
              ? (20.0, bar.height!, false)
              : titles.contains(variant)
              ? (28.0, 1.1, true)
              : (38.0, 1.1, true);
          expect(quiet.fontSize, fontSize);
          expect(quiet.height, height);
          expect(
            quiet.fontFeatures ?? const <FontFeature>[],
            tabular ? contains(const FontFeature.tabularFigures()) : isEmpty,
          );
        });
      }
    }

    test('every other role is the same in both registers', () {
      for (final variant in CatchTextVariant.values.where(
        (v) => !v.isDisplay,
      )) {
        for (final size in CatchWindowSize.values) {
          expect(
            variant.style(size, register: CatchRegister.quiet),
            variant.style(size),
            reason: '${variant.name} at ${size.name}',
          );
        }
      }
    });
  });

  group('where the register comes from', () {
    testWidgets('a root speaks in the app register by default', (tester) async {
      await tester.pumpWidget(_app(const CatchRoot(child: _Heading())));
      expect(_style(tester).fontFamily, contains(CatchFonts.voiceFamily));
    });

    testWidgets('the app default reaches roots that pass no register, roots '
        'nested in them and text outside every root', (tester) async {
      CatchRoot.defaultRegister = CatchRegister.quiet;
      await tester.pumpWidget(
        _app(
          const Column(
            children: [
              CatchRoot(
                child: CatchRoot(child: _Heading(key: Key('nested'))),
              ),
              _Heading(key: Key('outside')),
            ],
          ),
        ),
      );
      for (final key in ['nested', 'outside']) {
        final style = _style(tester, find.byKey(Key(key)));
        expect(style.fontSize, 20, reason: key);
        expect(CatchFonts.platformFunctionFamilies, contains(style.fontFamily));
      }
    });

    testWidgets('a root that passes its register wins over the default', (
      tester,
    ) async {
      CatchRoot.defaultRegister = CatchRegister.quiet;
      await tester.pumpWidget(
        _app(const CatchRoot(register: CatchRegister.app, child: _Heading())),
      );
      expect(_style(tester).fontFamily, contains(CatchFonts.voiceFamily));
    });

    testWidgets('a surface passes its register to what it holds', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CatchRoot(
            register: CatchRegister.quiet,
            child: CatchSurface(child: _Heading()),
          ),
        ),
      );
      expect(_style(tester).fontSize, 20);
    });

    testWidgets('an island under a quiet root speaks in the app register', (
      tester,
    ) async {
      CatchRoot.defaultRegister = CatchRegister.quiet;
      await tester.pumpWidget(
        _app(
          CatchRoot(
            child: Column(
              children: [
                const _Heading(key: Key('quiet')),
                Builder(
                  builder: (context) => CatchRootScope(
                    data: CatchRootScope.of(
                      context,
                    ).copyWith(register: CatchRegister.app),
                    child: const CatchSurface(child: _Heading(key: Key('app'))),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      expect(_style(tester, find.byKey(const Key('quiet'))).fontSize, 20);
      final island = _style(tester, find.byKey(const Key('app')));
      expect(island.fontFamily, contains(CatchFonts.voiceFamily));
      expect(
        island.fontSize,
        CatchTextVariant.sectionTitle.metrics(CatchWindowSize.compact).fontSize,
      );
    });

    testWidgets('a root inside an island takes the island register', (
      tester,
    ) async {
      CatchRoot.defaultRegister = CatchRegister.quiet;
      await tester.pumpWidget(
        _app(
          CatchRoot(
            child: Builder(
              builder: (context) => CatchRootScope(
                data: CatchRootScope.of(
                  context,
                ).copyWith(register: CatchRegister.app),
                child: const CatchRoot(child: _Heading()),
              ),
            ),
          ),
        ),
      );
      expect(_style(tester).fontFamily, contains(CatchFonts.voiceFamily));
    });
  });

  group('pieces that build their own value style', () {
    testWidgets('a metric tile value is 28 at 600 with tabular figures; an '
        'inline stat keeps its section role at 20', (tester) async {
      await tester.pumpWidget(
        _app(
          const CatchRoot(
            register: CatchRegister.quiet,
            child: Column(
              children: [
                CatchMetricTile.stat(label: 'Booked', value: '29'),
                CatchMetricTile.stat(
                  label: 'Paid',
                  value: '998',
                  mode: CatchMetricTileMode.plain,
                ),
                CatchMetricTile(value: '12', label: 'Waitlist'),
              ],
            ),
          ),
        ),
      );
      final inline = tester.widget<Text>(find.text('998')).style!;
      expect(inline.fontSize, 20);
      expect(inline.fontWeight, FontWeight.w600);
      for (final value in ['29', '12']) {
        final style = tester.widget<Text>(find.text(value)).style!;
        expect(style.fontSize, 28, reason: value);
        expect(style.fontWeight, FontWeight.w600, reason: value);
        expect(
          style.fontFeatures,
          contains(const FontFeature.tabularFigures()),
          reason: value,
        );
        expect(CatchFonts.platformFunctionFamilies, contains(style.fontFamily));
      }
    });

    testWidgets('avatar initials keep their size in the platform font', (
      tester,
    ) async {
      TextStyle? app;
      TextStyle? quiet;
      await tester.pumpWidget(
        _app(
          Column(
            children: [
              CatchRoot(
                child: Builder(
                  builder: (context) {
                    app = CatchTextStyles.avatarMonogram(
                      context,
                      size: 40,
                      color: Colors.black,
                    );
                    return const SizedBox();
                  },
                ),
              ),
              CatchRoot(
                register: CatchRegister.quiet,
                child: Builder(
                  builder: (context) {
                    quiet = CatchTextStyles.avatarMonogram(
                      context,
                      size: 40,
                      color: Colors.black,
                    );
                    return const SizedBox();
                  },
                ),
              ),
            ],
          ),
        ),
      );
      expect(app!.fontFamily, contains(CatchFonts.voiceFamily));
      expect(quiet!.fontSize, 40);
      expect(quiet!.fontWeight, FontWeight.w600);
      expect(CatchFonts.platformFunctionFamilies, contains(quiet!.fontFamily));
    });
  });
}

Widget _app(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Material(child: SingleChildScrollView(child: child)),
);

TextStyle _style(WidgetTester tester, [Finder? finder]) => tester
    .widget<Text>(
      find.descendant(
        of: finder ?? find.byType(_Heading),
        matching: find.byType(Text),
      ),
    )
    .style!;

class _Heading extends StatelessWidget {
  const _Heading({super.key});

  @override
  Widget build(BuildContext context) =>
      const CatchText('Details', variant: CatchTextVariant.sectionTitle);
}
