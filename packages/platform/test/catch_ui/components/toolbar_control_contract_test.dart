import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void noop() {}
String clear(String s) => 'Clear $s';
String filterCount(int count) => 'Filter, $count on';
const copy = CatchSearchFieldCopy(
  searchLabel: 'Search',
  clearTooltip: clear,
  closeSearchLabel: 'Close search',
  filterLabel: 'Filter',
  filterCountLabel: filterCount,
);
Widget wrap(Widget child, {double scale = 1}) => MaterialApp(
  theme: AppTheme.light,
  localizationsDelegates: AppLocalizations.localizationsDelegates,
  supportedLocales: AppLocalizations.supportedLocales,
  home: MediaQuery(
    data: MediaQueryData(
      size: const Size(390, 800),
      textScaler: TextScaler.linear(scale),
    ),
    child: Scaffold(body: SizedBox(width: 390, child: child)),
  ),
);

void main() {
  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    testWidgets(
      'a bar action is the bar\'s own size, painted and tapped, on $platform',
      (tester) async {
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpWidget(
          wrap(
            CatchTopBar(
              variant: CatchTopBarVariant.tabHome,
              title: 'Messaging',
              actions: [
                CatchIconAction.toolbar(
                  icon: CatchIcons.add,
                  tooltip: 'Compose',
                  onPressed: noop,
                ),
              ],
            ),
          ),
        );
        final action = tester.getRect(find.byType(CatchIconAction));
        final actionPaint = tester.getRect(
          find
              .descendant(
                of: find.byType(CatchIconAction),
                matching: find.byType(CatchPaintSurface),
              )
              .first,
        );
        expect(
          actionPaint.size,
          const Size.square(CatchTopBarTokens.controlExtent),
        );
        expect(action, actionPaint);
        expect(tester.takeException(), isNull);
        debugDefaultTargetPlatformOverride = null;
      },
    );
  }
  testWidgets(
    'collapsed search supports semantic activation and disabled search exposes no tap',
    (tester) async {
      final semantics = tester.ensureSemantics();
      try {
        var status = CatchSearchFieldStatus.collapsed;
        await tester.pumpWidget(
          wrap(
            Align(
              alignment: Alignment.topRight,
              child: StatefulBuilder(
                builder: (context, setState) => CatchSearchField.expanding(
                  copy: copy,
                  placeholder: 'Search messages',
                  tooltip: 'Search messages',
                  status: status,
                  maxWidth: 350,
                  onOpenSearch: () =>
                      setState(() => status = CatchSearchFieldStatus.expanded),
                ),
              ),
            ),
          ),
        );
        final node = tester.getSemantics(
          find.bySemanticsLabel('Search messages'),
        );
        expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
        node.owner!.performAction(node.id, SemanticsAction.tap);
        await pumpFeatureUi(tester);
        expect(
          tester.widget<CatchSearchField>(find.byType(CatchSearchField)).status,
          CatchSearchFieldStatus.expanded,
        );
        expect(find.byType(EditableText), findsOneWidget);

        await tester.pumpWidget(
          wrap(
            const Align(
              alignment: Alignment.topRight,
              child: CatchSearchField.expanding(
                copy: copy,
                placeholder: 'Search',
                tooltip: 'Search',
                enabled: false,
                status: CatchSearchFieldStatus.collapsed,
                maxWidth: 350,
                onOpenSearch: noop,
              ),
            ),
          ),
        );
        await pumpFeatureUi(tester);
        final disabled = tester.getSemantics(find.bySemanticsLabel('Search'));
        expect(
          disabled.getSemanticsData().hasAction(SemanticsAction.tap),
          isFalse,
        );
        expect(tester.takeException(), isNull);
      } finally {
        semantics.dispose();
      }
    },
  );
}
