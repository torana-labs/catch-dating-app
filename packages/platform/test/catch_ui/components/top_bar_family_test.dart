import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('search retains editing across text reflow', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    var query = '';
    var fieldKey = const ValueKey('people-search');
    late StateSetter update;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            // The fixed search field shows on a tab's root on wide windows.
            return CatchRoot(
              size: CatchWindowSize.expanded,
              child: Scaffold(
                body: Column(
                  children: [
                    CatchTopBar(
                      variant: CatchTopBarVariant.tabHome,
                      title: 'People',
                      search: CatchTopBarSearch(
                        copy: catchSearchFieldCopy(AppLocalizationsEn()),
                        fieldKey: fieldKey,
                        value: query,
                        onChanged: (value) => setState(() => query = value),
                        placeholder: 'Find people',
                        tooltip: 'Search people',
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.enterText(find.byType(EditableText), 'Ananya');
    await pumpFeatureUi(tester);
    const editingValue = TextEditingValue(
      text: 'Ananya',
      selection: TextSelection(baseOffset: 1, extentOffset: 4),
    );
    tester.testTextInput.updateEditingValue(editingValue);
    await pumpFeatureUi(tester);
    final originalFocus = tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode;
    expect(originalFocus.hasFocus, isTrue);
    for (final scale in [2.0, 1.0]) {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      await pumpFeatureUi(tester);
      expect(find.byType(EditableText), findsOneWidget);
      final current = tester.widget<EditableText>(find.byType(EditableText));
      expect(current.focusNode.hasFocus, isTrue);
      expect(current.controller.value, editingValue);
      expect(tester.takeException(), isNull);
    }

    // Reflow preserves one query. A different public identity deliberately
    // starts a fresh editor rather than leaking the old selection/focus.
    update(() {
      fieldKey = const ValueKey('audience-search');
      query = 'Saved audience';
    });
    await pumpFeatureUi(tester);
    expect(find.byKey(const ValueKey('people-search')), findsNothing);
    expect(find.byKey(fieldKey), findsOneWidget);
    final replacement = tester.widget<EditableText>(find.byType(EditableText));
    expect(replacement.controller.text, 'Saved audience');
    expect(replacement.focusNode, isNot(same(originalFocus)));
    expect(replacement.focusNode.hasFocus, isFalse);
    expect(replacement.controller.selection, isNot(editingValue.selection));
    expect(tester.takeException(), isNull);
  });
}
