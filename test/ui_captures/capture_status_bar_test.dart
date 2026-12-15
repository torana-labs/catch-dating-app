import 'dart:io';

import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory output;

  setUp(() => output = Directory.systemTemp.createTempSync('catch-status-'));
  tearDown(() => output.deleteSync(recursive: true));

  test('the generic phone is the iPhone 17 Pro screen with its safe areas', () {
    const phone = CaptureDevice.genericPhone;
    expect(CaptureDevice.fromId('generic-phone'), same(phone));
    expect(phone.size, const Size(402, 874));
    expect(phone.safeArea, const EdgeInsets.only(top: 62, bottom: 34));
    expect(phone.showsStatusBar, isTrue);
    expect(CaptureDevice.iphone17Pro.showsStatusBar, isFalse);
  });

  test('the unframed marketing devices match the exporter\'s device table', () {
    const tablet = CaptureDevice.genericTablet;
    expect(CaptureDevice.fromId('generic-tablet'), same(tablet));
    expect(tablet.size, const Size(1194, 834));
    expect(tablet.safeArea, const EdgeInsets.only(top: 24, bottom: 20));
    expect(tablet.showsStatusBar, isFalse);
    const desktop = CaptureDevice.desktopBrowser;
    expect(CaptureDevice.fromId('desktop-browser'), same(desktop));
    expect(desktop.size, const Size(1440, 900));
    expect(desktop.safeArea, EdgeInsets.zero);
    expect(desktop.showsStatusBar, isFalse);
  });

  testWidgets('generic phone captures draw a clean status bar in the top '
      'safe area, light and dark', (tester) async {
    final colors = <Color?>[];
    await captureCatchWidget(
      tester,
      id: 'status-bar',
      device: CaptureDevice.genericPhone,
      outputDirectory: output,
      builder: (context) => const SizedBox.expand(),
      drive: (tester) async {
        final bar = find.byType(CaptureStatusBar);
        expect(bar, findsOneWidget);
        expect(tester.getRect(bar), const Rect.fromLTWH(0, 0, 402, 62));
        final time = find.text(CaptureStatusBar.time);
        expect(time, findsOneWidget);
        expect(tester.getRect(time).bottom, lessThanOrEqualTo(62));
        colors.add(tester.widget<CaptureStatusBar>(bar).color);
      },
    );
    expect(colors, const [Color(0xFF000000), Color(0xFFFFFFFF)]);
  });

  /// The status bar colour each theme's capture of [screen] ends up with.
  Future<List<Color>> statusBarColors(
    WidgetTester tester,
    Widget screen,
  ) async {
    final colors = <Color>[];
    await captureCatchWidget(
      tester,
      id: 'status-bar-header',
      device: CaptureDevice.genericPhone,
      outputDirectory: output,
      builder: (context) => screen,
      drive: (tester) async => colors.add(
        tester.widget<CaptureStatusBar>(find.byType(CaptureStatusBar)).color,
      ),
    );
    return colors;
  }

  Widget header(Color color) => Column(
    children: [
      SizedBox(
        height: 120,
        width: double.infinity,
        child: ColoredBox(color: color),
      ),
      const Expanded(child: SizedBox.expand()),
    ],
  );

  const white = Color(0xFFFFFFFF);
  const black = Color(0xFF000000);

  testWidgets('a dark header gets white status bar text in either theme', (
    tester,
  ) async {
    expect(await statusBarColors(tester, header(const Color(0xFF14161A))), [
      white,
      white,
    ]);
  });

  testWidgets('a light header gets black status bar text in either theme', (
    tester,
  ) async {
    expect(await statusBarColors(tester, header(const Color(0xFFF7F4EE))), [
      black,
      black,
    ]);
  });

  testWidgets('the screen\'s own overlay style wins over its pixels', (
    tester,
  ) async {
    final annotated = AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: header(const Color(0xFF14161A)),
    );
    expect(await statusBarColors(tester, annotated), [black, black]);
  });

  test('overlay styles and luminance map to white or black text', () {
    expect(captureStatusBarLightTextFromStyle(null), isNull);
    expect(
      captureStatusBarLightTextFromStyle(SystemUiOverlayStyle.light),
      isTrue,
    );
    expect(
      captureStatusBarLightTextFromStyle(SystemUiOverlayStyle.dark),
      isFalse,
    );
    expect(
      captureStatusBarLightTextFromStyle(
        const SystemUiOverlayStyle(statusBarIconBrightness: Brightness.light),
      ),
      isTrue,
    );
    expect(captureStatusBarLightTextOn(0.02), isTrue);
    expect(captureStatusBarLightTextOn(0.9), isFalse);
  });

  testWidgets('other devices keep their screens unchanged', (tester) async {
    await captureCatchWidget(
      tester,
      id: 'no-status-bar',
      device: CaptureDevice.iphone17Pro,
      themes: const [CaptureTheme.light],
      outputDirectory: output,
      builder: (context) => const SizedBox.expand(),
      drive: (tester) async {
        expect(find.byType(CaptureStatusBar), findsNothing);
      },
    );
  });
}
