import 'package:catch_ui/catch_ui.dart';
import 'package:catch_ui_lints/catch_ui_lints.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the lint refuses every font family CatchFonts draws with', () {
    expect(
      catchUiLintFontFamilies,
      containsAll({
        CatchFonts.voiceFamily,
        for (final platform in TargetPlatform.values)
          CatchFonts.functionFamilyForPlatform(platform),
      }),
    );
  });
}
