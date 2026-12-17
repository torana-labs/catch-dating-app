import 'dart:io';
import 'dart:ui' as ui;

import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/tooltip_finder.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _body = ValueKey('first-body-element');
const _offline = ValueKey('status_strip.offline');
const _rehearsal = ValueKey('status_strip.rehearsal');
const _capture = ValueKey('capture');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadCatchTestFonts);
  for (final dark in [false, true]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
        'statuses stack under the top bar and stay readable dark=$dark scale=$scale',
        (tester) async {
          _size(tester);
          await tester.pumpWidget(_app(dark: dark, scale: scale));
          await tester.pump();
          final topBar = tester.getRect(find.byType(CatchTopBar));
          final rehearsal = tester.getRect(find.byKey(_rehearsal));
          final offline = tester.getRect(find.byKey(_offline));
          expect(rehearsal.top, topBar.bottom);
          expect(offline.top, rehearsal.bottom);
          expect(tester.getTopLeft(find.byKey(_body)).dy, offline.bottom);
          for (final (key, label) in [
            (_rehearsal, 'REHEARSAL'),
            (_offline, "YOU'RE OFFLINE"),
          ]) {
            final band = tester.widget<Semantics>(find.byKey(key));
            final background =
                ((band.child! as DecoratedBox).decoration as BoxDecoration)
                    .color!;
            final foreground = tester
                .widget<Text>(find.text(label))
                .style!
                .color!;
            final first = foreground.computeLuminance() + 0.05;
            final second = background.computeLuminance() + 0.05;
            expect(
              first > second ? first / second : second / first,
              greaterThanOrEqualTo(4.5),
            );
          }
          expect(tester.takeException(), isNull);
          await _captureIfRequested(
            tester,
            'status-${dark ? 'dark' : 'light'}-$scale-top',
          );

          // The banner belongs to the frame, not the body: scrolling leaves
          // it under the top bar.
          await tester.drag(
            find.byType(SingleChildScrollView),
            const Offset(0, -400),
          );
          await tester.pump();
          expect(tester.getTopLeft(find.byKey(_rehearsal)).dy, topBar.bottom);
          expect(tester.takeException(), isNull);
          await _captureIfRequested(
            tester,
            'status-${dark ? 'dark' : 'light'}-$scale-scrolled',
          );
        },
      );
    }
  }

  testWidgets('connectivity changes move the body and clear nested scopes', (
    tester,
  ) async {
    _size(tester);
    final online = ValueNotifier(false);
    addTearDown(online.dispose);
    await tester.pumpWidget(
      ValueListenableBuilder<bool>(
        valueListenable: online,
        builder: (context, value, _) => _app(offline: !value),
      ),
    );
    await tester.pump();
    final first = tester.getTopLeft(find.byKey(_body)).dy;
    final offlineHeight = tester.getSize(find.byKey(_offline)).height;
    online.value = true;
    await tester.pump();
    expect(find.byKey(_offline), findsNothing);
    expect(
      tester.getTopLeft(find.byKey(_body)).dy,
      closeTo(first - offlineHeight, .01),
    );
    expect(
      CatchBannerStatusScope.of(tester.element(find.byKey(_body))),
      isEmpty,
    );
    online.value = false;
    await tester.pump();
    expect(find.byKey(_offline), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the status actions stay tappable', (tester) async {
    _size(tester);
    var clockOpened = 0;
    var toolsOpened = 0;
    await tester.pumpWidget(
      _app(onClock: () => clockOpened++, onTools: () => toolsOpened++),
    );
    await tester.pump();
    await tester.tap(find.text('Virtual 5:00 PM'));
    await tester.tap(findByTooltip('Practice tools'));
    expect(clockOpened, 1);
    expect(toolsOpened, 1);
  });

  testWidgets('narrow large text wraps copy and keeps both actions reachable', (
    tester,
  ) async {
    _size(tester, width: 320);
    await tester.pumpWidget(_app(scale: 2));
    await tester.pump();
    for (final label in [
      'REHEARSAL',
      'Synthetic guests',
      "YOU'RE OFFLINE",
      'Some content may be out of date.',
      'Virtual 5:00 PM',
    ]) {
      final text = tester.widget<Text>(find.text(label));
      if (label != 'Virtual 5:00 PM') expect(text.maxLines, isNull);
      expect(tester.getRect(find.text(label)).right, lessThanOrEqualTo(300));
    }
    expect(findByTooltip('Practice tools').hitTestable(), findsOneWidget);
    expect(find.text('Virtual 5:00 PM').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('status changes preserve the focused editor', (tester) async {
    final offline = ValueNotifier(false);
    addTearDown(offline.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ValueListenableBuilder<bool>(
          valueListenable: offline,
          builder: (context, value, _) => CatchBannerStatusScope(
            statuses: [
              if (value)
                CatchBannerStatus(
                  id: 'offline',
                  label: 'Offline',
                  message: 'Reconnect to refresh.',
                  icon: CatchIcons.offline,
                  color: CatchTokens.of(context).warning,
                ),
            ],
            child: const CatchScreen(body: TextField(autofocus: true)),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Keep this draft');
    for (final value in [true, false]) {
      offline.value = value;
      await tester.pump();
      expect(find.text('Keep this draft'), findsOneWidget);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue,
      );
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

void _size(WidgetTester tester, {double width = 390}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Widget _app({
  bool dark = false,
  double scale = 1,
  bool offline = true,
  VoidCallback? onClock,
  VoidCallback? onTools,
}) {
  return MaterialApp(
    theme: dark ? AppTheme.dark : AppTheme.light,
    home: Builder(
      builder: (context) {
        final t = CatchTokens.of(context);
        return RepaintBoundary(
          key: _capture,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              padding: const EdgeInsets.only(top: 59, bottom: 34),
              textScaler: TextScaler.linear(scale),
            ),
            child: CatchBannerStatusScope(
              statuses: [
                CatchBannerStatus(
                  id: 'rehearsal',
                  label: 'Rehearsal',
                  message: 'Synthetic guests',
                  icon: CatchIcons.people,
                  color: t.danger,
                  actions: [
                    CatchBannerAction(
                      label: 'Virtual 5:00 PM',
                      onPressed: onClock ?? () {},
                    ),
                    CatchBannerAction(
                      label: 'Practice tools',
                      icon: CatchIcons.more,
                      onPressed: onTools ?? () {},
                    ),
                  ],
                ),
                if (offline)
                  CatchBannerStatus(
                    id: 'offline',
                    label: "You're offline",
                    message: 'Some content may be out of date.',
                    icon: CatchIcons.offline,
                    color: t.warning,
                  ),
              ],
              child: const CatchScreen(
                topBar: CatchTopBar(
                  variant: CatchTopBarVariant.tool,
                  title: 'Dress rehearsal',
                  back: CatchTopBarBack(),
                ),
                body: SizedBox(
                  key: _body,
                  height: 1300,
                  child: Text('Body content'),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

Future<void> _captureIfRequested(WidgetTester tester, String name) async {
  final path = Platform.environment['CATCH_STATUS_CAPTURE_DIR'];
  if (path == null) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_capture),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    await Directory(path).create(recursive: true);
    await File('$path/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}
