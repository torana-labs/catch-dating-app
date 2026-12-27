import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_platform/theme/material_sdk_bridge.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _catchGoldenRootKey = ValueKey<String>('catch-golden-root');
const _maximumGoldenPageHeight = 3000.0;
const _maximumGoldenPages = 20;

/// Decode a fixture before pumping. Asset image cache keys include the bundle,
/// so preload through the same bundle used by both themed frames.
Future<void> _warmImage(ImageProvider<Object> provider, AssetBundle bundle) {
  final completer = Completer<void>();
  final stream = provider.resolve(ImageConfiguration(bundle: bundle));
  late final ImageStreamListener listener;
  void done() {
    stream.removeListener(listener);
    if (!completer.isCompleted) completer.complete();
  }

  listener = ImageStreamListener(
    (image, sync) => done(),
    onError: (error, stack) {
      stream.removeListener(listener);
      if (!completer.isCompleted) completer.completeError(error, stack);
    },
  );
  stream.addListener(listener);
  return completer.future;
}

/// Empties the engine's store of measured text, so a picture never depends on
/// the pictures drawn before it.
///
/// The engine reuses the layout of an earlier, equal piece of text. A reused
/// layout can sit a hair higher or lower, and where a baseline falls on half a
/// pixel that moves the text by a whole one: a lone "4" did, depending on which
/// tests had run. Adding a font empties the store; these bytes are no font, so
/// nothing is added.
Future<void> _forgetTextLayouts() =>
    ui.loadFontFromList(Uint8List(4), fontFamily: 'catch-golden-no-font');

/// Pumps [builder] inside the real Catch theme on a fixed surface and asserts
/// the golden in BOTH light and dark: `baseline/<name>.light.png` and
/// `baseline/<name>.dark.png`. Use [textScale] for Dynamic-Type variants and
/// [precache] to warm image fixtures so photo-bearing goldens paint.
///
/// devicePixelRatio is pinned to 1.0 and the surface is fixed for crisp,
/// deterministic PNGs. Bundled app fonts are loaded by the suite's
/// `flutter_test_config.dart`, so font failures remain real test failures.
Future<void> matchCatchGolden(
  WidgetTester tester,
  String name, {
  required WidgetBuilder builder,
  double textScale = 1.0,
  Size size = const Size(440, 1220),
  List<ImageProvider<Object>> precache = const <ImageProvider<Object>>[],
  Key? fitContentKey,
  bool fitFirstScrollable = false,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  final assetBundle = _GoldenAssetBundle();
  await tester.runAsync(_forgetTextLayouts);

  if (precache.isNotEmpty) {
    await tester.runAsync(() async {
      for (final provider in precache) {
        await _warmImage(provider, assetBundle);
      }
    });
  }

  for (final brightness in Brightness.values) {
    tester.view.physicalSize = size;
    await tester.pumpWidget(
      _frame(brightness, textScale, builder, assetBundle),
    );
    await pumpFeatureUi(tester);
    if (fitContentKey != null || fitFirstScrollable) {
      final content = fitContentKey == null ? null : find.byKey(fitContentKey);
      final contentCount = content?.evaluate().length ?? 0;
      if (contentCount > 1) {
        throw StateError(
          'Expected at most one fit-content owner for $name; '
          'found $contentCount.',
        );
      }
      final scrollables = goldenVerticalScrollables(
        find.byKey(_catchGoldenRootKey),
      );
      if (contentCount > 0 ||
          (fitFirstScrollable && scrollables.evaluate().isNotEmpty)) {
        double fittedHeight() => contentCount > 0
            ? tester.getBottomRight(content!).dy
            : _scrollableContentBottom(tester, scrollables.first);
        final initialHeight = fittedHeight();
        if (initialHeight > _maximumGoldenPageHeight) {
          if (scrollables.evaluate().isEmpty) {
            throw StateError(
              'Golden $name needs a ${initialHeight.toStringAsFixed(1)}px '
              'surface without a scroll owner; split its catalog matrix.',
            );
          }
          tester.view.physicalSize = Size(size.width, _maximumGoldenPageHeight);
          await pumpFeatureUi(tester);
          final position = tester
              .state<ScrollableState>(scrollables.first)
              .position;
          position.jumpTo(0);
          await tester.pump();
          final mode = brightness == Brightness.light ? 'light' : 'dark';
          // A lazy list estimates its extent from the children it has built,
          // so the page count is unknown up front: page until the scroll
          // position reaches an end that stops growing.
          for (var page = 0; ; page += 1) {
            if (page > 0) {
              await _settleScrollTo(
                tester,
                position,
                page * _maximumGoldenPageHeight,
              );
            }
            await expectLater(
              find.byKey(_catchGoldenRootKey),
              matchesGoldenFile('baseline/$name.page-${page + 1}.$mode.png'),
            );
            if (page >= _maximumGoldenPages - 1) {
              throw StateError(
                'Golden $name passed $_maximumGoldenPages pages; '
                'split its catalog matrix.',
              );
            }
            if (position.pixels >= position.maxScrollExtent) break;
          }
          continue;
        }
        for (var pass = 0; pass < 2; pass += 1) {
          tester.view.physicalSize = Size(size.width, fittedHeight());
          await pumpFeatureUi(tester);
        }
      }
    }
    final mode = brightness == Brightness.light ? 'light' : 'dark';
    await expectLater(
      find.byKey(_catchGoldenRootKey),
      matchesGoldenFile('baseline/$name.$mode.png'),
    );
  }
}

/// Jumps toward [target], clamped to the extent, until the extent stops
/// changing: each jump builds more of a lazy list, which corrects the
/// estimate the clamp used.
Future<void> _settleScrollTo(
  WidgetTester tester,
  ScrollPosition position,
  double target,
) async {
  for (var pass = 0; pass < 8; pass += 1) {
    final extent = position.maxScrollExtent;
    position.jumpTo(target.clamp(0, extent).toDouble());
    await tester.pump();
    if (position.maxScrollExtent == extent) return;
  }
}

/// Catalog fitting follows vertical page ownership, never a nested pane strip.
Finder goldenVerticalScrollables(Finder root) => find.descendant(
  of: root,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Scrollable &&
        axisDirectionToAxis(widget.axisDirection) == Axis.vertical,
  ),
);

