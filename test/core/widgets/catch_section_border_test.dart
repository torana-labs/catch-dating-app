import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('CatchSection contained error owns the danger state', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: CatchSection.contained(
            states: {WidgetState.focused, WidgetState.error},
            child: Text('Section body'),
          ),
        ),
      ),
    );

    final surface = tester.widget<CatchLegacySurface>(
      find.byType(CatchLegacySurface),
    );
    expect(
      surface.borderSpec?.side,
      CatchBorder.resolve(
        CatchTokens.editorialLight,
        CatchBorderRole.danger,
      ).side,
    );
    expect(surface.boxShadow, isNull);
  });
}
