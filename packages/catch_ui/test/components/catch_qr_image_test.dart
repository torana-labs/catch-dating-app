import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  Future<void> pump(
    WidgetTester tester,
    CatchQrImage code, {
    CatchThemeMode theme = CatchThemeMode.day,
  }) => tester.pumpWidget(
    MaterialApp(
      home: CatchRoot(
        theme: theme,
        child: Center(child: code),
      ),
    ),
  );

  for (final theme in CatchThemeMode.values) {
    testWidgets('a code is ink on a white square, by ${theme.name}', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pump(
        tester,
        const CatchQrImage(
          value: 'https://tempo.example/join',
          semanticLabel: 'Check-in QR',
        ),
        theme: theme,
      );

      final look =
          tester
                  .widget<DecoratedBox>(
                    find.descendant(
                      of: find.byType(CatchQrImage),
                      matching: find.byType(DecoratedBox),
                    ),
                  )
                  .decoration
              as BoxDecoration;
      expect(look.color, CatchTokens.editorialWhite);
      expect(look.borderRadius, BorderRadius.circular(16));
      expect((look.border, look.boxShadow), (null, null));
      final code = tester.widget<QrImageView>(find.byType(QrImageView));
      expect(code.dataModuleStyle.color, CatchTokens.light.ink);
      expect(find.bySemanticsLabel('Check-in QR'), findsOneWidget);
      semantics.dispose();
    });
  }

  testWidgets('each size keeps an empty edge, and a spent code fades', (
    tester,
  ) async {
    for (final size in CatchQrImageSize.values) {
      await pump(
        tester,
        CatchQrImage(
          value: 'ticket',
          semanticLabel: 'Ticket',
          size: size,
          spent: size == CatchQrImageSize.md,
        ),
      );
      expect(
        tester.getSize(find.byType(CatchQrImage)),
        Size.square(size.extent),
      );
      expect(
        tester.widget<QrImageView>(find.byType(QrImageView)).padding,
        EdgeInsets.all(size.quietZone),
      );
      expect(
        tester.widget<Opacity>(find.byType(Opacity)).opacity,
        size == CatchQrImageSize.md ? CatchOpacity.guestTicketSpentCode : 1,
      );
    }
  });
}
