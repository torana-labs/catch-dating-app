import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('compact titles use the platform function scale', (tester) async {
    late TextStyle style;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Builder(
          builder: (context) {
            style = CatchTextStyles.titleL(context);
            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(
      style.fontFamily,
      CatchFonts.functionFamilyForPlatform(defaultTargetPlatform, fontSize: 20),
    );
    expect(style.fontSize, 20);
    expect(style.fontWeight, CatchPlatformTokens.typography.title.fontWeight);
    expect(style.height, CatchPlatformTokens.typography.title.height);
    expect(style.letterSpacing, 0);
    expect(style.fontVariations, isNull);
  });
}
