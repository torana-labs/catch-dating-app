import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_test_support/contract_schemas.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _app(Widget child) => MaterialApp(
  theme: CatchTheme.light,
  home: Scaffold(body: child),
);

void main() {
  test('the server takes as long a search as the field does', () {
    for (final (schema, words) in [
      ('explore_search_payload', 'query'),
      ('places_autocomplete_payload', 'input'),
    ]) {
      final contract = contractSchemaAt('callables/$schema.schema.json');
      final field = (contract['properties']! as Map)[words]! as Map;
      expect(
        field['maxLength'],
        greaterThanOrEqualTo(CatchSearchField.maxLength),
        reason: schema,
      );
    }
  });

  test('app search copy retains the existing catalog strings', () {
    final l10n = AppLocalizationsEn();
    final copy = catchSearchFieldCopy(l10n);
    expect(copy.searchLabel, l10n.sharedSearchLabel);
    expect(
      copy.clearTooltip('People'),
      l10n.coreCatchSearchFieldTooltipClearPlaceholder(placeholder: 'People'),
    );
  });

  testWidgets('a cleared search keeps the focus', (tester) async {
    String? changed;
    await tester.pumpWidget(
      _app(
        CatchSearchField(
          value: 'Taylor',
          onChanged: (value) => changed = value,
        ),
      ),
    );
    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.hintText,
      'Search',
    );
    await tester.tap(findByTooltip('Clear Search'));
    await pumpFeatureUi(tester);
    expect(changed, '');
    expect(
      tester.widget<TextField>(find.byType(TextField)).focusNode?.hasFocus,
      isTrue,
    );
  });

  testWidgets('the search of a top bar says what it finds', (tester) async {
    String? changed;
    await tester.pumpWidget(
      _app(
        CatchRoot(
          size: CatchWindowSize.expanded,
          child: CatchTopBar(
            variant: CatchTopBarVariant.tabHome,
            title: 'People',
            search: CatchTopBarSearch(
              value: 'Taylor',
              onChanged: (value) => changed = value,
              placeholder: 'Find people',
            ),
          ),
        ),
      ),
    );
    await pumpFeatureUi(tester);
    expect(
      tester.widget<TextField>(find.byType(TextField)).decoration?.hintText,
      'Find people',
    );
    await tester.tap(findByTooltip('Clear Find people'));
    await pumpFeatureUi(tester);
    expect(changed, '');
  });
}
