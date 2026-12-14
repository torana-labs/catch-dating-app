import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'CatchLegacySurface.tinted renders the handoff primary-soft inset row',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: Center(
              child: CatchLegacySurface.tinted(
                child: Text('Only you see this privacy note.'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Only you see this privacy note.'), findsOneWidget);

      final surface = tester.widget<CatchLegacySurface>(
        find.byType(CatchLegacySurface),
      );
      expect(surface.tone, CatchSurfaceTone.primarySoft);
      expect(surface.emphasis, CatchSurfaceEmphasis.flat);
      expect(surface.radius, CatchRadius.sm);
      final container = tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byType(CatchLegacySurface),
          matching: find.byType(AnimatedContainer),
        ),
      );
      expect(container.foregroundDecoration, isNull);
      expect(
        surface.padding,
        const EdgeInsets.symmetric(
          horizontal: CatchSpacing.micro14,
          vertical: CatchSpacing.s3,
        ),
      );
    },
  );
}
