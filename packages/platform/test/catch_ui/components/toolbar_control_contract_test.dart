import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui/src/primitives/catch_paint_surface.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void noop() {}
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
}
