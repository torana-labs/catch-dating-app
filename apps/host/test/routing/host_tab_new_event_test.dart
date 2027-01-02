import 'package:catch_host_app/routing/shell/host_shell_navigation.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Today and Events ask one place for New event, so it is in both bars or in
/// neither, and never beside the shell's own.
void main() {
  setUpAll(loadCatchTestFonts);

  for (final (placement, canCreate, shown) in [
    (null, true, true),
    (CatchTabBarPlacement.bottom, true, true),
    (CatchTabBarPlacement.bottom, false, false),
    (CatchTabBarPlacement.rail, true, false),
    (CatchTabBarPlacement.sidebar, true, false),
  ]) {
    testWidgets('New event is ${shown ? 'in' : 'left out of'} the bar with '
        '${placement?.name ?? 'no'} navigation'
        '${canCreate ? '' : ' and no right to change events'}', (tester) async {
      var made = 0;
      final bar = Builder(
        builder: (context) => CatchTopBar(
          variant: CatchTopBarVariant.tabHome,
          title: 'Today',
          button: hostTabNewEvent(
            context,
            canCreate: canCreate,
            onPressed: () => made++,
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CatchRoot(
            child: placement == null
                ? bar
                : CatchShellScope(
                    data: CatchShellScopeData(navigationPlacement: placement),
                    child: bar,
                  ),
          ),
        ),
      );
      final button = find.text('New event');
      expect(button, shown ? findsOneWidget : findsNothing);
      if (!shown) return;
      await tester.tap(button);
      expect(made, 1);
    });
  }
}