double _scrollableContentBottom(WidgetTester tester, Finder scrollable) {
  final position = tester.state<ScrollableState>(scrollable).position;
  if (position.axis != Axis.vertical) {
    throw StateError('Golden fit-content owner must scroll vertically.');
  }
  return tester.getTopLeft(scrollable).dy +
      position.viewportDimension +
      position.maxScrollExtent;
}

Widget _frame(
  Brightness brightness,
  double textScale,
  WidgetBuilder builder,
  AssetBundle assetBundle,
) {
  return DefaultAssetBundle(
    // Paused implicit animations cannot transition inherited Material text
    // between themes. A fresh app tree also isolates route and control state.
    key: ValueKey(brightness),
    bundle: assetBundle,
    child: MaterialApp(
      key: _catchGoldenRootKey,
      debugShowCheckedModeBanner: false,
      builder: MaterialSdkBridge.builder(),
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: brightness == Brightness.dark
          ? ThemeMode.dark
          : ThemeMode.light,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: true,
          ),
          child: TickerMode(
            enabled: false,
            child: Scaffold(
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              body: Builder(builder: builder),
            ),
          ),
        ),
      ),
    ),
  );
}

class _GoldenAssetBundle extends CachingAssetBundle {
  _GoldenAssetBundle()
    : _appRoot = File('lib/main.directories.g.dart').existsSync()
          ? Directory.current.parent
          : Directory.current;

  final Directory _appRoot;

  @override
  Future<ByteData> load(String key) async {
    final relative = key.startsWith('packages/catch_pages/')
        ? key.substring('packages/catch_pages/'.length)
        : key;
    final file = File('${_appRoot.path}/$relative');
    if (file.existsSync()) {
      return ByteData.sublistView(await file.readAsBytes());
    }
    return rootBundle.load(key);
  }
}
