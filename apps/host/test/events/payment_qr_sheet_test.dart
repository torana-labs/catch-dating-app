import 'package:catch_host_app/events/payment_qr_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_payments/domain/payments_catalog.dart';
import 'package:catch_platform/device/qr_camera_viewport.dart';
import 'package:catch_platform/device/qr_picture.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_profiles/data/image_upload_repository.dart';
import 'package:catch_test_support/organizers_test_helpers.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

const _rail = CatalogTransferRail.nepalQr;

void main() {
  Future<List<String?>> pump(
    WidgetTester tester, {
    QrPictureReader? reader,
    Object? pickError,
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final results = <String?>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          qrPictureReaderProvider.overrideWithValue(reader),
          imageUploadRepositoryProvider.overrideWithValue(
            FakeImageUploadRepository(pickedImage: XFile('qr.png'))
              ..pickError = pickError,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery.withClampedTextScaling(
            minScaleFactor: textScale,
            maxScaleFactor: textScale,
            child: child!,
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Navigator(
            onDidRemovePage: (_) {},
            pages: [
              MaterialPage<void>(
                child: Builder(
                  builder: (context) => CatchButton(
                    label: 'Open',
                    onPressed: () async => results.add(
                      await Navigator.of(context).push<String>(
                        MaterialPageRoute(
                          builder: (_) => const Material(
                            child: HostPaymentQrSheet(
                              rail: _rail,
                              cameraOn: false,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await pumpFeatureUi(tester);
    return results;
  }

  Finder choose() => find.byKey(const ValueKey('payment-qr-choose'));

  testWidgets('a picture of the host’s payment QR hands back its text', (
    tester,
  ) async {
    final results = await pump(tester, reader: (_) async => _rail.payeeExample);
    await tester.tap(choose());
    await pumpFeatureUi(tester);
    expect(results, [_rail.payeeExample]);
  });

  testWidgets('another kind of code, or none, is refused in place', (
    tester,
  ) async {
    String? text = 'https://pay.example.test/a';
    final results = await pump(tester, reader: (_) async => text);
    await tester.tap(choose());
    await pumpFeatureUi(tester);
    expect(find.textContaining('isn’t a payment QR'), findsOneWidget);

    text = null;
    await tester.tap(choose());
    await pumpFeatureUi(tester);
    expect(find.textContaining('no QR in that picture'), findsOneWidget);
    expect(results, isEmpty);
  });

  testWidgets('a picture that will not open says so', (tester) async {
    await pump(
      tester,
      reader: (_) async => null,
      pickError: StateError('denied'),
    );
    await tester.tap(choose());
    await pumpFeatureUi(tester);
    expect(find.textContaining('couldn’t read that picture'), findsOneWidget);
  });

  testWidgets('a browser offers only the camera, which reads the code once', (
    tester,
  ) async {
    final results = await pump(tester);
    expect(choose(), findsNothing);
    final camera = tester.widget<QrCameraViewport>(
      find.byType(QrCameraViewport),
    );
    camera
      ..onCode(_rail.payeeExample!)
      ..onCode(_rail.payeeExample!);
    await pumpFeatureUi(tester);
    expect(results, [_rail.payeeExample]);
  });

  testWidgets('fits a 320 screen at double text', (tester) async {
    await pump(
      tester,
      reader: (_) async => null,
      size: const Size(320, 640),
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });
}
