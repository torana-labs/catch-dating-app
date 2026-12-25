import 'dart:io';

import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every text style that shares its name with a text role, by that name.
Map<String, TextStyle> _shared(BuildContext context) => {
  'displaySm': CatchTextStyles.displaySm(context),
  'displayXl': CatchTextStyles.displayXl(context),
  'bodyInput': CatchTextStyles.bodyInput(context),
};

void main() {
  testWidgets('a text style named after a role looks like that role', (
    tester,
  ) async {
    late Map<String, TextStyle> styles;
    await tester.pumpWidget(
      MaterialApp(
        theme: CatchTheme.light,
        home: Builder(
          builder: (context) {
            styles = _shared(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    String look(TextStyle style) =>
        '${style.fontFamily} ${style.fontSize} ${style.fontWeight} '
        '${style.height} ${style.letterSpacing}';
    for (final MapEntry(key: name, value: style) in styles.entries) {
      final role = CatchTextVariant.values.byName(name);
      expect(
        look(style),
        look(role.style(CatchWindowSize.compact)),
        reason: 'CatchTextStyles.$name and CatchTextVariant.$name',
      );
    }

    // A new shared name has to join the list above.
    final source = File(
      'lib/src/foundations/catch_text_styles.dart',
    ).readAsStringSync();
    final names = {
      for (final match in RegExp(
        r'static TextStyle (\w+)\(',
      ).allMatches(source))
        match.group(1)!,
    };
    expect(
      names.intersection({
        for (final role in CatchTextVariant.values) role.name,
      }),
      styles.keys.toSet(),
    );
  });
}
